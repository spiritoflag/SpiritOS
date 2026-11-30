@extends('layouts.site', ['title' => 'Choose a new password'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-auth">
    <h1>Choose a new password</h1>

    <form class="glass forum-form" method="post" action="{{ route('password.update') }}">
        @csrf
        <input type="hidden" name="token" value="{{ $token }}">

        <label class="field">
            <span>Email</span>
            <input type="email" name="email" value="{{ old('email', $email) }}" required autocomplete="email">
        </label>
        @error('email')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>New password (at least 8 characters)</span>
            <input type="password" name="password" required minlength="8" autocomplete="new-password" autofocus>
        </label>
        @error('password')<p class="field-error">{{ $message }}</p>@enderror

        <label class="field">
            <span>New password again</span>
            <input type="password" name="password_confirmation" required minlength="8" autocomplete="new-password">
        </label>

        <button class="btn btn-primary" type="submit">Save the new password</button>
    </form>
</div>
@endsection
