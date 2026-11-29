<?php

namespace App\Http\Controllers;

use App\Models\ForumPost;
use App\Models\ForumThread;
use App\Models\User;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class ForumController extends Controller
{
    public function index(): View
    {
        $stats = ForumThread::query()
            ->selectRaw('category, count(*) as threads, sum(posts_count) as posts, max(last_post_at) as last')
            ->groupBy('category')
            ->get()
            ->keyBy('category');

        return view('forum.index', [
            'categories' => $this->categories(),
            'stats' => $stats,
            'latest' => ForumThread::with('user')->orderByDesc('last_post_at')->limit(8)->get(),
        ]);
    }

    public function category(string $category): View
    {
        $info = $this->categoryOrFail($category);

        $threads = ForumThread::with('user')
            ->where('category', $category)
            ->orderByDesc('pinned')
            ->orderByDesc('last_post_at')
            ->paginate(config('forum.threads_per_page'));

        return view('forum.category', ['slug' => $category, 'info' => $info, 'threads' => $threads]);
    }

    public function thread(Request $request, ForumThread $thread, ?string $slug = null): View|RedirectResponse
    {
        if ($slug !== $thread->slug) {
            return redirect()->to($thread->url().($request->getQueryString() ? '?'.$request->getQueryString() : ''), 301);
        }

        $posts = $thread->posts()->with('user')->orderBy('id')->paginate(config('forum.posts_per_page'));
        $firstId = $thread->posts()->min('id');

        return view('forum.thread', ['thread' => $thread, 'posts' => $posts, 'firstId' => $firstId]);
    }

    public function create(Request $request): View
    {
        return view('forum.create', [
            'categories' => $this->categories($request->user()),
            'selected' => $request->query('category'),
        ]);
    }

    public function store(Request $request): RedirectResponse
    {
        $user = $this->poster($request);

        $data = $request->validate([
            'category' => ['required', Rule::in(array_keys($this->categories($user)))],
            'title' => ['required', 'string', 'min:5', 'max:120'],
            'body' => ['required', 'string', 'min:2', 'max:10000'],
        ]);

        $thread = DB::transaction(function () use ($data, $user) {
            $thread = ForumThread::create([
                'category' => $data['category'],
                'user_id' => $user->id,
                'title' => $data['title'],
                'slug' => Str::limit(Str::slug($data['title']), 120, '') ?: 'thread',
                'last_post_at' => now(),
            ]);
            $thread->posts()->create(['user_id' => $user->id, 'body' => $data['body']]);
            $thread->refreshStats();

            return $thread;
        });

        return redirect()->to($thread->url());
    }

    public function reply(Request $request, ForumThread $thread): RedirectResponse
    {
        $user = $this->poster($request);
        abort_if($thread->locked && ! $user->is_admin, 403, 'This thread is locked.');

        $data = $request->validate(['body' => ['required', 'string', 'min:2', 'max:10000']]);

        $post = $thread->posts()->create(['user_id' => $user->id, 'body' => $data['body']]);
        $thread->refreshStats();

        return redirect()->to($this->postUrl($post));
    }

    public function edit(Request $request, ForumPost $post): View
    {
        abort_unless($request->user()->canModify($post), 403);

        return view('forum.edit', [
            'post' => $post,
            'thread' => $post->thread,
            'opening' => $post->isOpening(),
            'categories' => $this->categories($request->user()),
        ]);
    }

    public function update(Request $request, ForumPost $post): RedirectResponse
    {
        abort_unless($request->user()->canModify($post), 403);
        $thread = $post->thread;
        $opening = $post->isOpening();

        $rules = ['body' => ['required', 'string', 'min:2', 'max:10000']];
        if ($opening) {
            $rules['title'] = ['required', 'string', 'min:5', 'max:120'];
            $rules['category'] = ['required', Rule::in(array_keys($this->categories($request->user())))];
        }
        $data = $request->validate($rules);

        $post->update(['body' => $data['body'], 'edited_at' => now()]);
        if ($opening) {
            $thread->update([
                'title' => $data['title'],
                'slug' => Str::limit(Str::slug($data['title']), 120, '') ?: 'thread',
                'category' => $data['category'],
            ]);
        }

        return redirect()->to($this->postUrl($post));
    }

    public function destroyPost(Request $request, ForumPost $post): RedirectResponse
    {
        abort_unless($request->user()->canModify($post), 403);
        $thread = $post->thread;

        if ($post->isOpening()) {
            // The opening post goes only with the whole thread.
            return $this->destroyThread($request, $thread);
        }

        $post->delete();
        $thread->refreshStats();

        return redirect()->to($thread->url())->with('status', 'The reply was deleted.');
    }

    public function destroyThread(Request $request, ForumThread $thread): RedirectResponse
    {
        $user = $request->user();
        // Owners may delete their thread only while nobody has answered.
        $own = $thread->user_id === $user->id && $thread->posts_count <= 1 && ! $user->isBanned();
        abort_unless($user->is_admin || $own, 403, 'Threads with replies can only be removed by a moderator.');

        $category = $thread->category;
        $thread->delete();

        return redirect()->route('forum.category', $category)->with('status', 'The thread was deleted.');
    }

    public function toggle(Request $request, ForumThread $thread, string $flag): RedirectResponse
    {
        abort_unless($request->user()->is_admin, 403);

        $thread->update([$flag => ! $thread->$flag]);

        return back();
    }

    public function ban(Request $request, User $user): RedirectResponse
    {
        abort_unless($request->user()->is_admin && ! $user->is_admin, 403);

        $user->forceFill(['banned_at' => $user->isBanned() ? null : now()])->save();

        return back()->with('status', $user->isBanned() ? "{$user->name} can no longer post." : "{$user->name} can post again.");
    }

    /** Categories the user may start threads in (all of them for showing). */
    private function categories(?User $user = null): array
    {
        $all = config('forum.categories');
        if (func_num_args() === 0) {
            return $all;
        }

        return array_filter($all, fn ($c) => empty($c['staff_only']) || $user?->is_admin);
    }

    private function categoryOrFail(string $slug): array
    {
        $info = config("forum.categories.$slug");
        abort_if($info === null, 404);

        return $info;
    }

    private function poster(Request $request): User
    {
        $user = $request->user();
        abort_if($user->isBanned(), 403, 'Your account can no longer post in the forum.');

        return $user;
    }

    private function postUrl(ForumPost $post): string
    {
        $thread = $post->thread;
        $before = $thread->posts()->where('id', '<', $post->id)->count();
        $page = intdiv($before, config('forum.posts_per_page')) + 1;

        return $thread->url().($page > 1 ? "?page=$page" : '')."#post-{$post->id}";
    }
}
