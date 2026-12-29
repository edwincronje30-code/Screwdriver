import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/admin_advertiser_service.dart';
import '../models/admin_views.dart';
import '../widgets/pdf_viewer_helper.dart';

/// Full synced Member profile in Admin app (Requirements 13 & 14):
/// - Username, registered email, password reset status, membership tier,
///   Terms & Conditions acceptance status & timestamp
/// - Approve Free/Paid Membership (+30 days / Set Free / Custom Expiry / Block)
/// - Uploaded Proofs of Payment (open PDF, Approve, Reject)
class MemberDetailScreen extends StatelessWidget {
  const MemberDetailScreen({super.key, required this.member});

  final MemberProfile member;

  AdminAdvertiserService get _service => AdminAdvertiserService();

  Future<void> _customExpiry(BuildContext context, MemberProfile current) async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current.paidUntil.isAfter(now) ? current.paidUntil : now.add(const Duration(days: 30)),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (pickedDate == null || !context.mounted) return;
    final days = pickedDate.difference(current.paidUntil).inDays;
    await _service.updateMemberMembership(
      member: current,
      tier: pickedDate.isAfter(now) ? MembershipTier.paid : MembershipTier.free,
      newPaidUntil: pickedDate,
      daysAdded: days,
      method: 'admin_custom_expiry',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated expiry to ${formatDate(pickedDate)}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _service;

    return Scaffold(
      appBar: AppBar(title: Text('@${member.username}')),
      body: StreamBuilder<MemberProfile?>(
        stream: service.watchMember(member.uid),
        initialData: member,
        builder: (context, snap) {
          final current = snap.data ?? member;
          final now = DateTime.now();
          final isPaid = current.isPaidActiveAt(now);
          final isBlocked = current.subscriptionStatus == SubscriptionStatus.blocked;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Synced Profile Card (Requirement 14)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '@${current.username}',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          Chip(
                            label: Text(
                              isBlocked
                                  ? 'BLOCKED'
                                  : isPaid
                                      ? 'PAID (20 imgs)'
                                      : 'FREE (6 imgs)',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      _infoRow('Registered Email', current.email),
                      _infoRow('Membership Tier', current.membershipTier.displayLabel),
                      _infoRow('Image Limit', '${current.maxImagesAt(now)} images/listing'),
                      _infoRow(
                        'Paid Until',
                        current.paidUntil.millisecondsSinceEpoch > 0
                            ? formatDateTime(current.paidUntil)
                            : 'Not active',
                      ),
                      _infoRow(
                        'Terms & Legals',
                        current.termsAccepted
                            ? '${current.termsStatus.isNotEmpty ? current.termsStatus : SupportConfig.termsAgreementStatus}'
                                '${current.termsAcceptedAt != null ? "\nAccepted: ${formatDateTime(current.termsAcceptedAt!)}" : ""}'
                            : 'Not yet recorded',
                      ),
                      StreamBuilder<List<PasswordResetRequest>>(
                        stream: service.watchPasswordResetsForUser(current.uid),
                        builder: (context, resetSnap) {
                          final resets = resetSnap.data ?? const <PasswordResetRequest>[];
                          final latest = resets.isNotEmpty ? resets.first : null;
                          final label = latest != null
                              ? '${latest.status} (${formatDateTime(latest.createdAt)})'
                              : current.passwordResetStatus;
                          return _infoRow('Password Reset Status', label);
                        },
                      ),
                      _infoRow('UID', current.uid),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('Membership Controls', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.workspace_premium),
                label: const Text('Approve / Extend Paid (+30 Days)'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: () async {
                  await service.setMemberPaidPlus30(current);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Member set to Paid (+30 days).')),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Custom Paid Expiry Date'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => _customExpiry(context, current),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_outline),
                label: const Text('Downgrade / Set Free Membership'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () async {
                  await service.setMemberFree(current);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Member set to Free tier (6 images).')),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: Icon(isBlocked ? Icons.lock_open : Icons.block),
                label: Text(isBlocked ? 'Unblock Member' : 'Block Member'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isBlocked ? null : theme.colorScheme.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () async {
                  await service.setMemberBlocked(current, !isBlocked);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(isBlocked ? 'Member unblocked.' : 'Member blocked.'),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 24),

              // Uploaded Proofs of Payment
              Text('Uploaded Proofs of Payment', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<ProofOfPayment>>(
                stream: service.watchProofsForUser(current.uid),
                builder: (context, popSnap) {
                  final pops = popSnap.data ?? const <ProofOfPayment>[];
                  if (pops.isEmpty) {
                    return const Text('No Proof of Payment PDFs uploaded yet.');
                  }
                  return Column(
                    children: pops.map((pop) {
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                          title: Text(pop.fileName),
                          subtitle: Text(
                            '${(pop.pdfSizeBytes / 1024).toStringAsFixed(1)} KB • '
                            'Status: ${pop.status.toUpperCase()} • ${formatDateTime(pop.createdAt)}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'view') {
                                await openOrShareProofPdf(context, pop);
                              } else if (value == 'approve') {
                                await service.approveProofAndActivate(pop);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Approved & +30 days activated!'),
                                    ),
                                  );
                                }
                              } else if (value == 'reject') {
                                await service.updateProofStatus(
                                  popId: pop.id,
                                  status: 'rejected',
                                  note: 'Rejected by Admin',
                                );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'view', child: Text('View / Share PDF')),
                              PopupMenuItem(value: 'approve', child: Text('Approve (+30 Days Paid)')),
                              PopupMenuItem(value: 'reject', child: Text('Reject')),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Payment History
              Text('Payment History', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<PaymentRecord>>(
                stream: service.watchMemberPayments(current.uid),
                builder: (context, paySnap) {
                  final payments = paySnap.data ?? const <PaymentRecord>[];
                  if (payments.isEmpty) {
                    return const Text('No payments recorded yet.');
                  }
                  return Column(
                    children: payments.map((p) {
                      return ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: Text(p.method ?? 'Payment recorded'),
                        subtitle: Text(
                          [
                            if (p.createdAt != null) formatDateTime(p.createdAt!),
                            if (p.daysAdded != null) '${p.daysAdded} days',
                          ].join(' • '),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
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
}
