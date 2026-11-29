@if ($threads->isEmpty())
    <p class="glass forum-empty">{{ $empty }}</p>
@else
    <ul class="forum-threads glass">
        @foreach ($threads as $thread)
            <li>
                <div class="forum-thread-main">
                    <a class="forum-thread-title" href="{{ $thread->url() }}">
                        @if ($thread->pinned)<span class="badge">Pinned</span>@endif
                        @if ($thread->locked)<span class="badge badge-dim">Locked</span>@endif
                        {{ $thread->title }}
                    </a>
                    <span class="muted small">
                        by {{ $thread->user->name }}
                        @if (! empty($showCategory)) in <a href="{{ route('forum.category', $thread->category) }}">{{ $thread->categoryName() }}</a>@endif
                    </span>
                </div>
                <div class="forum-thread-meta muted small">
                    <span>{{ max(0, $thread->posts_count - 1) }} {{ Str::plural('reply', max(0, $thread->posts_count - 1)) }}</span>
                    <time datetime="{{ $thread->last_post_at?->toIso8601String() }}" title="{{ $thread->last_post_at?->format('j M Y, H:i') }} UTC">{{ $thread->last_post_at?->diffForHumans() }}</time>
                </div>
            </li>
        @endforeach
    </ul>
@endif
