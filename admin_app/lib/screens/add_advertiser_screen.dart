import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/admin_advertiser_service.dart';
import '../firebase_options.dart';

/// Add New Advertiser: username, password, email, business name and an
/// initial paid period — created directly from the admin app
/// (see AdminAdvertiserService.createAdvertiser for how the Auth user
/// is created without signing the admin out).
class AddAdvertiserScreen extends StatefulWidget {
  const AddAdvertiserScreen({super.key});

  @override
  State<AddAdvertiserScreen> createState() => _AddAdvertiserScreenState();
}

class _AddAdvertiserScreenState extends State<AddAdvertiserScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _businessController = TextEditingController();
  final _amountController = TextEditingController();
  final _customDaysController = TextEditingController(text: '30');

  bool _obscure = true;
  bool _busy = false;
  String? _error;
  int _presetDays = 30; // -1 means "custom" (use _customDaysController)

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _businessController.dispose();
    _amountController.dispose();
    _customDaysController.dispose();
    super.dispose();
  }

  String get _syntheticEmail =>
      '${_usernameController.text.trim().toLowerCase()}@yourapp.local';

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    final days = _presetDays == -1
        ? int.tryParse(_customDaysController.text.trim()) ?? 0
        : _presetDays;
    final amountText = _amountController.text.trim();
    final amount =
        amountText.isEmpty ? null : double.tryParse(amountText.replaceAll(',', '.'));

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = AdminAdvertiserService();
      await service.createAdvertiser(
        username: _usernameController.text,
        email: _emailController.text.trim().isEmpty
            ? _syntheticEmail
            : _emailController.text.trim(),
        password: _passwordController.text,
        businessName: _businessController.text,
        initialPaidDays: days,
        amount: amount,
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Advertiser account created.')),
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _error = switch (e.code) {
          'email-already-in-use' =>
            'An account with that email already exists.',
          'weak-password' => 'Password is too weak (minimum 6 characters).',
          'invalid-email' => 'That email is not valid.',
          'operation-not-allowed' =>
            'Email/password sign-in is not enabled for this Firebase project.',
          _ => 'Could not create account (${e.code}).',
        };
      });
    } on StateError catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Add New Advertiser')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _businessController,
              decoration: const InputDecoration(
                labelText: 'Business Name',
                prefixIcon: Icon(Icons.storefront_outlined),
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter the business name' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Username (for advertiser login)',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
                helperText: 'Letters, numbers, dots, underscores. Must be unique.',
              ),
              onChanged: (_) => setState(() {}),
              validator: (v) {
                final text = v?.trim().toLowerCase() ?? '';
                if (text.length < 3) return 'Username must be at least 3 characters';
                if (!RegExp(r'^[a-z0-9._-]+$').hasMatch(text)) {
                  return 'Only a-z, 0-9, dot, underscore or hyphen';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailController,
              decoration: InputDecoration(
                labelText: 'Email (optional)',
                prefixIcon: const Icon(Icons.email_outlined),
                border: const OutlineInputBorder(),
                helperText: 'Leave blank to use $_syntheticEmail',
              ),
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty) return null;
                return text.contains('@') ? null : 'Enter a valid email';
              },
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
              validator: (v) => (v == null || v.length < 6)
                  ? 'Minimum 6 characters'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmController,
              decoration: const InputDecoration(
                labelText: 'Confirm Password',
                prefixIcon: Icon(Icons.lock_outline),
                border: OutlineInputBorder(),
              ),
              obscureText: _obscure,
              validator: (v) => v != _passwordController.text
                  ? 'Passwords do not match'
                  : null,
            ),
            const SizedBox(height: 20),
            Text('Initial Paid Period', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final option in [
                  (label: 'None (expired)', days: 0),
                  (label: '7 days', days: 7),
                  (label: '30 days', days: 30),
                  (label: '90 days', days: 90),
                  (label: '365 days', days: 365),
                  (label: 'Custom…', days: -1),
                ])
                  ChoiceChip(
                    label: Text(option.label),
                    selected: _presetDays == option.days,
                    onSelected: (_) =>
                        setState(() => _presetDays = option.days),
                  ),
              ],
            ),
            if (_presetDays == -1) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _customDaysController,
                decoration: const InputDecoration(
                  labelText: 'Custom days',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final days = int.tryParse(v?.trim() ?? '');
                  return (days == null || days < 0 || days > 3650)
                      ? 'Enter days between 0 and 3650'
                      : null;
                },
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Amount received now (R, optional)',
                prefixText: 'R ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final text = v?.trim() ?? '';
                if (text.isEmpty) return null;
                return double.tryParse(text.replaceAll(',', '.')) == null
                    ? 'Enter a valid amount'
                    : null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _create,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create Advertiser Account'),
            ),
            const SizedBox(height: 12),
            const Text(
              'The customer logs in to the main app’s Advertiser Portal with this username and password.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
