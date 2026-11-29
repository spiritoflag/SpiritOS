<?php

namespace App\Models;

use App\Support\ForumText;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ForumPost extends Model
{
    protected $fillable = ['thread_id', 'user_id', 'body', 'edited_at'];

    protected function casts(): array
    {
        return ['edited_at' => 'datetime'];
    }

    public function thread(): BelongsTo
    {
        return $this->belongsTo(ForumThread::class, 'thread_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function html(): string
    {
        return ForumText::render($this->body);
    }

    /** The first post of a thread is the thread itself: it goes away only with the thread. */
    public function isOpening(): bool
    {
        return $this->id === $this->thread->posts()->min('id');
    }
}
