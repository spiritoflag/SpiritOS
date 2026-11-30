@extends('layouts.site', ['title' => $thread->title.' – Forum', 'description' => Str::limit(strip_tags($posts->first()?->html() ?? ''), 155)])

@section('body-class', 'docs-page')

@section('content')
@php($me = auth()->user())
<div class="wrap forum">
    @include('forum.bar', ['crumbs' => [$thread->categoryName() => route('forum.category', $thread->category), $thread->title => null]])

    <header class="forum-head">
        <div>
            <h1>
                @if ($thread->pinned)<span class="badge">Pinned</span>@endif
                @if ($thread->locked)<span class="badge badge-dim">Locked</span>@endif
                {{ $thread->title }}
            </h1>
        </div>
        @if ($me?->is_admin)
            <div class="forum-tools">
                <form method="post" action="{{ route('forum.thread.toggle', [$thread, 'pinned']) }}">@csrf
                    <button class="btn btn-ghost btn-sm">{{ $thread->pinned ? 'Unpin' : 'Pin' }}</button></form>
                <form method="post" action="{{ route('forum.thread.toggle', [$thread, 'locked']) }}">@csrf
                    <button class="btn btn-ghost btn-sm">{{ $thread->locked ? 'Unlock' : 'Lock' }}</button></form>
                <form method="post" action="{{ route('forum.thread.destroy', $thread) }}" data-confirm="Delete this whole thread with all its replies?">@csrf @method('delete')
                    <button class="btn btn-ghost btn-sm btn-danger">Delete thread</button></form>
            </div>
        @endif
    </header>

    <ol class="forum-posts">
        @foreach ($posts as $post)
            <li class="forum-post glass" id="post-{{ $post->id }}">
                <header>
                    <span class="avatar" aria-hidden="true">{{ Str::upper(Str::substr($post->user->name, 0, 1)) }}</span>
                    <div>
                        <strong>{{ $post->user->name }}</strong>
                        @if ($post->user->is_admin)<span class="badge">Moderator</span>@endif
                        @if ($post->user_id === $thread->user_id && $post->id !== $firstId)<span class="badge badge-dim">Author</span>@endif
                        <div class="muted small">
                            <a class="muted" href="#post-{{ $post->id }}"><time datetime="{{ $post->created_at->toIso8601String() }}" title="{{ $post->created_at->format('j M Y, H:i') }} UTC">{{ $post->created_at->diffForHumans() }}</time></a>
                            @if ($post->edited_at) · edited @endif
                        </div>
                    </div>
                </header>
                <div class="prose forum-body">{!! $post->html() !!}</div>

                @if ($me && ($me->canModify($post) || ($me->is_admin && ! $post->user->is_admin)))
                    <footer class="forum-post-tools">
                        @if ($me->canModify($post))
                            <a class="btn btn-ghost btn-sm" href="{{ route('forum.post.edit', $post) }}">Edit</a>
                            @if ($post->id !== $firstId || $me->is_admin || $thread->posts_count <= 1)
                                <form method="post" action="{{ route('forum.post.destroy', $post) }}"
                                      data-confirm="{{ $post->id === $firstId ? 'This deletes the whole thread. Continue?' : 'Delete this reply?' }}">
                                    @csrf @method('delete')
                                    <button class="btn btn-ghost btn-sm btn-danger">Delete</button>
                                </form>
                            @endif
                        @endif
                        @if ($me->is_admin && ! $post->user->is_admin)
                            <form method="post" action="{{ route('forum.user.ban', $post->user) }}"
                                  data-confirm="{{ $post->user->isBanned() ? 'Let '.$post->user->name.' post again?' : 'Stop '.$post->user->name.' from posting?' }}">
                                @csrf
                                <button class="btn btn-ghost btn-sm btn-danger">{{ $post->user->isBanned() ? 'Unban' : 'Ban' }} {{ $post->user->name }}</button>
                            </form>
                        @endif
                    </footer>
                @endif
            </li>
        @endforeach
    </ol>

    {{ $posts->links() }}

    <section class="forum-reply glass" id="reply">
        @guest
            <p><a href="{{ route('login') }}">Log in</a> or <a href="{{ route('register') }}">create a free account</a> to reply.</p>
        @else
            @if ($thread->locked && ! $me->is_admin)
                <p class="muted">This thread is locked. No new replies.</p>
            @elseif ($me->isBanned())
                <p class="muted">Your account can no longer post.</p>
            @elseif (! $me->hasVerifiedEmail())
                <p class="muted">Confirm your email to reply: open the link we sent you, or <a href="{{ route('verification.notice') }}">send it again</a>.</p>
            @else
                <h2>Reply</h2>
                <form method="post" action="{{ route('forum.reply', $thread) }}">
                    @csrf
                    @include('forum.editor', ['value' => old('body'), 'rows' => 6])
                    <button class="btn btn-primary" type="submit">Post reply</button>
                </form>
            @endif
        @endguest
    </section>
</div>
@endsection
