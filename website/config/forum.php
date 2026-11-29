<?php

return [

    /*
    | Forum categories: slug => name and a one-line description.
    | Threads keep their category slug, so rename names freely but keep the slugs.
    */

    'categories' => [
        'announcements' => [
            'name' => 'Announcements',
            'description' => 'News about Spirit OS releases and the project. Only moderators start threads here.',
            'staff_only' => true,
        ],
        'general' => [
            'name' => 'General discussion',
            'description' => 'Talk about Spirit OS, Linux gaming and anything around it.',
        ],
        'opinions' => [
            'name' => 'Opinions & reviews',
            'description' => 'Tried Spirit OS? Tell everyone what you liked and what you did not.',
        ],
        'help' => [
            'name' => 'Installation & help',
            'description' => 'Problems installing or using Spirit OS. Say which edition and what hardware you have.',
        ],
        'gaming' => [
            'name' => 'Gaming',
            'description' => 'Steam, launchers, game settings, performance and what runs well.',
        ],
        'hardware' => [
            'name' => 'Hardware',
            'description' => 'Graphics cards, laptops, controllers, Wi-Fi and other devices.',
        ],
        'ideas' => [
            'name' => 'Ideas & feedback',
            'description' => 'What should Spirit OS do next? Suggestions and feature requests.',
        ],
    ],

    'threads_per_page' => 25,
    'posts_per_page' => 20,

];
