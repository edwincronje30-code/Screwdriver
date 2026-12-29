import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/admin_advertiser_service.dart';
import '../widgets/flashing_alert.dart';
import 'advertiser_detail_screen.dart';

/// Admin Alerts & Support screen:
/// - Active Scam Flags (flashing RED = flagged, flashing PURPLE = advertiser responded)
/// - Submitted Problem Reports (`problem_reports`)
/// - Configurable EFT Payment Details (`config/payment_details`)
class AdminAlertsScreen extends StatelessWidget {
  const AdminAlertsScreen({super.key});

  Future<void> _editPaymentDetails(BuildContext context) async {
    final service = AdminAdvertiserService();
    final current = await service.fetchPaymentDetails();
    if (!context.mounted) return;

    final bankCtrl = TextEditingController(text: current['bankName']);
    final holderCtrl = TextEditingController(text: current['accountHolder']);
    final accCtrl = TextEditingController(text: current['accountNumber']);
    final branchCtrl = TextEditingController(text: current['branchCode']);
    final typeCtrl = TextEditingController(text: current['accountType']);
    final feeCtrl = TextEditingController(text: current['monthlyFee']);
    final refCtrl = TextEditingController(text: current['referenceHint']);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('EFT Payment Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(labelText: 'Bank Name'),
              ),
              TextField(
                controller: holderCtrl,
                decoration: const InputDecoration(labelText: 'Account Holder'),
              ),
              TextField(
                controller: accCtrl,
                decoration: const InputDecoration(labelText: 'Account Number'),
              ),
              TextField(
                controller: branchCtrl,
                decoration: const InputDecoration(labelText: 'Branch Code'),
              ),
              TextField(
                controller: typeCtrl,
                decoration: const InputDecoration(labelText: 'Account Type'),
              ),
              TextField(
                controller: feeCtrl,
                decoration: const InputDecoration(labelText: '30-Day Fee (e.g. R 250)'),
              ),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(labelText: 'Reference Hint'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      await service.savePaymentDetails({
        'bankName': bankCtrl.text.trim(),
        'accountHolder': holderCtrl.text.trim(),
        'accountNumber': accCtrl.text.trim(),
        'branchCode': branchCtrl.text.trim(),
        'accountType': typeCtrl.text.trim(),
        'monthlyFee': feeCtrl.text.trim(),
        'referenceHint': refCtrl.text.trim(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment details updated for Main App.')),
        );
      }
    }
    bankCtrl.dispose();
    holderCtrl.dispose();
    accCtrl.dispose();
    branchCtrl.dispose();
    typeCtrl.dispose();
    feeCtrl.dispose();
    refCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = AdminAdvertiserService();
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.account_balance_outlined),
          label: const Text('Edit EFT Payment Details (Shown in Main App)'),
          onPressed: () => _editPaymentDetails(context),
        ),
        const SizedBox(height: 18),

        // Scam Flags Section
        Text('Scam Flags & Advertiser Reviews', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<List<ScamFlag>>(
          stream: service.watchAllScamFlags(),
          builder: (context, snap) {
            final flags = snap.data ?? const <ScamFlag>[];
            final active = flags
                .where((f) => f.status != ScamFlagStatus.resolved)
                .toList();
            if (active.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No active scam flags right now.'),
                ),
              );
            }
            return Column(
              children: active.map((flag) {
                final isPurple = flag.isFlashingPurple;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FlashingAlertBanner(
                        color: Color(isPurple
                            ? AppPalette.scamPurpleAlert
                            : AppPalette.scamRedAlert),
                        icon: isPurple
                            ? Icons.rate_review
                            : Icons.report_problem,
                        title: isPurple
                            ? 'ADVERTISER RESPONDED — ${flag.advertiserBusinessName.isNotEmpty ? flag.advertiserBusinessName : "@${flag.advertiserUsername}"}'
                            : 'POSSIBLE SCAM FLAG — ${flag.advertiserBusinessName.isNotEmpty ? flag.advertiserBusinessName : "@${flag.advertiserUsername}"}',
                        subtitle: isPurple
                            ? 'Response: "${flag.advertiserResponse}"'
                            : (flag.reason.isNotEmpty
                                ? 'Reason: ${flag.reason}'
                                : 'Flagged on ${formatDateTime(flag.createdAt)}'),
                        trailing: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.black26,
                          ),
                          onPressed: () => service.resolveScamFlag(flag.id),
                          child: const Text('Resolve'),
                        ),
                        onTap: () async {
                          final adv = await service
                              .watchAdvertiser(flag.advertiserUid)
                              .first;
                          if (adv != null && context.mounted) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AdvertiserDetailScreen(advertiser: adv),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 20),

        // Problem Reports Section
        Text('Contact / Problem Reports', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<List<ProblemReport>>(
          stream: service.watchProblemReports(),
          builder: (context, snap) {
            final reports = snap.data ?? const <ProblemReport>[];
            if (reports.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No problem reports submitted yet.'),
                ),
              );
            }
            return Column(
              children: reports.map((r) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.support_agent_outlined),
                    title: Text('@${r.username} (${r.registeredEmail})'),
                    subtitle: Text(
                      '${r.message}\n${formatDateTime(r.createdAt)}',
                    ),
                    isThreeLine: true,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
