@extends('layouts.site', ['title' => 'Confirm your email'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-auth">
    @if (session('status'))
        <p class="notice" role="status">{{ session('status') }}</p>
    @endif

    <h1>Check your email</h1>
    <p class="muted">
        We sent a link to <strong>{{ auth()->user()->email }}</strong>. Open it to confirm your account,
        then you can start threads and reply. You can already read everything.
    </p>
    <p class="muted small">Nothing arrived after a few minutes? Look in the spam folder, or send it again.</p>

    <form method="post" action="{{ route('verification.send') }}" class="forum-actions">
        @csrf
        <button class="btn btn-primary" type="submit">Send the link again</button>
        <a class="btn btn-ghost" href="{{ route('forum') }}">Go to the forum</a>
    </form>
</div>
@endsection
