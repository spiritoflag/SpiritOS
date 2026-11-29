@extends('layouts.site', ['title' => 'Edit post – Forum'])

@section('body-class', 'docs-page')

@section('content')
<div class="wrap forum forum-narrow">
    @include('forum.bar', ['crumbs' => [$thread->title => $thread->url(), 'Edit' => null]])

    <h1>Edit {{ $opening ? 'thread' : 'reply' }}</h1>

    <form class="glass forum-form" method="post" action="{{ route('forum.post.update', $post) }}">
        @csrf @method('put')
        @if ($opening)
            <label class="field">
                <span>Category</span>
                <select name="category" required>
                    @foreach ($categories as $slug => $cat)
                        <option value="{{ $slug }}" @selected(old('category', $thread->category) === $slug)>{{ $cat['name'] }}</option>
                    @endforeach
                </select>
            </label>
            @error('category')<p class="field-error">{{ $message }}</p>@enderror

            <label class="field">
                <span>Title</span>
                <input name="title" value="{{ old('title', $thread->title) }}" required minlength="5" maxlength="120">
            </label>
            @error('title')<p class="field-error">{{ $message }}</p>@enderror
        @endif

        @include('forum.editor', ['value' => old('body', $post->body)])

        <div class="forum-actions">
            <button class="btn btn-primary" type="submit">Save</button>
            <a class="btn btn-ghost" href="{{ $thread->url() }}">Cancel</a>
        </div>
    </form>
</div>
@endsection
