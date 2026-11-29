@extends('layouts.site', ['title' => $info['name'].' – Forum', 'description' => $info['description']])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum">
    @include('forum.bar', ['crumbs' => [$info['name'] => null]])

    <header class="forum-head">
        <div>
            <h1>{{ $info['name'] }}</h1>
            <p class="muted">{{ $info['description'] }}</p>
        </div>
        @if (empty($info['staff_only']) || auth()->user()?->is_admin)
            <a class="btn btn-primary" href="{{ route('forum.create', ['category' => $slug]) }}">Start a thread</a>
        @endif
    </header>

    @include('forum.list', ['threads' => $threads, 'empty' => 'No threads here yet.'])
    {{ $threads->links() }}
</div>
@endsection
