@extends('layouts.site', ['title' => 'Create account'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-auth">
    <h1>Create an account</h1>
    <p class="muted">Free. Your email is never shown to anyone; only your name appears next to your posts.</p>

    <form class="glass forum-form" method="post" action="{{ url('/register') }}">
        @csrf
        <input type="hidden" name="started" value="{{ $started }}">
        {{-- Left empty by people; bots fill every field. --}}
        <label class="hp" aria-hidden="true">Website <input name="website" tabindex="-1" autocomplete="off"></label>

        <label class="field">
            <span>Name shown in the forum</span>
            <input name="name" value="{{ old('name') }}" required minlength="3" maxlength="30" autocomplete="nickname" autofocus>
        </label>
        @error('name')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>Email</span>
            <input type="email" name="email" value="{{ old('email') }}" required maxlength="190" autocomplete="email">
        </label>
        @error('email')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>Password (at least 8 characters)</span>
            <input type="password" name="password" required minlength="8" autocomplete="new-password">
        </label>
        @error('password')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>Password again</span>
            <input type="password" name="password_confirmation" required minlength="8" autocomplete="new-password">
        </label>

        <p class="muted small">Be kind and stay on topic. Moderators remove spam, insults and illegal content.</p>

        <button class="btn btn-primary" type="submit">Create account</button>
    </form>

    <p class="muted">Already have an account? <a href="{{ route('login') }}">Log in</a>.</p>
</div>
@endsection
