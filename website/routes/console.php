<?php

use App\Models\User;
use Illuminate\Support\Facades\Artisan;

Artisan::command('forum:admin {email} {--remove}', function (string $email) {
    $user = User::where('email', $email)->first();
    if ($user === null) {
        $this->error("No account with the email $email. Register on the site first.");

        return 1;
    }

    $user->forceFill(['is_admin' => ! $this->option('remove'), 'banned_at' => null])->save();
    $this->info($user->is_admin ? "{$user->name} is now a forum moderator." : "{$user->name} is no longer a moderator.");
})->purpose('Make a forum account a moderator (or take it back with --remove)');
