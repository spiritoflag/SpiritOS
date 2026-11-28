{{-- "Buy me a coffee!" as a plain link in Buy Me a Coffee's colours: no third-party script, nothing loaded from their servers. --}}
@if (filled(config('spirit.coffee')))
    <a class="btn btn-coffee {{ $size ?? '' }}" href="{{ config('spirit.coffee') }}" target="_blank" rel="noopener">
        <svg class="coffee-cup" viewBox="0 0 24 24" width="18" height="18" aria-hidden="true">
            <path fill="#FFDD00" stroke="#000" stroke-width="1.2" stroke-linejoin="round" d="M5 8h12l-1.3 11.2a2 2 0 0 1-2 1.8H8.3a2 2 0 0 1-2-1.8z"/>
            <path fill="none" stroke="#000" stroke-width="1.2" stroke-linecap="round" d="M17 10h1.2a2.3 2.3 0 0 1 0 4.6h-1.7M4 8h14M8 5.5c0-1 1-1 1-2M12 5.5c0-1 1-1 1-2"/>
        </svg>
        Buy me a coffee!
    </a>
@endif
