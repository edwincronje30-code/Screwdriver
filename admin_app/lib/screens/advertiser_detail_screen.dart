import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/admin_advertiser_service.dart';
import '../models/admin_views.dart';
import '../widgets/advertiser_card.dart';

/// Advertiser detail + payment controls:
/// Mark Paid (+30), Custom Extend (date/time picker), Block/Unblock,
/// payment history log, and their listings' visibility.
class AdvertiserDetailScreen extends StatelessWidget {
  const AdvertiserDetailScreen({super.key, required this.advertiser});

  final Advertiser advertiser;

  AdminAdvertiserService get _service => AdminAdvertiserService();

  /// Asks for an optional payment amount (ZAR) before a payment action.
  /// Returns null = cancelled (caller must abort). Empty field = null amount.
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
    if (text.isEmpty) return 0; // confirmed with no amount recorded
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
    final amount = await _askAmount(context, 'Set expiry: ${formatDateTime(chosen)}');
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _service;

    return Scaffold(
      appBar: AppBar(title: Text(advertiser.businessName, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: StreamBuilder<Advertiser?>(
        stream: service.watchAdvertiser(advertiser.uid),
        initialData: advertiser,
        builder: (context, snap) {
          final current = snap.data ?? advertiser;
          final now = DateTime.now();
          final category = adminCategoryFor(current, now);
          final color = categoryColor(context, category);
          final isBlocked = current.subscriptionStatus == SubscriptionStatus.blocked;
          return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(current.businessName, style: theme.textTheme.titleLarge),
                      ),
                      Chip(
                        label: Text(category.badgeLabel,
                            style: TextStyle(color: color, fontWeight: FontWeight.w700)),
                        avatar: Icon(Icons.shield_outlined, size: 18, color: color),
                        side: BorderSide(color: color),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('@${current.username} â€¢ ${current.email}'),
                  const SizedBox(height: 10),
                  Text(
                    countdownUntil(current.paidUntil, now),
                    style: theme.textTheme.titleMedium?.copyWith(color: color),
                  ),
                  Text('Paid until ${formatDateTime(current.paidUntil)}'),
                  if (current.lastPaymentDate != null)
                    Text('Last payment ${formatDateTime(current.lastPaymentDate!)}'),
                  Text('Account created ${formatDate(current.createdAt)}'),
                  Text('UID: ${current.uid}', style: theme.textTheme.bodySmall),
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
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => _markPaid(context, current),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_month_outlined),
            label: const Text('Custom Extend / Set Expiry Date'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => _customExtend(context, current),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: Icon(isBlocked ? Icons.lock_open : Icons.block),
            label: Text(isBlocked ? 'Unblock User' : 'Block User Immediately'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: isBlocked ? null : theme.colorScheme.error,
            ),
            onPressed: () => _toggleBlock(context, current),
          ),
          const SizedBox(height: 24),
          Text('Their Listings', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          StreamBuilder<List<Listing>>(
            stream: service.watchAdvertiserListings(advertiser.uid),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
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
                          l.isActive ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          color: l.isActive ? null : theme.colorScheme.error,
                        ),
                        title: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${l.suburb.isEmpty ? l.city : '${l.suburb}, ${l.city}'} â€¢ '
                          '${l.isActive ? 'Active' : 'Inactive'}',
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
              if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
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
                  ].join(' â€¢ ');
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

