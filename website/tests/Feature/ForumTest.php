<?php

namespace Tests\Feature;

use App\Models\ForumPost;
use App\Models\ForumThread;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Crypt;
use Tests\TestCase;

class ForumTest extends TestCase
{
    use RefreshDatabase;

    private function thread(User $user, string $title = 'My first thread', string $category = 'general'): ForumThread
    {
        $this->actingAs($user)->post('/forum', ['category' => $category, 'title' => $title, 'body' => 'Hello **world**'])->assertRedirect();

        return ForumThread::latest('id')->firstOrFail();
    }

    public function test_guests_can_read_but_not_post(): void
    {
        $thread = $this->thread(User::factory()->create());
        auth()->logout();

        $this->get('/forum')->assertOk()->assertSee('My first thread')->assertSee('Opinions &amp; reviews', false);
        $this->get('/forum/c/general')->assertOk()->assertSee('My first thread');
        $this->get($thread->url())->assertOk()->assertSee('<strong>world</strong>', false)->assertSee('create a free account');
        $this->get('/forum/new')->assertRedirect('/login');
        $this->post("/forum/t/{$thread->id}/reply", ['body' => 'hi'])->assertRedirect('/login');
        $this->get('/forum/c/nope')->assertNotFound();
    }

    public function test_register_logs_in_and_blocks_bots(): void
    {
        $this->get('/register')->assertOk();
        $form = ['name' => 'Gamer One', 'email' => 'g1@example.test', 'password' => 'secret123', 'password_confirmation' => 'secret123'];

        // Posted instantly or with the hidden field filled: refused.
        $this->post('/register', $form + ['started' => Crypt::encryptString((string) now()->timestamp)])->assertSessionHasErrors('name');
        $this->post('/register', $form + ['started' => Crypt::encryptString((string) (now()->timestamp - 10)), 'website' => 'x'])->assertSessionHasErrors('name');
        $this->assertGuest();

        $this->post('/register', $form + ['started' => Crypt::encryptString((string) (now()->timestamp - 10))])->assertRedirect('/forum');
        $this->assertAuthenticated();
        $this->assertFalse(User::first()->is_admin);

        auth()->logout();
        $this->post('/login', ['email' => 'g1@example.test', 'password' => 'wrong'])->assertSessionHasErrors('email');
        $this->post('/login', ['email' => 'g1@example.test', 'password' => 'secret123'])->assertRedirect('/forum');
    }

    public function test_posting_replying_and_counts(): void
    {
        $alice = User::factory()->create(['name' => 'alice']);
        $bob = User::factory()->create(['name' => 'bob']);
        $thread = $this->thread($alice);

        $this->assertSame('my-first-thread', $thread->slug);
        $this->get("/forum/t/{$thread->id}")->assertRedirect($thread->url());

        $this->actingAs($bob)->post("/forum/t/{$thread->id}/reply", ['body' => 'Nice <script>alert(1)</script> [x](javascript:alert(1)) ![p](https://e.test/a.png)'])
            ->assertRedirect();
        $thread->refresh();
        $this->assertSame(2, $thread->posts_count);

        $html = $this->get($thread->url())->assertOk()->getContent();
        $this->assertStringNotContainsString('<script>alert', $html);
        $this->assertStringNotContainsString('javascript:alert', $html);
        $this->assertStringNotContainsString('<img src="https://e.test', $html);
        $this->assertStringContainsString('rel="nofollow ugc noopener" target="_blank" href="https://e.test/a.png"', $html);

        // Regular users cannot post announcements.
        $this->actingAs($bob)->post('/forum', ['category' => 'announcements', 'title' => 'Fake news here', 'body' => 'x x'])
            ->assertSessionHasErrors('category');
    }

    public function test_owners_edit_and_delete_their_own_posts_only(): void
    {
        $alice = User::factory()->create(['name' => 'alice']);
        $bob = User::factory()->create(['name' => 'bob']);
        $thread = $this->thread($alice);
        $opening = $thread->posts()->first();

        $this->actingAs($bob)->get("/forum/p/{$opening->id}/edit")->assertForbidden();
        $this->actingAs($bob)->put("/forum/p/{$opening->id}", ['body' => 'hacked', 'title' => 'hacked!', 'category' => 'general'])->assertForbidden();

        $this->actingAs($alice)->put("/forum/p/{$opening->id}", ['body' => 'Edited body', 'title' => 'A better title', 'category' => 'help'])->assertRedirect();
        $thread->refresh();
        $this->assertSame(['A better title', 'a-better-title', 'help'], [$thread->title, $thread->slug, $thread->category]);
        $this->assertNotNull($opening->fresh()->edited_at);

        $this->actingAs($bob)->post("/forum/t/{$thread->id}/reply", ['body' => 'a reply']);
        $reply = ForumPost::latest('id')->first();

        // With a reply, Alice can no longer delete the whole thread; Bob deletes his reply.
        $this->actingAs($alice)->delete("/forum/p/{$opening->id}")->assertForbidden();
        $this->actingAs($alice)->delete("/forum/p/{$reply->id}")->assertForbidden();
        $this->actingAs($bob)->delete("/forum/p/{$reply->id}")->assertRedirect();
        $this->assertSame(1, $thread->fresh()->posts_count);

        // Alone again, she can delete it.
        $this->actingAs($alice)->delete("/forum/p/{$opening->id}")->assertRedirect('/forum/c/help');
        $this->assertSame(0, ForumThread::count());
        $this->assertSame(0, ForumPost::count());
    }

    public function test_moderators_pin_lock_delete_and_ban(): void
    {
        $mod = User::factory()->create(['name' => 'mod']);
        $this->artisan('forum:admin', ['email' => $mod->email])->assertSuccessful();
        $mod->refresh();
        $this->assertTrue($mod->is_admin);

        $troll = User::factory()->create(['name' => 'troll']);
        $thread = $this->thread($troll, 'Spam spam spam');

        $this->actingAs($troll)->post("/forum/t/{$thread->id}/pinned")->assertForbidden();
        $this->actingAs($mod)->post("/forum/t/{$thread->id}/locked")->assertRedirect();
        $this->assertTrue($thread->fresh()->locked);
        $this->actingAs($troll)->post("/forum/t/{$thread->id}/reply", ['body' => 'more spam'])->assertForbidden();

        $this->actingAs($mod)->post("/forum/u/{$troll->id}/ban")->assertRedirect();
        $this->assertTrue($troll->fresh()->isBanned());
        $this->actingAs($troll->fresh())->post('/forum', ['category' => 'general', 'title' => 'Still here', 'body' => 'hi there'])->assertForbidden();
        $this->actingAs($troll->fresh())->put('/forum/p/'.$thread->posts()->first()->id, ['body' => 'x x', 'title' => 'xxxxx', 'category' => 'general'])->assertForbidden();

        $this->actingAs($troll->fresh())->post("/forum/u/{$mod->id}/ban")->assertForbidden();

        $this->actingAs($mod)->post('/forum', ['category' => 'announcements', 'title' => 'Version 1 is out', 'body' => 'Download it now'])->assertRedirect();
        $this->actingAs($mod)->delete("/forum/t/{$thread->id}")->assertRedirect();
        $this->assertSame(['Version 1 is out'], ForumThread::pluck('title')->all());
    }

    public function test_site_pages_still_set_no_cookies(): void
    {
        $this->get('/')->assertOk()->assertSee(route('forum'), false);
        $this->assertSame([], $this->get('/')->headers->getCookies());
        $this->assertNotSame([], $this->get('/forum')->headers->getCookies());
    }
}
