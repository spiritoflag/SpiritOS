@extends('layouts.site', ['title' => $page['title']])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap docs">
    <aside class="docs-nav" aria-label="Documentation">
        <button class="docs-nav-toggle" type="button" aria-expanded="false" data-docs-toggle>Documentation menu</button>
        <div class="docs-nav-list" data-docs-list>
            @foreach ($sections as $section => $pages)
                <h2>{{ $section }}</h2>
                <ul>
                    @foreach ($pages as $item)
                        <li>
                            <a href="{{ route('docs', $item['slug']) }}"
                               @if ($item['slug'] === $page['slug']) class="active" aria-current="page" @endif>{{ $item['title'] }}</a>
                        </li>
                    @endforeach
                </ul>
            @endforeach
        </div>
    </aside>

    <article class="prose">
        <p class="crumb">{{ $page['section'] }}</p>
        {!! $page['html'] !!}

        <nav class="pager" aria-label="Previous and next page">
            @if ($page['previous'])
                <a class="glass" href="{{ route('docs', $page['previous']['slug']) }}"><span>Previous</span>{{ $page['previous']['title'] }}</a>
            @else
                <span></span>
            @endif
            @if ($page['next'])
                <a class="glass next" href="{{ route('docs', $page['next']['slug']) }}"><span>Next</span>{{ $page['next']['title'] }}</a>
            @endif
        </nav>
    </article>

    @if (count($page['toc']) > 1)
        <aside class="toc" aria-label="On this page">
            <h2>On this page</h2>
            <ul>
                @foreach ($page['toc'] as $entry)
                    <li><a href="#{{ $entry['id'] }}">{{ $entry['title'] }}</a></li>
                @endforeach
            </ul>
        </aside>
    @endif
</div>
@endsection
