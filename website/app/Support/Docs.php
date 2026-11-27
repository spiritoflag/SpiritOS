<?php

namespace App\Support;

use Illuminate\Support\Collection;
use Illuminate\Support\Str;
use League\CommonMark\Environment\Environment;
use League\CommonMark\Extension\Attributes\AttributesExtension;
use League\CommonMark\Extension\CommonMark\CommonMarkCoreExtension;
use League\CommonMark\Extension\GithubFlavoredMarkdownExtension;
use League\CommonMark\MarkdownConverter;

/**
 * The documentation: Markdown files in resources/docs named NN-slug.md, each
 * starting with a front matter block holding "title" and "section".
 */
class Docs
{
    private ?Collection $pages = null;

    public function __construct(private readonly string $path) {}

    /** Every page in order: slug, title, section, file. */
    public function pages(): Collection
    {
        return $this->pages ??= collect(glob($this->path.'/*.md') ?: [])
            ->sort()
            ->map(function (string $file) {
                [$meta] = $this->split((string) file_get_contents($file));

                return [
                    'slug' => preg_replace('/^\d+-/', '', basename($file, '.md')),
                    'title' => $meta['title'] ?? Str::headline(basename($file, '.md')),
                    'section' => $meta['section'] ?? 'Documentation',
                    'file' => $file,
                ];
            })
            ->values();
    }

    /** Pages grouped by section, in order. */
    public function sections(): Collection
    {
        return $this->pages()->groupBy('section');
    }

    /** One page with its HTML, its table of contents and its neighbours. */
    public function find(string $slug): ?array
    {
        $index = $this->pages()->search(fn (array $page) => $page['slug'] === $slug);

        if ($index === false) {
            return null;
        }

        $page = $this->pages()[$index];
        [, $body] = $this->split((string) file_get_contents($page['file']));
        [$html, $toc] = $this->headings($this->converter()->convert($body)->getContent());

        return $page + [
            'html' => $html,
            'toc' => $toc,
            'previous' => $this->pages()[$index - 1] ?? null,
            'next' => $this->pages()[$index + 1] ?? null,
        ];
    }

    /** @return array{0: array<string, string>, 1: string} */
    private function split(string $source): array
    {
        if (! preg_match('/\A---\R(.*?)\R---\R(.*)\z/s', $source, $m)) {
            return [[], $source];
        }

        $meta = [];
        foreach (preg_split('/\R/', $m[1]) as $line) {
            if (preg_match('/^(\w+):\s*(.*)$/', $line, $kv)) {
                $meta[$kv[1]] = trim($kv[2], " \"'");
            }
        }

        return [$meta, $m[2]];
    }

    /**
     * Gives every h2 and h3 an id (unless it has one) and lists the h2s.
     *
     * @return array{0: string, 1: array<int, array{id: string, title: string}>}
     */
    private function headings(string $html): array
    {
        $toc = [];
        $used = [];

        $html = preg_replace_callback('/<h([23])([^>]*)>(.*?)<\/h\1>/s', function (array $m) use (&$toc, &$used) {
            $attributes = $m[2];
            $text = trim(html_entity_decode(strip_tags($m[3]), ENT_QUOTES | ENT_HTML5));

            if (preg_match('/\sid="([^"]+)"/', $attributes, $id)) {
                $id = $id[1];
            } else {
                $id = Str::slug($text) ?: 'section';
                $base = $id;
                for ($n = 2; isset($used[$id]); $n++) {
                    $id = $base.'-'.$n;
                }
                $attributes .= ' id="'.$id.'"';
            }
            $used[$id] = true;

            if ($m[1] === '2') {
                $toc[] = ['id' => $id, 'title' => $text];
            }

            return '<h'.$m[1].$attributes.'><a class="anchor" href="#'.$id.'" aria-hidden="true">#</a>'.$m[3].'</h'.$m[1].'>';
        }, $html);

        return [$html, $toc];
    }

    private function converter(): MarkdownConverter
    {
        // The pages are part of this repository, so their HTML (<kbd>) is kept.
        $environment = new Environment([
            'html_input' => 'allow',
            'allow_unsafe_links' => false,
        ]);
        $environment->addExtension(new CommonMarkCoreExtension);
        $environment->addExtension(new GithubFlavoredMarkdownExtension);
        $environment->addExtension(new AttributesExtension);

        return new MarkdownConverter($environment);
    }
}
