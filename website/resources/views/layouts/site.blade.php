<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ isset($title) ? $title.' – Spirit OS' : 'Spirit OS – Gaming with the comfort of Windows, the freedom of Linux' }}</title>
    <meta name="description" content="{{ $description ?? 'Spirit OS is a free and open-source gaming operating system that looks and works like Windows 11, runs Windows programs with a double-click, and is built on Bazzite.' }}">
    <meta name="theme-color" content="#0a0f1f">
    <link rel="icon" href="{{ asset('favicon.svg') }}" type="image/svg+xml">
    <link rel="stylesheet" href="{{ asset('css/site.css') }}?v={{ @filemtime(public_path('css/site.css')) }}">
    <script src="{{ asset('js/site.js') }}?v={{ @filemtime(public_path('js/site.js')) }}" defer></script>
</head>
<body class="@yield('body-class')">
<a class="skip" href="#main">Skip to content</a>

<header class="topbar" data-topbar>
    <div class="wrap topbar-inner">
        <a class="brand" href="{{ route('home') }}">
            <img src="{{ asset('img/logo.svg') }}" alt="" width="30" height="30">
            <span>Spirit OS</span>
        </a>
        <button class="menu-toggle" type="button" aria-expanded="false" aria-controls="nav" data-menu-toggle>
            <span class="sr-only">Menu</span><span class="bars" aria-hidden="true"></span>
        </button>
        <nav id="nav" class="nav" data-nav>
            <a href="{{ route('home') }}#features">Features</a>
            <a href="{{ route('home') }}#community">Community &amp; Docs</a>
            <a href="{{ route('docs') }}" @class(['active' => request()->routeIs('docs')])>Documentation</a>
            <a href="{{ route('forum') }}" @class(['active' => request()->routeIs('forum*', 'login', 'register')])>Forum</a>
            @include('partials.coffee', ['size' => 'btn-sm'])
            <a class="btn btn-primary btn-sm" href="{{ route('home') }}#download">Download</a>
        </nav>
    </div>
</header>

<main id="main">
    @yield('content')
</main>

<footer class="footer">
    <div class="wrap footer-grid">
        <div>
            <a class="brand" href="{{ route('home') }}">
                <img src="{{ asset('img/logo.svg') }}" alt="" width="26" height="26">
                <span>Spirit OS</span>
            </a>
            <p class="muted">Gaming with the comfort of Windows and the freedom of Linux.
                Free and open source, under the <a href="{{ route('docs', 'source-code') }}">GPL 3.0</a>.</p>
            <p class="powered">
                Powered by <a href="https://bazzite.gg" rel="noopener">Bazzite</a>,
                made by the <a href="https://universal-blue.org" rel="noopener">Universal Blue</a> community.
            </p>
        </div>
        <div>
            <h3>Spirit OS</h3>
            <a href="{{ route('home') }}#features">Features</a>
            <a href="{{ route('home') }}#download">Download</a>
            <a href="{{ route('docs', 'requirements') }}">System requirements</a>
        </div>
        <div>
            <h3>Help</h3>
            <a href="{{ route('docs') }}">Documentation</a>
            <a href="{{ route('docs', 'terminal-commands') }}">Terminal commands</a>
            <a href="{{ route('docs', 'troubleshooting') }}">Troubleshooting</a>
            <a href="{{ route('docs', 'faq') }}">FAQ</a>
            <a href="{{ route('forum') }}">Forum</a>
            <a href="{{ route('docs', 'help') }}">Report a bug</a>
            <a href="{{ route('docs', 'release-notes') }}">Release notes</a>
            <a href="{{ config('spirit.community.source') ?: route('docs', 'source-code') }}">Source code</a>
        </div>
        <div>
            <h3>Thanks to</h3>
            <a href="https://bazzite.gg" rel="noopener">Bazzite</a>
            <a href="https://fedoraproject.org" rel="noopener">Fedora</a>
            <a href="https://kde.org" rel="noopener">KDE</a>
            <a href="{{ route('docs', 'credits') }}">All credits</a>
        </div>
    </div>
    <div class="wrap legal">
        Spirit OS is an independent project, not affiliated with Bazzite, Universal Blue, Fedora, Valve or Microsoft.
        Windows is a trademark of Microsoft. Steam is a trademark of Valve.
    </div>
</footer>
</body>
</html>
