<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ForumThread extends Model
{
    protected $fillable = ['category', 'user_id', 'title', 'slug', 'pinned', 'locked', 'posts_count', 'last_post_at'];

    protected function casts(): array
    {
        return [
            'pinned' => 'boolean',
            'locked' => 'boolean',
            'last_post_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function posts(): HasMany
    {
        return $this->hasMany(ForumPost::class, 'thread_id');
    }

    public function lastPost(): \Illuminate\Database\Eloquent\Relations\HasOne
    {
        return $this->hasOne(ForumPost::class, 'thread_id')->latestOfMany();
    }

    public function categoryName(): string
    {
        return config("forum.categories.{$this->category}.name", $this->category);
    }

    public function url(): string
    {
        return route('forum.thread', [$this, $this->slug]);
    }

    /** Recounts the posts and the last activity after a post is added or removed. */
    public function refreshStats(): void
    {
        $this->posts_count = $this->posts()->count();
        $this->last_post_at = $this->posts()->max('created_at') ?? $this->created_at;
        $this->save();
    }
}
