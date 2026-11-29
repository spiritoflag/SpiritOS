@if ($paginator->hasPages())
    <nav class="forum-pages" aria-label="Pages">
        @if ($paginator->onFirstPage())
            <span class="btn btn-ghost btn-sm btn-disabled">Previous</span>
        @else
            <a class="btn btn-ghost btn-sm" href="{{ $paginator->previousPageUrl() }}" rel="prev">Previous</a>
        @endif

        @foreach ($elements as $element)
            @if (is_string($element))
                <span class="muted">{{ $element }}</span>
            @endif
            @if (is_array($element))
                @foreach ($element as $page => $url)
                    @if ($page == $paginator->currentPage())
                        <span class="btn btn-primary btn-sm" aria-current="page">{{ $page }}</span>
                    @else
                        <a class="btn btn-ghost btn-sm" href="{{ $url }}">{{ $page }}</a>
                    @endif
                @endforeach
            @endif
        @endforeach

        @if ($paginator->hasMorePages())
            <a class="btn btn-ghost btn-sm" href="{{ $paginator->nextPageUrl() }}" rel="next">Next</a>
        @else
            <span class="btn btn-ghost btn-sm btn-disabled">Next</span>
        @endif
    </nav>
@endif
