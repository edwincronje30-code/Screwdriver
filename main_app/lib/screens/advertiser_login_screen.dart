import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/advertiser_auth_service.dart';
import '../widgets/forgot_password_dialog.dart';
import '../widgets/support_footer.dart';
import 'advertiser_dashboard_screen.dart';
import 'register_screen.dart';

/// Advertiser Portal login: Username + Password, Forgot Password link
/// (Requirement 6), Sign Up link (Requirement 5), and global footer.
class AdvertiserLoginScreen extends StatefulWidget {
  const AdvertiserLoginScreen({
    super.key,
    required this.firebaseReady,
    required this.catalog,
  });

  final bool firebaseReady;
  final SaLocationCatalog catalog;

  @override
  State<AdvertiserLoginScreen> createState() => _AdvertiserLoginScreenState();
}

class _AdvertiserLoginScreenState extends State<AdvertiserLoginScreen> {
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
      await service.signInWithUsername(
        username: _usernameController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AdvertiserDashboardScreen(catalog: widget.catalog),
        ),
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = switch (e.code) {
          'user-not-found' || 'wrong-password' || 'invalid-credential' =>
            'Incorrect username or password.',
          'invalid-email' => 'That username or email is not valid.',
          'user-disabled' => 'This account has been disabled. Contact the admin.',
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
      appBar: AppBar(title: const Text('Advertiser Login')),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.storefront_outlined, size: 56),
            const SizedBox(height: 12),
            Text(
              'Advertiser Portal',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (!widget.firebaseReady)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Firebase is not configured yet, so login is disabled.',
                  ),
                ),
              ),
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
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _login(),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
            // Requirement 6: Forgot Password link on Advertiser login page.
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
              const SizedBox(height: 8),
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
              label: const Text('Sign Up as an Advertiser'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RegisterScreen(
                    firebaseReady: widget.firebaseReady,
                    catalog: widget.catalog,
                    initialAccountType: 'advertiser',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
