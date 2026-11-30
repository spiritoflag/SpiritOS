@extends('layouts.site', ['title' => 'Log in'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-auth">
    <h1>Log in</h1>
    <p class="muted">Log in to post in the Spirit OS forum.</p>

    @if (session('status'))
        <p class="notice" role="status">{{ session('status') }}</p>
    @endif

    <form class="glass forum-form" method="post" action="{{ url('/login') }}">
        @csrf
        <label class="field">
            <span>Email</span>
            <input type="email" name="email" value="{{ old('email') }}" required autocomplete="email" autofocus>
        </label>
        @error('email')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>Password</span>
            <input type="password" name="password" required autocomplete="current-password">
        </label>

        <p class="small" style="margin:-6px 0 0"><a href="{{ route('password.request') }}">Forgot your password?</a></p>

        <label class="check"><input type="checkbox" name="remember" value="1" checked> Keep me logged in</label>

        <button class="btn btn-primary" type="submit">Log in</button>
    </form>

    <p class="muted">No account yet? <a href="{{ route('register') }}">Create one</a>, it is free.</p>
</div>
@endsection
