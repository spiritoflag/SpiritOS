<?php

namespace App\Http\Controllers;

use App\Support\Docs;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Facades\Storage;
use Illuminate\View\View;

class SiteController extends Controller
{
    public function home(): View
    {
        return view('home', [
            'editions' => config('spirit.editions'),
            'community' => array_filter(config('spirit.community')),
            'downloads' => $this->downloads(),
        ]);
    }

    /** Total finished downloads, or null when there is no count yet (nothing is shown then). */
    private function downloads(): ?int
    {
        $file = config('spirit.stats_file');
        if (blank($file) || ! is_readable($file)) {
            return null;
        }

        $count = json_decode((string) file_get_contents($file), true)['downloads'] ?? null;

        return is_int($count) && $count > 0 ? $count : null;
    }

    public function docs(Docs $docs, ?string $slug = null): View|RedirectResponse
    {
        if ($slug === null) {
            return redirect()->route('docs', $docs->pages()->first()['slug']);
        }

        $page = $docs->find($slug);
        abort_if($page === null, 404);

        return view('docs', ['page' => $page, 'sections' => $docs->sections()]);
    }

    public function download(string $edition): RedirectResponse
    {
        $info = config("spirit.editions.$edition");
        abort_if($info === null, 404);

        if (filled($info['url'])) {
            return $this->edgeCached(redirect()->away($info['url']));
        }

        $disk = config('spirit.download_disk');
        abort_if(blank($disk), 404);

        $storage = Storage::disk($disk);
        abort_unless($storage->exists($info['file']), 404);

        $url = $storage->providesTemporaryUrls()
            ? $storage->temporaryUrl($info['file'], now()->addHours(config('spirit.download_link_hours')))
            : $storage->url($info['file']);

        return $this->edgeCached(redirect()->away($url));
    }

    /**
     * Lets the edge hand out the same redirect for an hour (the signed link lives
     * for hours), so a rush of downloads does not wake the app for each one.
     * Browsers always ask again.
     */
    private function edgeCached(RedirectResponse $response): RedirectResponse
    {
        $response->setPublic();
        $response->setMaxAge(0);
        $response->setSharedMaxAge(min(3600, max(0, config('spirit.download_link_hours') - 1) * 3600));

        return $response;
    }
}
