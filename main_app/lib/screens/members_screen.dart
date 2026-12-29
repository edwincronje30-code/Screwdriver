import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/advertiser_auth_service.dart';
import '../data/app_session.dart';
import '../data/listing_service.dart';
import '../data/mailer_service.dart';
import '../widgets/support_footer.dart';
import 'advertiser_dashboard_screen.dart';
import 'listing_edit_screen.dart';
import 'member_login_screen.dart';
import 'register_screen.dart';

/// Members page (Requirements 10, 11, 12 + Legal v3 EFT checkout checkbox):
/// - Free Membership (6 images per listing)
/// - Paid Membership (up to 20 images per listing)
/// - "Register for Paid Membership" link
/// - "Payment Details" link
/// - PDF-only Proof of Payment upload
/// - Notice: "Your membership will be activated within 24 hours after payment verification."
/// - On upload: silently emails in background and shows ONLY checkmark "Mail sent."
///   (NEVER exposes recipient email address to the user!).
class MembersScreen extends StatefulWidget {
  const MembersScreen({
    super.key,
    required this.firebaseReady,
    required this.catalog,
  });

  final bool firebaseReady;
  final SaLocationCatalog catalog;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  bool _eftAccepted = false;
  bool _uploading = false;
  bool _mailSent = false;
  String? _selectedFileName;
  String? _error;

  Future<void> _showPaymentDetails() async {
    final details = await ListingService().fetchPaymentDetails();
    if (!mounted) return;
    final username = AppSession.instance.username;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.account_balance_outlined),
            SizedBox(width: 8),
            Text('Payment Details (EFT)'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailRow('Bank', details['bankName'] ?? ''),
              _detailRow('Account Holder', details['accountHolder'] ?? ''),
              _detailRow('Account Number', details['accountNumber'] ?? ''),
              _detailRow('Branch Code', details['branchCode'] ?? ''),
              _detailRow('Account Type', details['accountType'] ?? ''),
              _detailRow('Fee', details['monthlyFee'] ?? ''),
              _detailRow(
                'Reference',
                username.isNotEmpty
                    ? username
                    : (details['referenceHint'] ?? 'Your Username'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Once-off prepaid EFT for 30 days of software access. No recurring billing.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 110,
              child: Text(
                '$label:',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );

  Future<void> _uploadProofOfPayment() async {
    final session = AppSession.instance;
    if (!session.isLoggedIn) {
      setState(() => _error = 'Please log in or register first to upload Proof of Payment.');
      return;
    }
    if (!_eftAccepted) {
      setState(() => _error = 'Please tick the Prepaid EFT checkout confirmation box first.');
      return;
    }

    setState(() {
      _error = null;
      _mailSent = false;
    });

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    final name = file.name;
    if (!name.toLowerCase().endsWith('.pdf')) {
      setState(() => _error = 'Only PDF files are allowed for Proof of Payment.');
      return;
    }

    var bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null || bytes.isEmpty) {
      setState(() => _error = 'Could not read the selected PDF file.');
      return;
    }
    if (bytes.length > ListingLimits.maxPdfBytes) {
      setState(() => _error = 'PDF file must be under 5 MB.');
      return;
    }
    if (bytes.length < 4 || String.fromCharCodes(bytes.sublist(0, 4)) != '%PDF') {
      setState(() => _error = 'The selected file is not a valid PDF document.');
      return;
    }

    setState(() {
      _uploading = true;
      _selectedFileName = name;
    });

    try {
      final saved = await ListingService().saveProofOfPayment(
        uid: session.currentUser.value!.uid,
        username: session.username,
        email: session.email,
        accountType: session.accountType.isEmpty ? 'member' : session.accountType,
        fileName: name,
        pdfBytes: bytes,
        eftCheckboxAccepted: _eftAccepted,
      );

      // Email in background via Gmail SMTP mailer — DO NOT display recipient email!
      await MailerService().sendProofOfPayment(
        proofOfPaymentId: saved.id,
        username: session.username,
        registeredEmail: session.email,
        accountType: session.accountType.isEmpty ? 'member' : session.accountType,
        fileName: name,
        pdfBase64: saved.base64Pdf,
      );

      if (!mounted) return;
      setState(() {
        _mailSent = true;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Upload failed: $e');
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _logout() async {
    await AdvertiserAuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = AppSession.instance;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Members'),
        actions: [
          ListenableBuilder(
            listenable: session.version,
            builder: (_, __) {
              if (!session.isLoggedIn) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: ListenableBuilder(
        listenable: session.version,
        builder: (context, _) {
          final isPaid = session.isPaidActive.value;
          final isLoggedIn = session.isLoggedIn;
          final maxImgs = session.maxListingImages;
          final adv = session.advertiserProfile.value;
          final mem = session.memberProfile.value;
          final paidUntil = adv?.paidUntil ?? mem?.paidUntil;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Account Status Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isPaid ? Icons.workspace_premium : Icons.person_outline,
                            size: 32,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isLoggedIn
                                      ? '@${session.username} (${session.accountType})'
                                      : 'Not logged in',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  isPaid
                                      ? 'Active Paid Membership — Darker Lilac Theme'
                                      : isLoggedIn
                                          ? 'Free Membership — Lilac Theme'
                                          : 'Guest — Free Lilac Theme',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text('Image upload limit: $maxImgs images per listing'),
                      if (isPaid && paidUntil != null)
                        Text('Paid until: ${formatDate(paidUntil)}'),
                      const SizedBox(height: 12),
                      if (!isLoggedIn)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => MemberLoginScreen(
                                    firebaseReady: widget.firebaseReady,
                                    catalog: widget.catalog,
                                  ),
                                ),
                              ),
                              child: const Text('Member Login'),
                            ),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => RegisterScreen(
                                    firebaseReady: widget.firebaseReady,
                                    catalog: widget.catalog,
                                  ),
                                ),
                              ),
                              child: const Text('Sign Up'),
                            ),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (session.accountType == 'advertiser')
                              FilledButton.icon(
                                icon: const Icon(Icons.dashboard_outlined),
                                label: const Text('Advertiser Dashboard'),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AdvertiserDashboardScreen(
                                      catalog: widget.catalog,
                                    ),
                                  ),
                                ),
                              )
                            else
                              FilledButton.icon(
                                icon: const Icon(Icons.add_photo_alternate_outlined),
                                label: const Text('Create Listing'),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ListingEditScreen(
                                      catalog: widget.catalog,
                                      advertiserUid: session.currentUser.value!.uid,
                                      listing: null,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Two Membership Tiers
              Text('Membership Tiers', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Card(
                      color: !isPaid ? theme.colorScheme.secondaryContainer : null,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Free Membership',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text('• Up to 6 images per listing'),
                            const Text('• Standard lilac theme'),
                            const Text('• Full browsing & Black Book'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Card(
                      color: isPaid ? theme.colorScheme.primaryContainer : null,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Paid Membership',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text('• Up to 20 images per listing'),
                            const Text('• Darker lilac VIP theme'),
                            const Text('• 30-day prepaid EFT access'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Required Links: Register for Paid Membership & Payment Details
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('Register for Paid Membership'),
                    onPressed: () {
                      if (!isLoggedIn) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RegisterScreen(
                              firebaseReady: widget.firebaseReady,
                              catalog: widget.catalog,
                            ),
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'View Payment Details below, then upload your PDF Proof of Payment.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.account_balance_outlined),
                    label: const Text('Payment Details'),
                    onPressed: _showPaymentDetails,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Proof of Payment Upload (PDF Only)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Proof of Payment (PDF only)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.schedule, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                SupportConfig.activationNotice,
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        value: _eftAccepted,
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          LegalContent.prepaidEftCheckboxText,
                          style: TextStyle(fontSize: 13),
                        ),
                        onChanged: (v) =>
                            setState(() => _eftAccepted = v ?? false),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: _uploading
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.picture_as_pdf_outlined),
                        label: Text(
                          _uploading
                              ? 'Uploading PDF…'
                              : 'Upload Proof of Payment (PDF)',
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        onPressed: _uploading || !widget.firebaseReady
                            ? null
                            : _uploadProofOfPayment,
                      ),
                      if (_selectedFileName != null && !_uploading) ...[
                        const SizedBox(height: 8),
                        Text(
                          'File: $_selectedFileName',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      // Requirement 12: DO NOT expose recipient email address!
                      // Only show checkmark confirmation: "Mail sent."
                      if (_mailSent) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.check_circle,
                                color: Colors.green.shade700, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              SupportConfig.mailSentConfirmation,
                              style: TextStyle(
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
