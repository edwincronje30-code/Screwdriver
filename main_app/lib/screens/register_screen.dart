import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/advertiser_auth_service.dart';
import '../widgets/support_footer.dart';
import 'advertiser_dashboard_screen.dart';
import 'legal_screen.dart';
import 'members_screen.dart';

/// Unified Sign-Up / Registration page supporting BOTH Members and Advertisers
/// (Requirements 4 & 5 + Legal v3 registration checkbox).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.firebaseReady,
    required this.catalog,
    this.initialAccountType = 'member',
  });

  final bool firebaseReady;
  final SaLocationCatalog catalog;
  final String initialAccountType; // 'member' or 'advertiser'

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _businessController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late String _accountType;
  bool _obscure = true;
  bool _termsAccepted = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountType = widget.initialAccountType;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _businessController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_termsAccepted) {
      setState(() => _error =
          'Please accept the Terms & Conditions and Privacy Policy to continue.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await AdvertiserAuthService().registerAccount(
        accountType: _accountType,
        username: _usernameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        businessName: _businessController.text,
        termsAccepted: _termsAccepted,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created! Terms agreement recorded.'),
        ),
      );
      if (_accountType == 'advertiser') {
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
          'email-already-in-use' =>
            'An account with this email address already exists.',
          'weak-password' => 'Password is too weak (minimum 6 characters).',
          'invalid-email' => 'Please enter a valid email address.',
          _ => 'Registration failed (${e.code}).',
        };
      });
    } on StateError catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Registration failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Join SA Listings',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'member',
                  label: Text('Member'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: 'advertiser',
                  label: Text('Advertiser'),
                  icon: Icon(Icons.storefront_outlined),
                ),
              ],
              selected: {_accountType},
              onSelectionChanged: (s) =>
                  setState(() => _accountType = s.first),
            ),
            const SizedBox(height: 18),
            if (_accountType == 'advertiser') ...[
              TextFormField(
                controller: _businessController,
                decoration: const InputDecoration(
                  labelText: 'Business / Display Name',
                  prefixIcon: Icon(Icons.storefront_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _accountType == 'advertiser' &&
                        (v == null || v.trim().isEmpty)
                    ? 'Enter your business or display name'
                    : null,
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.alternate_email),
                border: OutlineInputBorder(),
                helperText: 'Min 3 characters (letters, numbers, . _ -)',
              ),
              validator: (v) {
                final text = normalizeUsername(v ?? '');
                if (text.length < 3) return 'Minimum 3 characters';
                if (!RegExp(r'^[a-z0-9._-]+$').hasMatch(text)) {
                  return 'Only a-z, 0-9, dot, underscore or hyphen';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Address (verified recovery email)',
                prefixIcon: Icon(Icons.email_outlined),
                border: OutlineInputBorder(),
                helperText: 'Used for password resets and support replies.',
              ),
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return 'Email address is required';
                if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                  return 'Enter a valid email address';
                }
                return null;
              },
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
              validator: (v) =>
                  (v == null || v.length < 6) ? 'Minimum 6 characters' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmController,
              obscureText: _obscure,
              decoration: const InputDecoration(
                labelText: 'Confirm Password',
                prefixIcon: Icon(Icons.lock_outline),
                border: OutlineInputBorder(),
              ),
              validator: (v) => v != _passwordController.text
                  ? 'Passwords do not match'
                  : null,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      value: _termsAccepted,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        LegalContent.registrationCheckboxText,
                        style: TextStyle(fontSize: 13),
                      ),
                      onChanged: (v) =>
                          setState(() => _termsAccepted = v ?? false),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const Text('Read Terms, Conditions & Privacy Policy'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const LegalScreen()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy || !widget.firebaseReady ? null : _register,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _accountType == 'advertiser'
                          ? 'Register Advertiser Account'
                          : 'Register Free Member Account',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
