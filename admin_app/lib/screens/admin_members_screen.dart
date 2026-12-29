import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/admin_advertiser_service.dart';
import '../widgets/pdf_viewer_helper.dart';
import 'member_detail_screen.dart';

/// Admin "Members" screen (Requirement 13):
/// - View, manage, and approve Free / Paid memberships
/// - Access, view, approve, or reject uploaded PDF Proofs of Payment
class AdminMembersScreen extends StatefulWidget {
  const AdminMembersScreen({super.key});

  @override
  State<AdminMembersScreen> createState() => _AdminMembersScreenState();
}

class _AdminMembersScreenState extends State<AdminMembersScreen> {
  String _query = '';
  int _tabIndex = 0; // 0 = Members, 1 = Proofs of Payment

  @override
  Widget build(BuildContext context) {
    final service = AdminAdvertiserService();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.groups_outlined),
                label: Text('Members'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.picture_as_pdf_outlined),
                label: Text('Proofs of Payment'),
              ),
            ],
            selected: {_tabIndex},
            onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
          ),
        ),
        if (_tabIndex == 0) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search member username or email…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<MemberProfile>>(
              stream: service.watchMembers(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting &&
                    !snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }
                final all = snap.data ?? const <MemberProfile>[];
                final visible = all.where((m) {
                  if (_query.isEmpty) return true;
                  return m.username.toLowerCase().contains(_query) ||
                      m.email.toLowerCase().contains(_query);
                }).toList();
                if (visible.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No registered members yet.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final now = DateTime.now();
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final m = visible[index];
                    final isPaid = m.isPaidActiveAt(now);
                    final isBlocked =
                        m.subscriptionStatus == SubscriptionStatus.blocked;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isBlocked
                              ? Colors.red.shade100
                              : isPaid
                                  ? Colors.purple.shade100
                                  : Colors.grey.shade200,
                          child: Icon(
                            isBlocked
                                ? Icons.block
                                : isPaid
                                    ? Icons.workspace_premium
                                    : Icons.person_outline,
                          ),
                        ),
                        title: Text('@${m.username}'),
                        subtitle: Text(
                          '${m.email}\n'
                          'Terms: ${m.termsAccepted ? "Agreed" : "Pending"} • '
                          'Reset: ${m.passwordResetStatus}',
                        ),
                        isThreeLine: true,
                        trailing: Chip(
                          label: Text(
                            isBlocked
                                ? 'BLOCKED'
                                : isPaid
                                    ? 'PAID'
                                    : 'FREE',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MemberDetailScreen(member: m),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ] else ...[
          Expanded(
            child: StreamBuilder<List<ProofOfPayment>>(
              stream: service.watchAllProofsOfPayment(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting &&
                    !snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }
                final pops = snap.data ?? const <ProofOfPayment>[];
                if (pops.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No Proof of Payment PDFs uploaded yet.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: pops.length,
                  itemBuilder: (context, index) {
                    final pop = pops[index];
                    final isPending = pop.status == 'pending';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.picture_as_pdf, color: Colors.red),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '@${pop.username} (${pop.accountType})',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      Text(
                                        '${pop.fileName} • ${(pop.pdfSizeBytes / 1024).toStringAsFixed(1)} KB',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Chip(
                                  label: Text(
                                    pop.status.toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Email: ${pop.email} • Uploaded: ${formatDateTime(pop.createdAt)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.open_in_new, size: 18),
                                  label: const Text('View / Share PDF'),
                                  onPressed: () =>
                                      openOrShareProofPdf(context, pop),
                                ),
                                if (isPending) ...[
                                  FilledButton.icon(
                                    icon: const Icon(Icons.check, size: 18),
                                    label: const Text('Approve (+30 Days)'),
                                    onPressed: () async {
                                      await service.approveProofAndActivate(pop);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '@${pop.username} activated for +30 days Paid Membership.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.red.shade700,
                                    ),
                                    onPressed: () async {
                                      await service.updateProofStatus(
                                        popId: pop.id,
                                        status: 'rejected',
                                        note: 'Rejected by Admin',
                                      );
                                    },
                                    child: const Text('Reject'),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
