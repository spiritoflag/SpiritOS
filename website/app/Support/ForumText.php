<?php

namespace App\Support;

use Illuminate\Support\Str;

/**
 * Turns what people type in the forum into safe HTML: Markdown with any HTML
 * shown as text, no javascript: links, images shown as links (no tracking
 * pixels or huge pictures), and links marked as user content for search engines.
 */
class ForumText
{
    public static function render(string $body): string
    {
        $html = Str::markdown($body, [
            'html_input' => 'escape',
            'allow_unsafe_links' => false,
            'max_nesting_level' => 10,
            'renderer' => ['soft_break' => "<br>\n"],
        ]);

        $html = preg_replace_callback(
            '/<img src="([^"]*)" alt="([^"]*)"[^>]*>/',
            fn ($m) => '<a href="'.$m[1].'">'.($m[2] !== '' ? $m[2] : $m[1]).'</a>',
            $html,
        );

        return preg_replace('/<a href="/', '<a rel="nofollow ugc noopener" target="_blank" href="', $html);
    }
}
