<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\ForumController;
use App\Http\Controllers\SiteController;
use Illuminate\Support\Facades\Route;

// Pages: browsers keep them 5 minutes, the edge a day (it is purged on every deploy).
Route::middleware('cache.headers:public;max_age=300;s_maxage=86400;etag')->group(function () {
    Route::get('/', [SiteController::class, 'home'])->name('home');

    Route::get('/docs/{slug?}', [SiteController::class, 'docs'])
        ->where('slug', '[a-z0-9-]+')
        ->name('docs');
});

// Forum and accounts: the only pages with sessions and cookies (see bootstrap/app.php).
Route::middleware('forum')->group(function () {
    Route::get('/forum', [ForumController::class, 'index'])->name('forum');
    Route::get('/forum/c/{category}', [ForumController::class, 'category'])->where('category', '[a-z0-9-]+')->name('forum.category');
    Route::get('/forum/t/{thread}/{slug?}', [ForumController::class, 'thread'])->whereNumber('thread')->name('forum.thread');

    Route::middleware('guest')->group(function () {
        Route::get('/login', [AuthController::class, 'showLogin'])->name('login');
        Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:10,1');
        Route::get('/register', [AuthController::class, 'showRegister'])->name('register');
        Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:5,60');
        Route::get('/forgot-password', [AuthController::class, 'showForgot'])->name('password.request');
        Route::post('/forgot-password', [AuthController::class, 'sendReset'])->middleware('throttle:5,10')->name('password.email');
        Route::get('/reset-password/{token}', [AuthController::class, 'showReset'])->name('password.reset');
        Route::post('/reset-password', [AuthController::class, 'reset'])->middleware('throttle:10,10')->name('password.update');
    });

    Route::middleware('auth')->group(function () {
        Route::post('/logout', [AuthController::class, 'logout'])->name('logout');

        Route::get('/email/verify', [AuthController::class, 'verifyNotice'])->name('verification.notice');
        Route::get('/email/verify/{id}/{hash}', [AuthController::class, 'verify'])->middleware(['signed', 'throttle:10,1'])->name('verification.verify');
        Route::post('/email/verify', [AuthController::class, 'resendVerification'])->middleware('throttle:3,10')->name('verification.send');

        // Starting threads and replying needs a confirmed email.
        Route::middleware('verified')->group(function () {
            Route::get('/forum/new', [ForumController::class, 'create'])->name('forum.create');
            Route::middleware('throttle:forum-posts')->group(function () {
                Route::post('/forum', [ForumController::class, 'store'])->name('forum.store');
                Route::post('/forum/t/{thread}/reply', [ForumController::class, 'reply'])->name('forum.reply');
            });
        });
        Route::get('/forum/p/{post}/edit', [ForumController::class, 'edit'])->name('forum.post.edit');
        Route::put('/forum/p/{post}', [ForumController::class, 'update'])->name('forum.post.update');
        Route::delete('/forum/p/{post}', [ForumController::class, 'destroyPost'])->name('forum.post.destroy');
        Route::delete('/forum/t/{thread}', [ForumController::class, 'destroyThread'])->name('forum.thread.destroy');
        Route::post('/forum/t/{thread}/{flag}', [ForumController::class, 'toggle'])->whereIn('flag', ['pinned', 'locked'])->name('forum.thread.toggle');
        Route::post('/forum/u/{user}/ban', [ForumController::class, 'ban'])->name('forum.user.ban');
    });
});

// Downloads: the controller marks the redirect cacheable at the edge.
Route::get('/download/{edition}', [SiteController::class, 'download'])
    ->whereIn('edition', array_keys(config('spirit.editions')))
    ->middleware('throttle:30,1')
    ->name('download');
