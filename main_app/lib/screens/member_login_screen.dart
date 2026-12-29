import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/advertiser_auth_service.dart';
import '../widgets/forgot_password_dialog.dart';
import '../widgets/support_footer.dart';
import 'advertiser_dashboard_screen.dart';
import 'advertiser_login_screen.dart';
import 'members_screen.dart';
import 'register_screen.dart';

/// Dedicated Member Login page opened from the "Member Login" button in the
/// top navigation bar (Requirements 3, 5, 6).
class MemberLoginScreen extends StatefulWidget {
  const MemberLoginScreen({
    super.key,
    required this.firebaseReady,
    required this.catalog,
  });

  final bool firebaseReady;
  final SaLocationCatalog catalog;

  @override
  State<MemberLoginScreen> createState() => _MemberLoginScreenState();
}

class _MemberLoginScreenState extends State<MemberLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = AdvertiserAuthService();
      final cred = await service.signInWithUsername(
        username: _usernameController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;

      // If this user is actually an advertiser, route to Advertiser Dashboard;
      // otherwise open Members page.
      final adv = await service.fetchAdvertiser(cred.user!.uid);
      if (!mounted) return;
      if (adv != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => AdvertiserDashboardScreen(catalog: widget.catalog),
          ),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => MembersScreen(
              firebaseReady: widget.firebaseReady,
              catalog: widget.catalog,
            ),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = switch (e.code) {
          'user-not-found' || 'wrong-password' || 'invalid-credential' =>
            'Incorrect username or password.',
          'invalid-email' => 'That username or email is not valid.',
          'user-disabled' => 'This account has been disabled. Contact support.',
          'too-many-requests' =>
            'Too many failed attempts. Wait a few minutes and try again.',
          _ => 'Login failed (${e.code}).',
        };
      });
    } catch (e) {
      setState(() => _error = 'Login failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Member Login')),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.person_pin_outlined, size: 58),
            const SizedBox(height: 10),
            Text(
              'Member Login',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username or Email',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter your username' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _login(),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.firebaseReady
                    ? () => showForgotPasswordDialog(context)
                    : null,
                child: const Text('Forgot Password?'),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || !widget.firebaseReady ? null : _login,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Login'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Sign Up / Create Account'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RegisterScreen(
                    firebaseReady: widget.firebaseReady,
                    catalog: widget.catalog,
                    initialAccountType: 'member',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => AdvertiserLoginScreen(
                    firebaseReady: widget.firebaseReady,
                    catalog: widget.catalog,
                  ),
                ),
              ),
              child: const Text('Are you an Advertiser? Go to Advertiser Login'),
            ),
          ],
        ),
      ),
    );
  }
}
