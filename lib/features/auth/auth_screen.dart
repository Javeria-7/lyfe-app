import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';

/// Screen 2 · Sign up (and Log in, same screen with a switch).
/// After a successful login the router moves on automatically.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.startInLogin = false});

  final bool startInLogin;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  late bool _isLogin = widget.startInLogin;
  bool _loading = false;
  bool _hidePassword = true;
  String? _error; // shown in peach under the form
  String? _info; // e.g. "check your email"

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    final auth = Supabase.instance.client.auth;
    final email = _email.text.trim();
    final password = _password.text;

    try {
      if (_isLogin) {
        await auth.signInWithPassword(email: email, password: password);
      } else {
        final res = await auth.signUp(email: email, password: password);
        if (res.session == null) {
          // Email confirmation is on in Supabase: user must click the link first.
          setState(() {
            _info = 'Almost there! Check $email for a confirmation link, then log in.';
            _isLogin = true;
          });
        }
      }
      // If a session now exists, the router redirect takes over.
    } on AuthException catch (e) {
      setState(() => _error = _friendly(e.message));
    } catch (_) {
      setState(() => _error = 'Something went wrong. Check your internet and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Turns Supabase's technical messages into human ones.
  String _friendly(String message) {
    final m = message.toLowerCase();
    if (m.contains('invalid login')) return 'Email or password is wrong. Try again?';
    if (m.contains('already registered')) return 'This email already has an account. Log in instead.';
    if (m.contains('email not confirmed')) return 'Please confirm your email first (check spam too).';
    return message;
  }

  bool _googleBusy = false;

  /// Sends the user to Google, then back to Lyfe already logged in.
  /// The router notices the new session and opens the app by itself.
  Future<void> _google() async {
    setState(() => _googleBusy = true);
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        // come back to the same site we're on (localhost while testing, Netlify when live)
        redirectTo: kIsWeb ? Uri.base.origin : null,
      );
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase().contains('not enabled')
          ? "Google sign-in isn't switched on yet. Use email for now."
          : "Couldn't open Google. Try again or use email.";
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't open Google. Check your internet.")));
      }
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            children: [
              Row(
                children: [
                  LyfeBackButton(onPressed: () => context.go('/welcome')),
                  const SizedBox(width: 12),
                  if (!_isLogin) const Expanded(child: StepProgress(step: 1)),
                ],
              ),
              const SizedBox(height: 30),
              Text(_isLogin ? 'welcome back' : 'create your account', style: lyfeDisplay(30)),
              const SizedBox(height: 8),
              Text(
                _isLogin
                    ? 'Log in to pick up where you left off.'
                    : 'Takes under a minute. Your logs sync safely across devices.',
                style: const TextStyle(fontSize: 15, height: 1.5, color: LyfeColors.soft),
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: _googleBusy ? null : _google,
                icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                label: Text(_googleBusy ? 'Opening Google…' : 'Continue with Google'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  foregroundColor: LyfeColors.text,
                  backgroundColor: LyfeColors.field,
                  side: const BorderSide(color: LyfeColors.border, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 22),
              const Row(
                children: [
                  Expanded(child: Divider(color: LyfeColors.surfaceHigh)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or with email', style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  ),
                  Expanded(child: Divider(color: LyfeColors.surfaceHigh)),
                ],
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email', hintText: 'you@example.com'),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'Enter your email';
                  if (!value.contains('@') || !value.contains('.')) return 'That email looks incomplete';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _hidePassword,
                autofillHints: [_isLogin ? AutofillHints.password : AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'at least 8 characters',
                  suffixIcon: IconButton(
                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                    icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        color: LyfeColors.muted),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!, style: const TextStyle(color: LyfeColors.peach, fontSize: 13)),
              ],
              if (_info != null) ...[
                const SizedBox(height: 14),
                Text(_info!, style: const TextStyle(color: LyfeColors.mint, fontSize: 13, height: 1.45)),
              ],
              const SizedBox(height: 32),
              GradientButton(
                label: _isLogin ? 'Log in' : 'Create account',
                loading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => setState(() {
                  _isLogin = !_isLogin;
                  _error = null;
                }),
                child: Text(
                  _isLogin ? 'New here? Create an account' : 'Already have an account? Log in',
                  style: const TextStyle(color: LyfeColors.lavender, fontWeight: FontWeight.w600),
                ),
              ),
              if (!_isLogin)
                const Text(
                  'By continuing you agree to our Terms and Privacy Policy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, height: 1.5, color: LyfeColors.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
