<?php

use App\Http\Controllers\SiteController;
use Illuminate\Support\Facades\Route;

Route::get('/', [SiteController::class, 'home'])->name('home');

Route::get('/docs/{slug?}', [SiteController::class, 'docs'])
    ->where('slug', '[a-z0-9-]+')
    ->name('docs');

Route::get('/download/{edition}', [SiteController::class, 'download'])
    ->whereIn('edition', array_keys(config('spirit.editions')))
    ->middleware('throttle:30,1')
    ->name('download');
