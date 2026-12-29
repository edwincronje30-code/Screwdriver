import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/advertiser_auth_service.dart';
import '../data/listing_service.dart';
import '../widgets/flashing_alert.dart';
import '../widgets/listing_image.dart';
import '../widgets/support_footer.dart';
import 'advertiser_login_screen.dart';
import 'listing_edit_screen.dart';
import 'members_screen.dart';

/// Advertiser dashboard:
/// - Subscription badge + paidUntil + Membership tier & image limit (6 / 20)
/// - Scam Flags section with flashing RED alert & "Review & Respond" dialog
///   (submitting sends flashing PURPLE alert to Admin app! — Requirements 18 & 19)
/// - Hidden "Greek" service block editor (visible here, in Admin app, and in
///   explicit "greek" searches only — Requirement 15)
/// - Manual "Non-Services" editor (Requirement 16)
/// - Listings management with Active/Inactive switch
class AdvertiserDashboardScreen extends StatefulWidget {
  const AdvertiserDashboardScreen({super.key, required this.catalog});

  final SaLocationCatalog catalog;

  @override
  State<AdvertiserDashboardScreen> createState() =>
      _AdvertiserDashboardScreenState();
}

class _AdvertiserDashboardScreenState extends State<AdvertiserDashboardScreen> {
  ({String label, Color color}) _statusBadge(Advertiser advertiser, DateTime now) {
    if (advertiser.subscriptionStatus == SubscriptionStatus.blocked) {
      return (label: 'Blocked', color: Colors.red);
    }
    if (!advertiser.isPaidActiveAt(now)) {
      return (label: 'Expired', color: Colors.orange.shade800);
    }
    final days = daysRemaining(advertiser.paidUntil, now);
    if (days <= 7) {
      return (label: 'Expiring Soon', color: Colors.amber.shade800);
    }
    return (label: 'Active (Paid)', color: Colors.green.shade700);
  }

  Future<void> _logout() async {
    await AdvertiserAuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            AdvertiserLoginScreen(firebaseReady: true, catalog: widget.catalog),
      ),
      (route) => false,
    );
  }

  Future<void> _editGreekAndNonServices(Advertiser advertiser) async {
    var greekEnabled = advertiser.greekEnabled;
    final greekController = TextEditingController(text: advertiser.greekDetails);
    final nonServiceController = TextEditingController();
    var nonServices = List<String>.of(advertiser.nonServices);

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Greek Block & Non-Services'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Greek Service Block (hidden from normal browsing; shown here, in Admin app, and when a user explicitly searches "greek").',
                  style: TextStyle(fontSize: 12),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable Greek Service Block'),
                  value: greekEnabled,
                  onChanged: (v) => setDialogState(() => greekEnabled = v),
                ),
                TextField(
                  controller: greekController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Greek block details',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Non-Services (items/services you do NOT offer)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: nonServiceController,
                        decoration: const InputDecoration(
                          labelText: 'Add non-service',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () {
                        final t = nonServiceController.text.trim();
                        if (t.isNotEmpty && !nonServices.contains(t)) {
                          setDialogState(() {
                            nonServices = [...nonServices, t];
                            nonServiceController.clear();
                          });
                        }
                      },
                      child: const Text('Add'),
                    ),
                  ],
                ),
                if (nonServices.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: nonServices
                        .map(
                          (item) => Chip(
                            label: Text(item),
                            onDeleted: () => setDialogState(
                              () => nonServices.remove(item),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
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
      ),
    );

    final greekDetails = greekController.text.trim();
    greekController.dispose();
    nonServiceController.dispose();
    if (save != true || !mounted) return;

    try {
      await AdvertiserAuthService().updateAdvertiserExtras(
        uid: advertiser.uid,
        greekEnabled: greekEnabled,
        greekDetails: greekDetails,
        nonServices: nonServices,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Greek block & Non-Services updated on your profile & listings.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update: $e')),
        );
      }
    }
  }

  Future<void> _respondToFlag(ScamFlag flag) async {
    final controller = TextEditingController(text: flag.advertiserResponse);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.rate_review_outlined, color: Color(AppPalette.scamPurpleAlert)),
            SizedBox(width: 8),
            Expanded(child: Text('Review & Respond to Scam Flag')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (flag.reason.isNotEmpty) ...[
              Text('Flag reason: "${flag.reason}"',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
            ],
            const Text(
              'Submitting your response sends a flashing purple alert notification to the Admin dashboard for review.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Your response / explanation',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(AppPalette.scamPurpleAlert),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Submit Review'),
          ),
        ],
      ),
    );
    final responseText = controller.text.trim();
    controller.dispose();
    if (confirmed != true || responseText.isEmpty || !mounted) return;

    try {
      await ListingService().respondToScamFlag(
        flagId: flag.id,
        response: responseText,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Response sent! Purple review alert sent to Admin.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit response: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AdvertiserAuthService();
    final listings = ListingService();
    final uid = auth.currentUser?.uid ?? '';
    final theme = Theme.of(context);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Advertiser Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Members & Payment',
            icon: const Icon(Icons.workspace_premium_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MembersScreen(
                  firebaseReady: true,
                  catalog: widget.catalog,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      bottomNavigationBar: const GlobalSupportFooter(),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New Listing'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ListingEditScreen(
              catalog: widget.catalog,
              advertiserUid: uid,
              listing: null,
            ),
          ),
        ),
      ),
      body: StreamBuilder<Advertiser?>(
        stream: auth.watchCurrentAdvertiser(),
        builder: (context, advSnap) {
          if (advSnap.connectionState == ConnectionState.waiting &&
              advSnap.data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (advSnap.hasError) {
            return Center(child: Text('Error: ${advSnap.error}'));
          }
          final advertiser = advSnap.data;
          if (advertiser == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'No advertiser profile found for this account.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _logout,
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              ),
            );
          }

          final badge = _statusBadge(advertiser, now);
          final daysLeft = daysRemaining(advertiser.paidUntil, now);
          final paid = advertiser.isPaidActiveAt(now);
          final maxImages = advertiser.maxImagesAt(now);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              // Flashing Scam Flag alerts for this advertiser (Requirements 18 & 19)
              StreamBuilder<List<ScamFlag>>(
                stream: listings.watchOwnScamFlags(uid),
                builder: (context, flagSnap) {
                  final flags = flagSnap.data ?? const <ScamFlag>[];
                  final openFlags = flags
                      .where((f) => f.status != ScamFlagStatus.resolved)
                      .toList();
                  if (openFlags.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final flag in openFlags)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FlashingAlertBanner(
                            color: flag.isFlashingPurple
                                ? const Color(AppPalette.scamPurpleAlert)
                                : const Color(AppPalette.scamRedAlert),
                            icon: flag.isFlashingPurple
                                ? Icons.mark_email_read_outlined
                                : Icons.report_problem,
                            title: flag.isFlashingPurple
                                ? 'REVIEW SENT — Awaiting Admin'
                                : 'POSSIBLE SCAM FLAG — Action Required',
                            subtitle: flag.reason.isNotEmpty
                                ? flag.reason
                                : 'Tap to review & respond to this flag.',
                            trailing: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.black26,
                              ),
                              onPressed: () => _respondToFlag(flag),
                              child: Text(flag.isFlashingPurple ? 'Edit' : 'Respond'),
                            ),
                            onTap: () => _respondToFlag(flag),
                          ),
                        ),
                    ],
                  );
                },
              ),

              // Account Status Card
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
                              advertiser.businessName,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          Chip(
                            avatar: Icon(
                              paid ? Icons.check_circle : Icons.warning_amber,
                              size: 18,
                              color: badge.color,
                            ),
                            label: Text(badge.label),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('@${advertiser.username} • ${advertiser.email}'),
                      const SizedBox(height: 6),
                      Text(
                        paid
                            ? 'Paid until ${formatDate(advertiser.paidUntil)} ($daysLeft day${daysLeft == 1 ? '' : 's'} remaining)'
                            : advertiser.subscriptionStatus ==
                                    SubscriptionStatus.blocked
                                ? 'This account is blocked. Contact support.'
                                : 'Free / Expired — upload Proof of Payment to activate Paid Membership.',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Image upload limit: $maxImages images per listing',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (!paid) ...[
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Upgrade / Upload Proof of Payment'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MembersScreen(
                                firebaseReady: true,
                                catalog: widget.catalog,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Hidden Greek Service Block & Non-Services Card (Requirements 15 & 16)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Greek Service Block & Non-Services',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Greek Block & Non-Services',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editGreekAndNonServices(advertiser),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        advertiser.greekEnabled ||
                                advertiser.greekDetails.trim().isNotEmpty
                            ? 'Greek Block: ENABLED (hidden from normal browse; shown in explicit "greek" searches & Admin)'
                            : 'Greek Block: Not enabled',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (advertiser.greekDetails.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(advertiser.greekDetails.trim()),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Non-Services: ${advertiser.nonServices.isEmpty ? "None added yet" : advertiser.nonServices.join(", ")}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('My Listings', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              StreamBuilder<List<Listing>>(
                stream: listings.watchOwnListings(uid),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting &&
                      !snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Center(child: Text('Error: ${snap.error}'));
                  }
                  final mine = snap.data ?? const <Listing>[];
                  if (mine.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'You have no listings yet.\nTap “New Listing” to create your first one.',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return Column(
                    children: mine.map((listing) {
                      return Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: listing.imageUrls.isEmpty
                                  ? const Icon(Icons.image_outlined)
                                  : SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: ListingImage(
                                        source: listing.imageUrls.first,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                            Icons.broken_image_outlined),
                                      ),
                                    ),
                              title: Text(listing.title),
                              subtitle: Text(
                                '${locationLabel(listing.province, listing.city, listing.suburb)} • '
                                '${listing.imageUrls.length}/$maxImages images',
                              ),
                              trailing: IconButton(
                                tooltip: 'Edit listing',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ListingEditScreen(
                                      catalog: widget.catalog,
                                      advertiserUid: uid,
                                      listing: listing,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SwitchListTile(
                              title: Text(
                                listing.isActive
                                    ? 'Active — visible to public'
                                    : 'Inactive — hidden from public',
                              ),
                              value: listing.isActive,
                              onChanged: (value) async {
                                try {
                                  await listings.setActive(listing.id, value);
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text('Could not update: $e')),
                                    );
                                  }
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
            ],
          );
        },
      ),
    );
  }
}
