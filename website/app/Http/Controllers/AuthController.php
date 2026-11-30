<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Foundation\Auth\EmailVerificationRequest;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Rules\Password as PasswordRule;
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
            'password' => ['required', 'confirmed', PasswordRule::min(8)],
        ], [
            'name.regex' => 'Use letters, numbers, spaces, dots, dashes or underscores.',
            'name.unique' => 'Someone already uses this name.',
            'email.unique' => 'There is already an account with this email. Log in instead.',
        ]);

        $user = User::create($data);
        Auth::login($user, true);
        $request->session()->regenerate();
        $this->sendVerification($user);

        return redirect()->route('verification.notice');
    }

    public function verifyNotice(Request $request): View|RedirectResponse
    {
        return $request->user()->hasVerifiedEmail()
            ? redirect()->route('forum')
            : view('auth.verify');
    }

    public function verify(EmailVerificationRequest $request): RedirectResponse
    {
        $request->fulfill();

        return redirect()->intended(route('forum'))->with('status', 'Thanks, your email is confirmed. You can now start threads and reply.');
    }

    public function resendVerification(Request $request): RedirectResponse
    {
        if ($request->user()->hasVerifiedEmail()) {
            return redirect()->route('forum');
        }

        $sent = $this->sendVerification($request->user());

        return back()->with('status', $sent ? 'We sent you a new link. Check your inbox (and the spam folder).' : 'We could not send the email right now. Try again in a few minutes.');
    }

    public function showForgot(): View
    {
        return view('auth.forgot');
    }

    public function sendReset(Request $request): RedirectResponse
    {
        $request->validate(['email' => ['required', 'string', 'email']]);

        try {
            Password::sendResetLink($request->only('email'));
        } catch (\Throwable $e) {
            report($e);

            return back()->withInput()->withErrors(['email' => 'We could not send the email right now. Try again in a few minutes.']);
        }

        // Same answer whether or not the account exists, so nobody can probe for emails.
        return back()->with('status', 'If there is an account with that email, a link to choose a new password is on its way. Check your inbox (and the spam folder).');
    }

    public function showReset(Request $request, string $token): View
    {
        return view('auth.reset', ['token' => $token, 'email' => (string) $request->query('email')]);
    }

    public function reset(Request $request): RedirectResponse
    {
        $request->validate([
            'token' => ['required'],
            'email' => ['required', 'email'],
            'password' => ['required', 'confirmed', PasswordRule::min(8)],
        ]);

        $status = Password::reset(
            $request->only('email', 'password', 'password_confirmation', 'token'),
            function (User $user, string $password) {
                $user->forceFill(['password' => $password, 'remember_token' => Str::random(60)])->save();
                // Getting the link proves the address works.
                if (! $user->hasVerifiedEmail()) {
                    $user->markEmailAsVerified();
                }
            },
        );

        if ($status !== Password::PASSWORD_RESET) {
            return back()->withInput($request->only('email'))
                ->withErrors(['email' => 'This link is no longer valid. Ask for a new one.']);
        }

        return redirect()->route('login')->with('status', 'Your password is changed. You can log in now.');
    }

    /** Sends the confirmation link; a mail problem must not break signing up. */
    private function sendVerification(User $user): bool
    {
        try {
            $user->sendEmailVerificationNotification();

            return true;
        } catch (\Throwable $e) {
            report($e);

            return false;
        }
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
