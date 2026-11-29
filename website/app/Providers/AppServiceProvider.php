<?php

namespace App\Providers;

use App\Support\Docs;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Pagination\Paginator;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->singleton(Docs::class, fn () => new Docs(resource_path('docs')));
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // New threads and replies: enough for a real conversation, too few for a spammer.
        RateLimiter::for('forum-posts', fn (Request $request) => [
            Limit::perMinute(5)->by('m'.$request->user()?->id),
            Limit::perHour(40)->by('h'.$request->user()?->id),
        ]);

        Paginator::defaultView('forum.pagination');
    }
}
