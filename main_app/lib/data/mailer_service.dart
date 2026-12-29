import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared/shared.dart';

/// Shared client-side bridge to the server-side Gmail SMTP mailer
/// (`server/server.js`, configured via GMAIL_USER / GMAIL_APP_PASSWORD).
///
/// If `MAILER_API_URL` is provided at build time via `--dart-define`, calls
/// the HTTP endpoint directly. Always records/queues cleanly in Firestore
/// (`mail_outbox`, `problem_reports`, `password_reset_requests`) so nothing
/// is ever lost on Firebase Spark (card-free) mode.
class MailerService {
  MailerService([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  String get _baseUrl {
    final url = SupportConfig.mailerApiUrl.trim();
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  Future<bool> _post(String path, Map<String, dynamic> body) async {
    if (_baseUrl.isEmpty) return false;
    try {
      final uri = Uri.parse('$_baseUrl$path');
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Sends password reset instructions via Gmail SMTP mailer + logs request
  /// so the Admin app reflects synced password reset status.
  Future<void> sendPasswordReset({
    required String email,
    required String username,
    required String uid,
    required String accountType,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    // 1. Try direct Gmail SMTP server endpoint if configured.
    final sentViaSmtp = await _post('/api/send-password-reset', {
      'email': normalizedEmail,
      'username': username,
      'uid': uid,
      'accountType': accountType,
    });

    // 2. Also trigger Firebase Auth password reset email as backup when SMTP
    //    endpoint is not directly reachable.
    var sentViaFirebase = false;
    if (!sentViaSmtp) {
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: normalizedEmail);
        sentViaFirebase = true;
      } catch (_) {
        // Queue in mail_outbox below.
      }
    }

    // 3. Log password reset audit entry for Admin app profile sync.
    final status = sentViaSmtp
        ? 'Reset sent via Gmail SMTP'
        : sentViaFirebase
            ? 'Reset sent (Firebase Auth)'
            : 'Queued for Gmail SMTP';
    try {
      await _db.collection(Collections.passwordResetRequests).add({
        'uid': uid,
        'username': username,
        'email': normalizedEmail,
        'accountType': accountType,
        'status': status,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}

    // 4. Queue in mail_outbox if direct SMTP call did not succeed.
    if (!sentViaSmtp) {
      try {
        await _db.collection(Collections.mailOutbox).add({
          'type': 'password_reset',
          'email': normalizedEmail,
          'username': username,
          'uid': uid,
          'accountType': accountType,
          'status': 'queued',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  /// Sends Contact / Problem report to `salistings123problems@gmail.com`
  /// via Gmail SMTP mailer and logs it in `problem_reports`.
  Future<void> sendContactReport({
    required String username,
    required String registeredEmail,
    required String message,
    String? userUid,
  }) async {
    final cleanUsername = normalizeUsername(username);
    final cleanMessage = message.trim();

    // 1. Always save in Firestore problem_reports.
    await _db.collection(Collections.problemReports).add({
      'username': cleanUsername,
      'registeredEmail': registeredEmail,
      'message': cleanMessage,
      if (userUid != null && userUid.isNotEmpty) 'userUid': userUid,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Call Gmail SMTP server endpoint if configured.
    final sentViaSmtp = await _post('/api/send-contact-report', {
      'username': cleanUsername,
      'registeredEmail': registeredEmail,
      'message': cleanMessage,
      'to': SupportConfig.problemsEmail,
    });

    // 3. Queue for background Gmail SMTP worker if endpoint isn't configured.
    if (!sentViaSmtp) {
      await _db.collection(Collections.mailOutbox).add({
        'type': 'contact_report',
        'to': SupportConfig.problemsEmail,
        'username': cleanUsername,
        'registeredEmail': registeredEmail,
        'message': cleanMessage,
        'status': 'queued',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Sends Proof of Payment PDF in the background to the payments department.
  /// Recipient address is intentionally never exposed in UI confirmations.
  Future<void> sendProofOfPayment({
    required String proofOfPaymentId,
    required String username,
    required String registeredEmail,
    required String accountType,
    required String fileName,
    required String pdfBase64,
    String note = '',
  }) async {
    final sentViaSmtp = await _post('/api/send-proof-of-payment', {
      'username': username,
      'registeredEmail': registeredEmail,
      'accountType': accountType,
      'fileName': fileName,
      'pdfBase64': pdfBase64,
      'note': note,
    });

    if (!sentViaSmtp) {
      await _db.collection(Collections.mailOutbox).add({
        'type': 'proof_of_payment',
        'proofOfPaymentId': proofOfPaymentId,
        'username': username,
        'registeredEmail': registeredEmail,
        'accountType': accountType,
        'fileName': fileName,
        'note': note,
        'status': 'queued',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }
}
