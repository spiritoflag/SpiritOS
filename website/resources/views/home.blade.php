@extends('layouts.site')

@section('body-class', 'home')

@section('content')
{{-- Hero --}}
<section class="hero" style="--hero: url('{{ asset('img/night.webp') }}')">
    <div class="wrap hero-inner">
        <p class="eyebrow"><img src="{{ asset('img/logo.svg') }}" alt="" width="18" height="18"> Free &amp; open source &middot; Based on Bazzite</p>
        <h1>Gaming with the comfort of Windows.<br><span class="grad">The freedom of Linux.</span></h1>
        <p class="lead">
            Spirit OS looks and works like Windows 11, opens your Windows programs with a double-click,
            and comes with Steam, drivers and everything for gaming already installed.
            No setup. No tinkering. It just works.
        </p>
        <div class="actions">
            <a class="btn btn-primary btn-lg" href="#download">Download Spirit OS</a>
            <a class="btn btn-ghost btn-lg" href="{{ route('docs', 'try-live') }}">Try it without installing</a>
        </div>
        <figure class="hero-shot">
            <img src="{{ asset('img/desktop.webp') }}" width="1600" height="900"
                 alt="The Spirit OS desktop: a taskbar centered at the bottom, desktop icons for Recycle Bin, Install Spirit OS and This PC">
        </figure>
    </div>
</section>

<div id="features"></div>

{{-- Games --}}
<section class="band">
    <div class="wrap split">
        <div>
            <p class="kicker">Games</p>
            <h2>Play your favorite games</h2>
            <p>
                Steam is ready on the taskbar, with Proton to run Windows games. Lutris and Heroic bring
                in Epic, GOG, EA, Ubisoft, Battle.net and your old CDs. Controllers work when you plug them in,
                and HDR, variable refresh rate and the newest graphics drivers are already set up.
            </p>
            <ul class="ticks">
                <li>Steam, Lutris, Heroic and ProtonPlus pre-installed</li>
                <li>MangoHud, gamescope, GameMode and one-word launch options</li>
                <li>Newest DLSS for NVIDIA with <code>spirit-dlss</code>, FSR&nbsp;4 for AMD</li>
            </ul>
            <p class="small muted">
                Is your game compatible? Check <a href="https://www.protondb.com" rel="noopener">ProtonDB</a>
                and <a href="https://areweanticheatyet.com" rel="noopener">Are We Anti-Cheat Yet</a>.
            </p>
            <a class="link-arrow" href="{{ route('docs', 'gaming') }}">Gaming guide</a>
        </div>
        <div class="tiles">
            @foreach ([['Steam', 'Your library, with Proton for Windows games'], ['Lutris', 'Every other store and emulators'], ['Heroic', 'Epic Games, GOG and Amazon'], ['Controllers', 'Xbox, PlayStation, Switch, wheels']] as [$name, $text])
                <div class="tile glass"><strong>{{ $name }}</strong><span>{{ $text }}</span></div>
            @endforeach
        </div>
    </div>
</section>

{{-- Windows programs --}}
<section class="band band-alt">
    <div class="wrap split reverse">
        <div>
            <p class="kicker">Windows programs</p>
            <h2>Double-click an .exe. That's it.</h2>
            <p>
                Installers show their own wizard and the program lands in the Start menu, like on Windows.
                Each program sees drives C:, D: and E:, and File Explorer understands paths like
                <code>C:\Users\you\Documents</code> or <code>%APPDATA%</code>.
            </p>
            <p>
                Something tricky? Right-click it: run it as a game through Proton, or give it a C: drive of its own.
            </p>
            <a class="link-arrow" href="{{ route('docs', 'windows-programs') }}">How Windows programs work</a>
        </div>
        <figure class="shot glass">
            <img src="{{ asset('img/welcome.webp') }}" width="1000" height="660" loading="lazy"
                 alt="The Spirit OS Welcome window with shortcuts for apps, Steam, Windows programs and This PC">
        </figure>
    </div>
</section>

{{-- Updates --}}
<section class="band">
    <div class="wrap">
        <div class="center-head">
            <p class="kicker">Updates</p>
            <h2><span class="flip" data-flip="Upgrade|Roll back">Upgrade</span> fearlessly</h2>
            <p class="lead-sm">
                The whole system is replaced as one piece, and the previous version always stays on your computer.
                If an update gives you trouble, pick the previous one when you switch on. That's all.
            </p>
        </div>
        <div class="cards three">
            <div class="card glass">
                <h3>Always current</h3>
                <p>When Bazzite releases a new version, your Spirit OS builds itself again on top of it at night and starts it with the next restart.</p>
            </div>
            <div class="card glass">
                <h3>Same drivers as Bazzite</h3>
                <p>Kernel, graphics drivers and firmware are exactly Bazzite's. If an update would change them, it stops and your system stays as it is.</p>
            </div>
            <div class="card glass">
                <h3>One step back</h3>
                <p>Every update keeps the version before it. Choose it in the start menu, or run <code>sudo bootc rollback</code>.</p>
            </div>
        </div>
        <a class="link-arrow centered" href="{{ route('docs', 'updates') }}">Updates and rollback</a>
    </div>
</section>

{{-- Security --}}
<section class="band band-alt">
    <div class="wrap split">
        <div>
            <p class="kicker">Security</p>
            <h2>Secure by design</h2>
            <p>
                The system files are read-only, so neither a bad program nor a wrong command can damage them.
                Updates start from signed Bazzite images, and every signature is checked before anything is installed.
            </p>
            <ul class="ticks">
                <li>Full-disk encryption with a start-up password (LUKS2), like BitLocker</li>
                <li>Secure Boot support with Universal Blue's signed kernel</li>
                <li>Apps from Flathub run in a sandbox</li>
                <li>No diagnostic data is sent by Spirit OS</li>
            </ul>
        </div>
        <div class="shield glass" aria-hidden="true">
            <img src="{{ asset('img/logo.svg') }}" alt="" width="120" height="120">
        </div>
    </div>
</section>

{{-- Hardware --}}
<section class="band">
    <div class="wrap">
        <div class="center-head">
            <p class="kicker">Hardware</p>
            <h2>Works with your hardware, not against it</h2>
            <p class="lead-sm">Nothing to download, nothing to install. The drivers come from Bazzite, which supports more hardware out of the box than almost anything else.</p>
        </div>
        <div class="cards three">
            <div class="card glass">
                <h3>Graphics</h3>
                <p>The newest Mesa drivers for AMD and Intel, and NVIDIA's own driver in the NVIDIA edition. Video acceleration included.</p>
            </div>
            <div class="card glass">
                <h3>Controllers</h3>
                <p>Xbox, PlayStation, Switch, 8BitDo, steering wheels and many more work as soon as you plug them in.</p>
            </div>
            <div class="card glass">
                <h3>Everything else</h3>
                <p>Extra Wi-Fi drivers, DisplayLink docks, RGB, laptops from ASUS and Framework, printers and more.</p>
            </div>
        </div>
        <a class="link-arrow centered" href="{{ route('docs', 'hardware') }}">Hardware and drivers</a>
    </div>
</section>

{{-- Apps --}}
<section class="band band-alt">
    <div class="wrap split reverse">
        <div data-tabs>
            <p class="kicker">Apps</p>
            <h2>Run your favorite
                <span class="tabs" role="tablist">
                    <button type="button" role="tab" aria-selected="true" data-tab="apps">apps</button>
                    <button type="button" role="tab" aria-selected="false" data-tab="containers">containers</button>
                    <button type="button" role="tab" aria-selected="false" data-tab="everything">everything</button>
                </span>
            </h2>
            <div class="tab-panel" data-panel="apps">
                <p>
                    The Store has thousands of apps from Flathub: browsers, chat, music, office, video editing and games.
                    Search, click Install, done. The Welcome window even has a list of popular apps to tick.
                </p>
            </div>
            <div class="tab-panel" data-panel="containers" hidden>
                <p>
                    Need something from Ubuntu, Arch or Fedora? Distrobox runs it in a container that feels native,
                    with your files, graphics and sound. <code>apt</code>, <code>pacman</code> and the AUR are one command away.
                </p>
            </div>
            <div class="tab-panel" data-panel="everything" hidden>
                <p>
                    Homebrew for command-line tools, Wine and Proton for Windows software, Waydroid for Android apps,
                    and virtual machines. If it runs on a PC, there is a way.
                </p>
            </div>
            <a class="link-arrow" href="{{ route('docs', 'apps') }}">Installing apps</a>
        </div>
        <figure class="shot glass">
            <img src="{{ asset('img/store.webp') }}" width="1600" height="900" loading="lazy"
                 alt="The app store in Spirit OS showing trending apps from Flathub">
        </figure>
    </div>
</section>

{{-- Languages --}}
<section class="band">
    <div class="wrap">
        <div class="center-head">
            <p class="kicker">Languages</p>
            <h2>Speaks your language</h2>
            <p class="lead-sm">
                Pick your language on the first page of Setup and the installed system starts in it, with your
                keyboard layout. Setup, the Welcome window, the desktop and Firefox are all translated, in both
                editions. The desktop speaks 45 more languages on top.
            </p>
        </div>
        <ul class="langs" aria-label="Languages">
            @foreach (['English', 'Română', 'Deutsch', 'Français', 'Español', 'Italiano', 'Português', 'Português (Brasil)', 'Nederlands', 'Polski', 'Čeština', 'Magyar', 'Svenska', 'Dansk', 'Suomi', 'Norsk bokmål', 'Türkçe', 'Ελληνικά', 'Українська', 'Български'] as $language)
                <li class="glass">{{ $language }}</li>
            @endforeach
        </ul>
        <a class="link-arrow centered" href="{{ route('docs', 'faq') }}#languages">Languages in each edition</a>
    </div>
</section>

{{-- Community & Docs --}}
<section class="band" id="community">
    <div class="wrap">
        <div class="center-head">
            <p class="kicker">Community &amp; Docs</p>
            <h2>Help is one click away</h2>
        </div>
        <div class="cards three">
            <a class="card glass card-link" href="{{ route('docs') }}">
                <h3>Documentation</h3>
                <p>Installing, using Spirit OS, gaming, Windows programs and fixing problems, step by step.</p>
                <span class="link-arrow">Read the docs</span>
            </a>
            <a class="card glass card-link" href="{{ route('docs', 'terminal-commands') }}">
                <h3>Terminal commands</h3>
                <p>Every command you can use on Spirit OS, from <code>spirit-theme</code> to the whole <code>ujust</code> toolbox.</p>
                <span class="link-arrow">See all commands</span>
            </a>
            <a class="card glass card-link" href="{{ route('docs', 'faq') }}">
                <h3>FAQ</h3>
                <p>Is it free? Can I keep Windows? Do I need drivers or antivirus? Quick answers.</p>
                <span class="link-arrow">Read the FAQ</span>
            </a>
        </div>

        @if ($community)
            <p class="center muted community-note">Spirit OS is free and open source. Ask questions, share your opinion, report problems or help build it:</p>
            <div class="pills">
                <a class="btn btn-primary" href="{{ route('forum') }}">Community forum</a>
                @foreach (['discord' => 'Discord', 'forum' => 'Forum', 'reddit' => 'Reddit', 'source' => 'Source code'] as $key => $label)
                    @isset($community[$key])
                        <a class="btn btn-ghost" href="{{ $community[$key] }}" rel="noopener">{{ $label }}</a>
                    @endisset
                @endforeach
            </div>
        @endif

        <div class="bazzite glass">
            <div>
                <h3>Built on Bazzite</h3>
                <p>
                    The kernel, the drivers, the gaming tweaks and the update system of Spirit OS come from
                    <a href="https://bazzite.gg" rel="noopener">Bazzite</a>, made by the
                    <a href="https://universal-blue.org" rel="noopener">Universal Blue</a> community.
                    Supporting them supports Spirit OS too.
                </p>
            </div>
            <div class="bazzite-links">
                <a class="btn btn-ghost" href="https://opencollective.com/bazzite-us" rel="noopener">Support Bazzite (USD)</a>
                <a class="btn btn-ghost" href="https://opencollective.com/bazzite-eu" rel="noopener">Support Bazzite (EUR)</a>
            </div>
        </div>
    </div>
</section>

{{-- Download --}}
<section class="band band-download" id="download" data-picker>
    <div class="wrap">
        <div class="center-head">
            <p class="kicker">Download</p>
            <h2>Get Spirit OS</h2>
            <p class="lead-sm">Free and open source. Version {{ config('spirit.version') }}, based on {{ config('spirit.base') }}.</p>
            @if ($downloads)
                <p class="downloads-count"><strong>{{ number_format($downloads) }}</strong> total downloads</p>
            @endif
        </div>

        <div class="picker glass">
            <h3><span class="step">1</span> What graphics does your computer have?</h3>
            <div class="choices" role="radiogroup" aria-label="Graphics">
                @foreach ($editions as $key => $edition)
                    <button type="button" class="choice" role="radio" aria-checked="false" data-choice="{{ $key }}">
                        <strong>{{ $edition['name'] }}</strong>
                        <span>{{ $edition['for'] }}</span>
                    </button>
                @endforeach
            </div>
            <p class="small muted">
                Not sure? On Windows: right-click Start &rarr; Device Manager &rarr; Display adapters.
                Laptops with both Intel/AMD and NVIDIA: choose NVIDIA. More in
                <a href="{{ route('docs', 'requirements') }}">System requirements</a>.
            </p>

            @foreach ($editions as $key => $edition)
                <div class="result" data-result="{{ $key }}" hidden>
                    <h3><span class="step">2</span> Download</h3>
                    <div class="file">
                        <div>
                            <strong>{{ $edition['file'] }}</strong>
                            <span class="muted">Spirit OS for {{ $edition['name'] }} &middot; {{ number_format($edition['size'] / 1024 ** 3, 1) }} GB</span>
                        </div>
                        @if (filled($edition['url']) || filled(config('spirit.download_disk')))
                            <a class="btn btn-primary btn-lg" href="{{ route('download', $key) }}">Download</a>
                        @else
                            <span class="btn btn-disabled btn-lg" aria-disabled="true">Coming soon</span>
                        @endif
                    </div>
                    <details class="checksum">
                        <summary>SHA-256 checksum</summary>
                        <code>{{ $edition['sha256'] }}</code>
                    </details>

                    <h3><span class="step">3</span> Install</h3>
                    <ol class="steps">
                        <li><a href="{{ route('docs', 'create-usb') }}">Write it to a USB stick</a> of 16 GB or more (Rufus: <em>DD Image mode</em>).</li>
                        <li><a href="{{ route('docs', 'try-live') }}">Start the computer from the stick</a> and try Spirit OS without installing.</li>
                        <li>Double-click <strong>Install Spirit OS</strong> and <a href="{{ route('docs', 'install') }}">follow Setup</a>. You can <a href="{{ route('docs', 'dual-boot') }}">keep Windows</a>.</li>
                    </ol>
                </div>
            @endforeach
        </div>

        @if (filled(config('spirit.coffee')))
            <div class="support glass">
                <div>
                    <h3>Enjoying Spirit OS?</h3>
                    <p class="muted">It is free and made in spare time. A coffee helps keep it going.</p>
                </div>
                @include('partials.coffee', ['size' => 'btn-lg'])
            </div>
        @endif

        <p class="small muted center">
            Already using Spirit OS? It updates itself. See <a href="{{ route('docs', 'updates') }}">Updates</a>.
            Needs a 64-bit computer with UEFI, 8 GB of memory and 64 GB of disk space.
        </p>
    </div>
</section>
@endsection
