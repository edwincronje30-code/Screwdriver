import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/advertiser_auth_service.dart';
import '../data/listing_service.dart';
import '../widgets/listing_image.dart';
import 'advertiser_login_screen.dart';
import 'listing_edit_screen.dart';

/// Advertiser dashboard: subscription badge + paidUntil, per-listing
/// Active/Inactive switch (updates Firestore immediately), edit/add.
class AdvertiserDashboardScreen extends StatelessWidget {
  const AdvertiserDashboardScreen({super.key, required this.catalog});

  final SaLocationCatalog catalog;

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
    return (label: 'Active', color: Colors.green.shade700);
  }

  Future<void> _logout(BuildContext context) async {
    await AdvertiserAuthService().signOut();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            AdvertiserLoginScreen(firebaseReady: true, catalog: catalog),
      ),
      (route) => false,
    );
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
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => _logout(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New Listing'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ListingEditScreen(
              catalog: catalog,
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
                      'No advertiser profile found for this account.\n'
                      'Ask the admin to complete your account setup.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => _logout(context),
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

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Card(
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
                                  ? 'This account is blocked. Contact the admin.'
                                  : 'Subscription expired on ${formatDate(advertiser.paidUntil)}. Renew to make your listings visible again.',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('My Listings', style: theme.textTheme.titleMedium),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: StreamBuilder<List<Listing>>(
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
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'You have no listings yet.\nTap “New Listing” to create your first one.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      itemCount: mine.length,
                      itemBuilder: (context, index) {
                        final listing = mine[index];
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
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(Icons.broken_image_outlined),
                                        ),
                                      ),
                                title: Text(listing.title),
                                subtitle: Text(
                                  locationLabel(
                                      listing.province, listing.city, listing.suburb),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Edit listing',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () =>
                                      Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ListingEditScreen(
                                        catalog: catalog,
                                        advertiserUid: uid,
                                        listing: listing,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SwitchListTile(
                                title: Text(
                                  listing.isActive ? 'Active — visible to public' : 'Inactive — hidden from public',
                                ),
                                value: listing.isActive,
                                onChanged: (value) async {
                                  try {
                                    await listings.setActive(listing.id, value);
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Could not update: $e')),
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
