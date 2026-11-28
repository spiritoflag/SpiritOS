<?php

use App\Http\Controllers\SiteController;
use Illuminate\Support\Facades\Route;

// Pages: browsers keep them 5 minutes, the edge a day (it is purged on every deploy).
Route::middleware('cache.headers:public;max_age=300;s_maxage=86400;etag')->group(function () {
    Route::get('/', [SiteController::class, 'home'])->name('home');

    Route::get('/docs/{slug?}', [SiteController::class, 'docs'])
        ->where('slug', '[a-z0-9-]+')
        ->name('docs');
});

// Downloads: the controller marks the redirect cacheable at the edge.
Route::get('/download/{edition}', [SiteController::class, 'download'])
    ->whereIn('edition', array_keys(config('spirit.editions')))
    ->middleware('throttle:30,1')
    ->name('download');
