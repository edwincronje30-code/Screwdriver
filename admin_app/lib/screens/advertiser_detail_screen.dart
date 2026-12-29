import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/admin_advertiser_service.dart';
import '../models/admin_views.dart';
import '../widgets/advertiser_card.dart';
import '../widgets/flashing_alert.dart';
import '../widgets/pdf_viewer_helper.dart';

/// Advertiser detail + payment controls + synced profile data (Req 14) +
/// hidden Greek service block (Req 15) + Non-Services (Req 16) +
/// flashing RED scam flags (Req 18) & flashing PURPLE responses (Req 19) +
/// uploaded Proofs of Payment.
class AdvertiserDetailScreen extends StatelessWidget {
  const AdvertiserDetailScreen({super.key, required this.advertiser});

  final Advertiser advertiser;

  AdminAdvertiserService get _service => AdminAdvertiserService();

  Future<double?> _askAmount(BuildContext context, String title) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount received (R, optional)',
            prefixText: 'R ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    final text = controller.text.trim();
    controller.dispose();
    if (confirmed != true) return null;
    if (text.isEmpty) return 0;
    return double.tryParse(text.replaceAll(',', '.'));
  }

  Future<void> _run(BuildContext context, Future<void> Function() action,
      String successMessage) async {
    try {
      await action();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  Future<void> _markPaid(BuildContext context, Advertiser current) async {
    final amount = await _askAmount(context, 'Mark as Paid (+30 days)');
    if (amount == null || !context.mounted) return;
    await _run(
      context,
      () => _service.markPaidPlus30(current, amount: amount),
      'Paid +30 days. New expiry: '
      '${formatDate(current.paidUntil.isAfter(DateTime.now()) ? current.paidUntil.add(const Duration(days: 30)) : DateTime.now().add(const Duration(days: 30)))}',
    );
  }

  Future<void> _customExtend(BuildContext context, Advertiser current) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current.paidUntil.isAfter(DateTime.now())
          ? current.paidUntil
          : DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      helpText: 'Set expiry date',
    );
    if (pickedDate == null || !context.mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current.paidUntil),
      helpText: 'Set expiry time',
    );
    final chosen = pickedTime == null
        ? pickedDate
        : DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
    if (!context.mounted) return;
    final amount =
        await _askAmount(context, 'Set expiry: ${formatDateTime(chosen)}');
    if (amount == null || !context.mounted) return;
    await _run(
      context,
      () => _service.setPaidUntil(current, chosen, amount: amount),
      'Expiry set to ${formatDateTime(chosen)}.',
    );
  }

  Future<void> _toggleBlock(BuildContext context, Advertiser current) async {
    final blocked = current.subscriptionStatus != SubscriptionStatus.blocked;
    if (blocked) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Block this advertiser?'),
          content: Text(
            '${current.businessName} (@${current.username}) will lose '
            'public visibility immediately.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Block'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    await _run(
      context,
      () => _service.setBlocked(current, blocked),
      blocked ? 'Advertiser blocked.' : 'Advertiser unblocked.',
    );
  }

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                '$label:',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _service;

    return Scaffold(
      appBar: AppBar(
        title: Text(advertiser.businessName,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: StreamBuilder<Advertiser?>(
        stream: service.watchAdvertiser(advertiser.uid),
        initialData: advertiser,
        builder: (context, snap) {
          final current = snap.data ?? advertiser;
          final now = DateTime.now();
          final category = adminCategoryFor(current, now);
          final color = categoryColor(context, category);
          final isBlocked =
              current.subscriptionStatus == SubscriptionStatus.blocked;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Flashing RED / PURPLE Scam Flag Alerts (Requirements 18 & 19)
              StreamBuilder<List<ScamFlag>>(
                stream: service.watchFlagsForAdvertiser(current.uid),
                builder: (context, flagSnap) {
                  final flags = flagSnap.data ?? const <ScamFlag>[];
                  final active = flags
                      .where((f) => f.status != ScamFlagStatus.resolved)
                      .toList();
                  if (active.isEmpty) return const SizedBox.shrink();
                  return Column(
                    children: active.map((flag) {
                      final isPurple = flag.isFlashingPurple;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: FlashingAlertBanner(
                          color: Color(isPurple
                              ? AppPalette.scamPurpleAlert
                              : AppPalette.scamRedAlert),
                          icon: isPurple
                              ? Icons.rate_review
                              : Icons.report_problem,
                          title: isPurple
                              ? 'FLASHING PURPLE ALERT — Advertiser Reviewed & Responded'
                              : 'FLASHING RED ALERT — Flagged as Possible Scam',
                          subtitle: [
                            if (flag.reason.isNotEmpty) 'Reason: ${flag.reason}',
                            if (isPurple && flag.advertiserResponse.isNotEmpty)
                              'Response: "${flag.advertiserResponse}"',
                            'Flagged: ${formatDateTime(flag.createdAt)}',
                          ].join('\n'),
                          trailing: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.black26,
                            ),
                            onPressed: () => service.resolveScamFlag(flag.id),
                            child: const Text('Resolve'),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),

              // Main Profile Card with Synced Data (Requirement 14)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(current.businessName,
                                style: theme.textTheme.titleLarge),
                          ),
                          Chip(
                            label: Text(
                              category.badgeLabel,
                              style: TextStyle(
                                  color: color, fontWeight: FontWeight.w700),
                            ),
                            avatar: Icon(Icons.shield_outlined,
                                size: 18, color: color),
                            side: BorderSide(color: color),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        countdownUntil(current.paidUntil, now),
                        style: theme.textTheme.titleMedium?.copyWith(color: color),
                      ),
                      const Divider(height: 20),
                      _infoRow('Username', '@${current.username}'),
                      _infoRow('Registered Email', current.email),
                      _infoRow(
                        'Membership Tier',
                        '${current.effectiveTierAt(now).displayLabel} '
                        '(${current.maxImagesAt(now)} images/listing)',
                      ),
                      _infoRow(
                        'Paid Until',
                        formatDateTime(current.paidUntil),
                      ),
                      if (current.lastPaymentDate != null)
                        _infoRow('Last Payment',
                            formatDateTime(current.lastPaymentDate!)),
                      _infoRow(
                        'Terms & Legals',
                        current.termsAccepted
                            ? '${current.termsStatus.isNotEmpty ? current.termsStatus : SupportConfig.termsAgreementStatus}'
                                '${current.termsAcceptedAt != null ? "\nAccepted: ${formatDateTime(current.termsAcceptedAt!)}" : ""}'
                            : (current.termsStatus.isNotEmpty
                                ? current.termsStatus
                                : 'Not yet recorded'),
                      ),
                      StreamBuilder<List<PasswordResetRequest>>(
                        stream: service.watchPasswordResetsForUser(current.uid),
                        builder: (context, resetSnap) {
                          final resets =
                              resetSnap.data ?? const <PasswordResetRequest>[];
                          final latest = resets.isNotEmpty ? resets.first : null;
                          final label = latest != null
                              ? '${latest.status} (${formatDateTime(latest.createdAt)})'
                              : current.passwordResetStatus;
                          return _infoRow('Password Reset Status', label);
                        },
                      ),
                      _infoRow('Created', formatDate(current.createdAt)),
                      _infoRow('UID', current.uid),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Hidden Greek Service Block & Non-Services (Requirements 15 & 16)
              Card(
                color: Colors.purple.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Hidden Greek Service Block (Admin & Dashboard View)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        current.greekEnabled ||
                                current.greekDetails.trim().isNotEmpty
                            ? 'Status: ENABLED\n${current.greekDetails.trim().isNotEmpty ? current.greekDetails.trim() : "No extra details provided."}'
                            : 'Status: Not enabled',
                      ),
                      const Divider(height: 16),
                      const Text(
                        'Non-Services (Not Offered)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        current.nonServices.isEmpty
                            ? 'None listed.'
                            : current.nonServices.join(', '),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('Payment Controls', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Mark as Paid (+30 Days)'),
                style:
                    FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => _markPaid(context, current),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Custom Extend / Set Expiry Date'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52)),
                onPressed: () => _customExtend(context, current),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: Icon(isBlocked ? Icons.lock_open : Icons.block),
                label: Text(
                    isBlocked ? 'Unblock User' : 'Block User Immediately'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: isBlocked ? null : theme.colorScheme.error,
                ),
                onPressed: () => _toggleBlock(context, current),
              ),
              const SizedBox(height: 24),

              // Uploaded Proofs of Payment
              Text('Uploaded Proofs of Payment',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<ProofOfPayment>>(
                stream: service.watchProofsForUser(current.uid),
                builder: (context, popSnap) {
                  final pops = popSnap.data ?? const <ProofOfPayment>[];
                  if (pops.isEmpty) {
                    return const Text('No Proof of Payment PDFs uploaded.');
                  }
                  return Column(
                    children: pops.map((pop) {
                      return Card(
                        child: ListTile(
                          leading:
                              const Icon(Icons.picture_as_pdf, color: Colors.red),
                          title: Text(pop.fileName),
                          subtitle: Text(
                            '${(pop.pdfSizeBytes / 1024).toStringAsFixed(1)} KB • '
                            '${pop.status.toUpperCase()} • ${formatDateTime(pop.createdAt)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'View / Share PDF',
                            icon: const Icon(Icons.open_in_new),
                            onPressed: () => openOrShareProofPdf(context, pop),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),

              Text('Their Listings', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<Listing>>(
                stream: service.watchAdvertiserListings(advertiser.uid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) return Text('Error: ${snap.error}');
                  final listings = snap.data ?? const <Listing>[];
                  if (listings.isEmpty) {
                    return const Text('No listings yet.');
                  }
                  return Column(
                    children: listings
                        .map(
                          (l) => ListTile(
                            leading: Icon(
                              l.isActive
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: l.isActive ? null : theme.colorScheme.error,
                            ),
                            title: Text(l.title,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${l.suburb.isEmpty ? l.city : '${l.suburb}, ${l.city}'} • '
                              '${l.isActive ? 'Active' : 'Inactive'} • '
                              '${l.imageUrls.length} images',
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              Text('Payment History', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<PaymentRecord>>(
                stream: service.watchPayments(advertiser.uid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) return Text('Error: ${snap.error}');
                  final payments = snap.data ?? const <PaymentRecord>[];
                  if (payments.isEmpty) {
                    return const Text('No payments recorded yet.');
                  }
                  return Column(
                    children: payments.map((p) {
                      final subtitle = [
                        if (p.createdAt != null) formatDateTime(p.createdAt!),
                        if (p.daysAdded != null)
                          p.daysAdded! >= 0
                              ? '+${p.daysAdded} days'
                              : '${p.daysAdded} days',
                        if (p.method != null) p.method,
                        if (p.note != null) p.note!,
                      ].join(' • ');
                      return ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: Text(p.amount == null || p.amount == 0
                            ? 'Payment recorded'
                            : formatZar(p.amount)),
                        subtitle: Text(subtitle),
                        trailing: p.paidUntilAfter == null
                            ? null
                            : Text('to ${formatDate(p.paidUntilAfter!)}'),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}
