<?php

return [

    /*
    | The release shown on the site. Update these together with the ISOs:
    | size in bytes and SHA-256 from output/iso/*.sha256.
    */

    'version' => env('SPIRIT_VERSION', '45.20261125'),

    'base' => env('SPIRIT_BASE', 'Bazzite 45.20261125'),

    /*
    | Where the ISOs are downloaded from. Either a direct URL per edition, or a
    | filesystem disk (for example the Laravel Cloud bucket) holding the files
    | under their file name; then visitors get a link valid for some hours.
    */

    'download_disk' => env('SPIRIT_DOWNLOAD_DISK'),

    'download_link_hours' => (int) env('SPIRIT_DOWNLOAD_LINK_HOURS', 12),

    'editions' => [
        'amd' => [
            'name' => 'AMD / Intel',
            'for' => 'AMD Radeon, Intel and Intel Arc graphics, or no separate graphics card',
            'file' => env('SPIRIT_AMD_FILE', 'SpiritOS-amd.iso'),
            'url' => env('SPIRIT_AMD_URL'),
            'size' => (int) env('SPIRIT_AMD_SIZE', 7241633792),
            'sha256' => env('SPIRIT_AMD_SHA256', 'a743d4e5ba27ef3af61d597b8ba464782305b7bc931905eb4bffd7555fa46bc8'),
        ],
        'nvidia' => [
            'name' => 'NVIDIA',
            'for' => 'NVIDIA GeForce GTX 16 series, RTX 20 series and newer',
            'file' => env('SPIRIT_NVIDIA_FILE', 'SpiritOS-nvidia.iso'),
            'url' => env('SPIRIT_NVIDIA_URL'),
            'size' => (int) env('SPIRIT_NVIDIA_SIZE', 7662958592),
            'sha256' => env('SPIRIT_NVIDIA_SHA256', 'de0f536514e845baa5e36d7b0a2246cd2e4c8928a33b84a4b3b02ef93411049a'),
        ],
    ],

    /*
    | JSON file {"downloads": N} kept up to date on the server by ~/stats/collect.sh.
    | Empty or missing: no download counter on the site.
    */

    'stats_file' => env('SPIRIT_STATS_FILE'),

    /*
    | Community links. Empty ones are not shown.
    */

    'community' => [
        'discord' => env('SPIRIT_DISCORD_URL'),
        'forum' => env('SPIRIT_FORUM_URL'),
        'reddit' => env('SPIRIT_REDDIT_URL'),
        'source' => env('SPIRIT_SOURCE_URL', 'https://github.com/spiritoflag/SpiritOS'),
    ],

    /*
    | "Buy me a coffee" page for supporting Spirit OS. Empty hides the buttons.
    */

    'coffee' => env('SPIRIT_COFFEE_URL', 'https://buymeacoffee.com/spiritoflaf'),

];
