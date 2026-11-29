@extends('layouts.site', ['title' => 'Forum', 'description' => 'The Spirit OS community forum: questions, help, gaming, hardware, opinions and ideas.'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum">
    @include('forum.bar')

    <header class="forum-head">
        <div>
            <h1>Community forum</h1>
            <p class="muted">Ask questions, help others, share what you think about Spirit OS and suggest what comes next.</p>
        </div>
        <a class="btn btn-primary" href="{{ route('forum.create') }}">Start a thread</a>
    </header>

    <div class="forum-cats">
        @foreach ($categories as $slug => $cat)
            @php($s = $stats[$slug] ?? null)
            <a class="forum-cat glass" href="{{ route('forum.category', $slug) }}">
                <div>
                    <h2>{{ $cat['name'] }}</h2>
                    <p>{{ $cat['description'] }}</p>
                </div>
                <dl class="forum-count">
                    <div><dt>Threads</dt><dd>{{ $s->threads ?? 0 }}</dd></div>
                    <div><dt>Posts</dt><dd>{{ $s->posts ?? 0 }}</dd></div>
                </dl>
            </a>
        @endforeach
    </div>

    <h2 class="forum-sub">Latest activity</h2>
    @include('forum.list', ['threads' => $latest, 'showCategory' => true, 'empty' => 'Nobody has posted yet. Be the first!'])
</div>
@endsection
