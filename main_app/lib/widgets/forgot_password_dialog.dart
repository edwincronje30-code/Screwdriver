import 'package:flutter/material.dart';

import '../data/advertiser_auth_service.dart';
import '../data/mailer_service.dart';

/// Shared "Forgot Password" dialog used by BOTH Member Login and
/// Advertiser Login pages (Requirement 6).
///
/// Verifies that the entered email matches the recovery email saved at
/// sign-up. If it matches, triggers the Gmail SMTP mailer; otherwise shows
/// a clear error message.
Future<void> showForgotPasswordDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ForgotPasswordDialog(),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog();

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _emailController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _error = 'Please enter the email address you registered with.';
        _success = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });

    try {
      final authService = AdvertiserAuthService();
      final account = await authService.lookupByEmail(email);

      if (account == null) {
        setState(() {
          _error =
              'That email address does not match the email saved at sign-up for any registered account.';
          _success = null;
        });
        return;
      }

      await MailerService().sendPasswordReset(
        email: account.email,
        username: account.username,
        uid: account.uid,
        accountType: account.accountType,
      );

      setState(() {
        _success =
            'Email verified! Password reset instructions have been sent to ${account.email}.';
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Could not process password reset: $e';
        _success = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.lock_reset),
          SizedBox(width: 8),
          Text('Forgot Password'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter the email address you registered with. We will verify it matches your sign-up email and send reset instructions.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Registered Email Address',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _busy ? null : _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (_success != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _success!,
                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Send Reset Email'),
        ),
      ],
    );
  }
}
