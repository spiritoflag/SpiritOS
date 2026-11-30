{{-- Top of every forum page: where you are, and your account. --}}
<div class="forum-bar">
    <nav class="forum-crumbs" aria-label="Forum location">
        <a href="{{ route('forum') }}">Forum</a>
        @foreach ($crumbs ?? [] as $label => $url)
            <span aria-hidden="true">/</span>
            @if ($url)
                <a href="{{ $url }}">{{ $label }}</a>
            @else
                <span>{{ $label }}</span>
            @endif
        @endforeach
    </nav>
    <div class="forum-account">
        @auth
            <span class="muted small">Signed in as <strong>{{ auth()->user()->name }}</strong>@if (auth()->user()->is_admin) <span class="badge">Moderator</span>@endif</span>
            <form method="post" action="{{ route('logout') }}">
                @csrf
                <button class="btn btn-ghost btn-sm" type="submit">Log out</button>
            </form>
        @else
            <a class="btn btn-ghost btn-sm" href="{{ route('login') }}">Log in</a>
            <a class="btn btn-primary btn-sm" href="{{ route('register') }}">Create account</a>
        @endauth
    </div>
</div>

@if (session('status'))
    <p class="notice" role="status">{{ session('status') }}</p>
@endif
@auth
    @if (auth()->user()->isBanned())
        <p class="notice notice-warn">A moderator has stopped your account from posting. You can still read the forum.</p>
    @elseif (! auth()->user()->hasVerifiedEmail())
        <p class="notice notice-warn">Confirm your email to start threads and reply: open the link we sent you.
            <a href="{{ route('verification.notice') }}">Send it again</a></p>
    @endif
@endauth
