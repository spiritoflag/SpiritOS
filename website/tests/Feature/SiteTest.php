<?php

namespace Tests\Feature;

use App\Support\Docs;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class SiteTest extends TestCase
{
    public function test_home_page_has_every_section_and_credits_bazzite(): void
    {
        $this->get('/')
            ->assertOk()
            ->assertSee('id="features"', false)
            ->assertSee('id="community"', false)
            ->assertSee('id="download"', false)
            ->assertSee('https://bazzite.gg', false)
            ->assertSee('https://opencollective.com/bazzite-us', false)
            ->assertSee('https://opencollective.com/bazzite-eu', false)
            ->assertSee('https://github.com/spiritoflag/SpiritOS', false)
            ->assertSee('Enjoying Spirit OS?')
            ->assertSee('https://buymeacoffee.com/spiritoflaf', false)
            ->assertDontSee('cdnjs.buymeacoffee.com', false)
            ->assertSee('Speaks your language')
            ->assertSee('Українська')
            ->assertDontSee('Our team')
            ->assertDontSee('Press &amp;', false)
            ->assertDontSee('Project News');
    }

    public function test_pages_and_downloads_can_be_cached_at_the_edge(): void
    {
        config(['spirit.editions.nvidia.url' => 'https://downloads.example.test/SpiritOS-nvidia.iso']);

        foreach (['/', '/docs/install', '/download/nvidia'] as $url) {
            $response = $this->get($url);
            $this->assertSame([], $response->headers->getCookies(), "$url sets a cookie");
            $this->assertStringContainsString('public', $response->headers->get('Cache-Control'), $url);
            $this->assertStringContainsString('s-maxage', $response->headers->get('Cache-Control'), $url);
        }
    }

    public function test_without_a_download_source_the_button_says_coming_soon(): void
    {
        config(['spirit.editions.amd.url' => null, 'spirit.download_disk' => null]);

        $this->get('/')->assertSee('Coming soon');
        $this->get('/download/amd')->assertNotFound();
    }

    public function test_download_redirects_to_the_configured_url(): void
    {
        config(['spirit.editions.nvidia.url' => 'https://downloads.example.test/SpiritOS-nvidia.iso']);

        $this->get('/download/nvidia')->assertRedirect('https://downloads.example.test/SpiritOS-nvidia.iso');
    }

    public function test_download_from_a_disk_uses_the_file_on_it(): void
    {
        Storage::fake('isos');
        Storage::disk('isos')->put('SpiritOS-amd.iso', 'x');
        config(['spirit.editions.amd.url' => null, 'spirit.download_disk' => 'isos']);

        $this->get('/download/amd')->assertRedirect();
        $this->get('/download/nvidia')->assertNotFound();
    }

    public function test_download_counter_shows_only_with_a_count(): void
    {
        $file = tempnam(sys_get_temp_dir(), 'stats');
        config(['spirit.stats_file' => $file]);

        file_put_contents($file, '{"downloads": 0}');
        $this->get('/')->assertOk()->assertDontSee('total downloads');

        file_put_contents($file, '{"downloads": 1234, "updated": "2026-11-30T22:00:00Z"}');
        $this->get('/')->assertOk()->assertSee('<strong>1,234</strong> total downloads', false);

        unlink($file);
        $this->get('/')->assertOk()->assertDontSee('total downloads');
    }

    public function test_unknown_edition_is_not_found(): void
    {
        $this->get('/download/windows')->assertNotFound();
    }

    public function test_docs_index_goes_to_the_first_page(): void
    {
        $this->get('/docs')->assertRedirect('/docs/introduction');
    }

    public function test_every_docs_page_renders_and_its_internal_links_exist(): void
    {
        $docs = app(Docs::class);
        $slugs = $docs->pages()->pluck('slug')->all();
        $this->assertGreaterThanOrEqual(15, count($slugs));

        foreach ($slugs as $slug) {
            $html = $this->get("/docs/$slug")->assertOk()->getContent();
            $page = $docs->find($slug);

            // Relative links ("install", "terminal-commands#winapp") point to real pages and anchors.
            preg_match_all('/href="([a-z0-9-]+)(?:#([a-z0-9-]+))?"/', $page['html'], $links, PREG_SET_ORDER);
            foreach ($links as $link) {
                $this->assertContains($link[1], $slugs, "$slug links to missing page {$link[1]}");
                if (isset($link[2])) {
                    $this->assertStringContainsString('id="'.$link[2].'"', $docs->find($link[1])['html'], "$slug links to missing anchor {$link[0]}");
                }
            }
            $this->assertStringContainsString('<h1', $html);
        }
    }

    public function test_terminal_commands_and_credits_cover_bazzite(): void
    {
        $this->get('/docs/terminal-commands')->assertOk()
            ->assertSee('ujust update')
            ->assertSee('spirit-update')
            ->assertSee('winapp tricks')
            ->assertSee('Do not use on Spirit OS');

        $this->get('/docs/credits')->assertOk()->assertSee('Spirit OS is based on');
    }

    public function test_unknown_docs_page_is_not_found(): void
    {
        $this->get('/docs/nope')->assertNotFound();
    }
}
