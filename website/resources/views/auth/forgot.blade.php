@extends('layouts.site', ['title' => 'Forgot your password'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-auth">
    <h1>Forgot your password?</h1>
    <p class="muted">Type the email of your account and we will send you a link to choose a new password.</p>

    @if (session('status'))
        <p class="notice" role="status">{{ session('status') }}</p>
    @endif

    <form class="glass forum-form" method="post" action="{{ route('password.email') }}">
        @csrf
        <label class="field">
            <span>Email</span>
            <input type="email" name="email" value="{{ old('email') }}" required autocomplete="email" autofocus>
        </label>
        @error('email')<p class="field-error">{{ $message }}</p>@enderror

        <button class="btn btn-primary" type="submit">Send the link</button>
    </form>

    <p class="muted"><a href="{{ route('login') }}">Back to log in</a></p>
</div>
@endsection
