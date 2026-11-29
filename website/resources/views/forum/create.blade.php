@extends('layouts.site', ['title' => 'Start a thread – Forum'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-narrow">
    @include('forum.bar', ['crumbs' => ['Start a thread' => null]])

    <h1>Start a thread</h1>

    @if (auth()->user()->isBanned())
        <p class="muted">Your account can no longer post.</p>
    @else
        <form class="glass forum-form" method="post" action="{{ route('forum.store') }}">
            @csrf
            <label class="field">
                <span>Category</span>
                <select name="category" required>
                    @foreach ($categories as $slug => $cat)
                        <option value="{{ $slug }}" @selected(old('category', $selected) === $slug)>{{ $cat['name'] }}</option>
                    @endforeach
                </select>
            </label>
            @error('category')<p class="field-error">{{ $message }}</p>@enderror

            <label class="field">
                <span>Title</span>
                <input name="title" value="{{ old('title') }}" required minlength="5" maxlength="120"
                       placeholder="For example: Wi-Fi does not work on my laptop">
            </label>
            @error('title')<p class="field-error">{{ $message }}</p>@enderror

            @include('forum.editor', ['value' => old('body')])
            <p class="muted small">Asking for help? Say which edition (AMD/Intel or NVIDIA) you installed and what hardware you have.</p>

            <button class="btn btn-primary" type="submit">Post thread</button>
        </form>
    @endif
</div>
@endsection
