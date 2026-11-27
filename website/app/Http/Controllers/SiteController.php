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
        ]);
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
            return redirect()->away($info['url']);
        }

        $disk = config('spirit.download_disk');
        abort_if(blank($disk), 404);

        $storage = Storage::disk($disk);
        abort_unless($storage->exists($info['file']), 404);

        $url = $storage->providesTemporaryUrls()
            ? $storage->temporaryUrl($info['file'], now()->addHours(config('spirit.download_link_hours')))
            : $storage->url($info['file']);

        return redirect()->away($url);
    }
}
