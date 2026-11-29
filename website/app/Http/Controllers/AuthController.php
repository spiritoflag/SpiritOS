<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class AuthController extends Controller
{
    public function showLogin(): View
    {
        return view('auth.login');
    }

    public function login(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
        ]);

        if (! Auth::attempt($data, $request->boolean('remember'))) {
            throw ValidationException::withMessages(['email' => 'That email and password do not match an account.']);
        }

        $request->session()->regenerate();

        return redirect()->intended(route('forum'));
    }

    public function showRegister(): View
    {
        // When the form was shown, so bots that post instantly are turned away.
        return view('auth.register', ['started' => Crypt::encryptString((string) now()->timestamp)]);
    }

    public function register(Request $request): RedirectResponse
    {
        $this->rejectBots($request);

        $data = $request->validate([
            'name' => ['required', 'string', 'min:3', 'max:30', 'regex:/^[\pL\pN][\pL\pN _.-]*$/u', Rule::unique('users', 'name')],
            'email' => ['required', 'string', 'email', 'max:190', Rule::unique('users', 'email')],
            'password' => ['required', 'confirmed', Password::min(8)],
        ], [
            'name.regex' => 'Use letters, numbers, spaces, dots, dashes or underscores.',
            'name.unique' => 'Someone already uses this name.',
            'email.unique' => 'There is already an account with this email. Log in instead.',
        ]);

        $user = User::create($data);
        Auth::login($user, true);
        $request->session()->regenerate();

        return redirect()->intended(route('forum'))->with('status', "Welcome, {$user->name}! You can now start threads and reply.");
    }

    public function logout(Request $request): RedirectResponse
    {
        Auth::logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('forum');
    }

    private function rejectBots(Request $request): void
    {
        $fail = fn () => throw ValidationException::withMessages(['name' => 'Please wait a few seconds and send the form again.']);

        if (filled($request->input('website'))) {
            $fail();
        }

        try {
            $started = (int) Crypt::decryptString((string) $request->input('started'));
        } catch (DecryptException) {
            $fail();
        }

        if (now()->timestamp - $started < 3) {
            $fail();
        }
    }
}
