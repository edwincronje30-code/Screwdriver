import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/advertiser_auth_service.dart';
import '../data/app_session.dart';
import '../data/mailer_service.dart';
import '../widgets/support_footer.dart';

/// Global Contact / Problem Reporting page (Requirements 7, 8, 9).
///
/// Auto-fills username if logged in; automatically looks up the registered
/// email address from Firestore so replies can be sent back; sends via the
/// shared Gmail SMTP mailer to salistings123problems@gmail.com.
class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key});

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _messageController = TextEditingController();

  Timer? _debounce;
  bool _lookingUp = false;
  bool _sending = false;
  AccountLookupResult? _lookupResult;
  bool _lookupAttempted = false;
  String? _error;
  String? _confirmation;

  @override
  void initState() {
    super.initState();
    final session = AppSession.instance;
    if (session.username.isNotEmpty) {
      _usernameController.text = session.username;
      _lookupResult = AccountLookupResult(
        uid: session.currentUser.value?.uid ?? '',
        username: session.username,
        email: session.email,
        accountType: session.accountType,
      );
      _lookupAttempted = true;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _usernameController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _lookupResult = null;
      _lookupAttempted = false;
      _error = null;
    });
    final trimmed = normalizeUsername(value);
    if (trimmed.length < 3) return;
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _lookupUsername(trimmed);
    });
  }

  Future<void> _lookupUsername(String rawUsername) async {
    final normalized = normalizeUsername(rawUsername);
    if (normalized.isEmpty) return;
    setState(() => _lookingUp = true);
    final result = await AdvertiserAuthService().lookupByUsername(normalized);
    if (!mounted) return;
    setState(() {
      _lookingUp = false;
      _lookupResult = result;
      _lookupAttempted = true;
    });
  }

  String _maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 1) return email;
    final prefix = email.substring(0, 2);
    final domain = email.substring(at);
    return '$prefix***$domain';
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final username = normalizeUsername(_usernameController.text);

    setState(() {
      _sending = true;
      _error = null;
      _confirmation = null;
    });

    try {
      var account = _lookupResult;
      if (account == null || account.username != username) {
        account = await AdvertiserAuthService().lookupByUsername(username);
      }

      if (account == null) {
        setState(() {
          _error =
              'Could not find a registered account for username "@$username". Please double-check your username.';
          _sending = false;
        });
        return;
      }

      await MailerService().sendContactReport(
        username: account.username,
        registeredEmail: account.email,
        message: _messageController.text,
        userUid: account.uid.isNotEmpty
            ? account.uid
            : AppSession.instance.currentUser.value?.uid,
      );

      if (!mounted) return;
      _messageController.clear();
      setState(() {
        _lookupResult = account;
        _confirmation =
            'Your message has been sent to our support team. Replies will be sent to your registered email address.';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Failed to send report: $e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOwnAccount = _lookupResult != null &&
        AppSession.instance.currentUser.value != null &&
        _lookupResult!.uid == AppSession.instance.currentUser.value!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Contact / Report a Problem')),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.support_agent,
                        color: theme.colorScheme.primary, size: 32),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Enter your username and describe the problem below. '
                        'We automatically pull your registered email so we can reply to you.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _usernameController,
              decoration: InputDecoration(
                labelText: 'Username',
                prefixIcon: const Icon(Icons.person_outline),
                border: const OutlineInputBorder(),
                suffixIcon: _lookingUp
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        tooltip: 'Look up email',
                        icon: const Icon(Icons.search),
                        onPressed: () => _lookupUsername(_usernameController.text),
                      ),
              ),
              onChanged: _onUsernameChanged,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please enter your username'
                  : null,
            ),
            const SizedBox(height: 8),
            if (_lookupResult != null)
              Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green.shade700, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isOwnAccount
                          ? 'Registered email attached: ${_lookupResult!.email}'
                          : 'Registered email found (${_maskEmail(_lookupResult!.email)}) — attached for replies.',
                      style: TextStyle(
                        color: Colors.green.shade800,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              )
            else if (_lookupAttempted && !_lookingUp)
              Text(
                'Username not found. Please check spelling.',
                style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _messageController,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Describe the problem',
                hintText: 'Please share as much detail as possible…',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please describe the problem'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (_confirmation != null) ...[
              const SizedBox(height: 14),
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: Colors.green.shade700),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _confirmation!,
                          style: TextStyle(
                            color: Colors.green.shade900,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.send),
              label: _sending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Send'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _sending ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}
