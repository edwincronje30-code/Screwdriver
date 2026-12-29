import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/admin_advertiser_service.dart';
import '../data/admin_auth_service.dart';
import '../models/admin_views.dart';
import '../widgets/advertiser_card.dart';
import '../widgets/flashing_alert.dart';
import 'add_advertiser_screen.dart';
import 'admin_alerts_screen.dart';
import 'admin_login_screen.dart';
import 'admin_members_screen.dart';
import 'advertiser_detail_screen.dart';

enum _Filter { all, active, expiringSoon, expiredBlocked }

/// Admin Dashboard with navigation for:
/// - Advertisers (with flashing RED/PURPLE scam alerts!)
/// - Members (Requirement 13: "Members" button in Admin app navigation)
/// - Alerts & Support (Scam Flags, Problem Reports, EFT Payment Details)
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _searchController = TextEditingController();
  _Filter _filter = _Filter.all;
  String _query = '';
  int _navIndex = 0; // 0 = Advertisers, 1 = Members, 2 = Alerts & Support

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(AdvertiserListItem item, DateTime now) {
    final category = item.categoryAt(now);
    return switch (_filter) {
      _Filter.all => true,
      _Filter.active => category == AdminStatusCategory.activePaid,
      _Filter.expiringSoon => category == AdminStatusCategory.expiringSoon,
      _Filter.expiredBlocked => category.isExpiredOrBlocked,
    };
  }

  bool _matchesSearch(AdvertiserListItem item) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    final a = item.advertiser;
    return a.username.toLowerCase().contains(q) ||
        a.businessName.toLowerCase().contains(q) ||
        a.email.toLowerCase().contains(q) ||
        item.townForSearch.contains(q);
  }

  Future<void> _logout() async {
    await AdminAuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const AdminLoginScreen(firebaseReady: true),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = AdminAdvertiserService();

    return StreamBuilder<List<ScamFlag>>(
      stream: service.watchAllScamFlags(),
      builder: (context, flagSnap) {
        final flags = flagSnap.data ?? const <ScamFlag>[];
        final redAdvUids = flags
            .where((f) => f.isFlashingRed)
            .map((f) => f.advertiserUid)
            .toSet();
        final purpleAdvUids = flags
            .where((f) => f.isFlashingPurple)
            .map((f) => f.advertiserUid)
            .toSet();
        final activeAlertCount = redAdvUids.length + purpleAdvUids.length;

        return Scaffold(
          appBar: AppBar(
            title: Text(switch (_navIndex) {
              0 => 'Admin — Advertisers',
              1 => 'Admin — Members',
              _ => 'Admin — Alerts & Support',
            }),
            actions: [
              // Explicit "Members" button in top navigation (Requirement 13).
              TextButton.icon(
                icon: const Icon(Icons.groups_outlined, size: 18),
                label: const Text('Members'),
                onPressed: () => setState(() => _navIndex = 1),
              ),
              IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _navIndex,
            onDestinationSelected: (i) => setState(() => _navIndex = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront),
                label: 'Advertisers',
              ),
              const NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups),
                label: 'Members',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: activeAlertCount > 0,
                  label: Text('$activeAlertCount'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: activeAlertCount > 0,
                  label: Text('$activeAlertCount'),
                  child: const Icon(Icons.notifications),
                ),
                label: 'Alerts',
              ),
            ],
          ),
          floatingActionButton: _navIndex == 0
              ? FloatingActionButton.extended(
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Add Advertiser'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AddAdvertiserScreen(),
                    ),
                  ),
                )
              : null,
          body: switch (_navIndex) {
            1 => const AdminMembersScreen(),
            2 => const AdminAlertsScreen(),
            _ => _buildAdvertisersTab(
                context,
                service,
                redAdvUids,
                purpleAdvUids,
              ),
          },
        );
      },
    );
  }

  Widget _buildAdvertisersTab(
    BuildContext context,
    AdminAdvertiserService service,
    Set<String> redAdvUids,
    Set<String> purpleAdvUids,
  ) {
    final theme = Theme.of(context);
    return StreamBuilder<List<AdvertiserListItem>>(
      stream: service.watchAdvertiserItems(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error: ${snapshot.error}', textAlign: TextAlign.center),
            ),
          );
        }
        final items = snapshot.data ?? const <AdvertiserListItem>[];
        final now = DateTime.now();
        final total = items.length;
        final activeCount = items
            .where((i) => i.categoryAt(now) == AdminStatusCategory.activePaid)
            .length;
        final expiringCount = items
            .where((i) => i.categoryAt(now) == AdminStatusCategory.expiringSoon)
            .length;
        final expiredBlockedCount = items
            .where((i) => i.categoryAt(now).isExpiredOrBlocked)
            .length;

        final visible = items
            .where((i) => _matchesFilter(i, now) && _matchesSearch(i))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Flashing RED & PURPLE global banners
            if (redAdvUids.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: FlashingAlertBanner(
                  color: const Color(AppPalette.scamRedAlert),
                  icon: Icons.report_problem,
                  title:
                      '${redAdvUids.length} POSSIBLE SCAM FLAG${redAdvUids.length == 1 ? "" : "S"} ACTIVE',
                  subtitle: 'Tap to review in Alerts',
                  onTap: () => setState(() => _navIndex = 2),
                ),
              ),
            if (purpleAdvUids.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: FlashingAlertBanner(
                  color: const Color(AppPalette.scamPurpleAlert),
                  icon: Icons.rate_review,
                  title:
                      '${purpleAdvUids.length} SCAM REVIEW RESPONSE${purpleAdvUids.length == 1 ? "" : "S"} RECEIVED',
                  subtitle: 'Tap to inspect advertiser response',
                  onTap: () => setState(() => _navIndex = 2),
                ),
              ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  _SummaryCard(
                    label: 'Total\nAdvertisers',
                    value: total,
                    icon: Icons.people_outline,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  _SummaryCard(
                    label: 'Active\nPaid',
                    value: activeCount,
                    icon: Icons.check_circle_outline,
                    color: Colors.green.shade700,
                  ),
                  const SizedBox(width: 10),
                  _SummaryCard(
                    label: 'Expiring ≤7 Days',
                    value: expiringCount,
                    icon: Icons.schedule,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 10),
                  _SummaryCard(
                    label: 'Expired /\nBlocked',
                    value: expiredBlockedCount,
                    icon: Icons.block,
                    color: Colors.red.shade700,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Search username, business, or town…',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All ($total)',
                    selected: _filter == _Filter.all,
                    onSelected: () => setState(() => _filter = _Filter.all),
                  ),
                  _FilterChip(
                    label: 'Active ($activeCount)',
                    selected: _filter == _Filter.active,
                    onSelected: () => setState(() => _filter = _Filter.active),
                  ),
                  _FilterChip(
                    label: 'Expiring Soon ($expiringCount)',
                    selected: _filter == _Filter.expiringSoon,
                    onSelected: () =>
                        setState(() => _filter = _Filter.expiringSoon),
                  ),
                  _FilterChip(
                    label: 'Expired / Blocked ($expiredBlockedCount)',
                    selected: _filter == _Filter.expiredBlocked,
                    onSelected: () =>
                        setState(() => _filter = _Filter.expiredBlocked),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          items.isEmpty
                              ? 'No advertisers yet.\nTap “Add Advertiser” to create the first one.'
                              : 'No advertisers match this filter/search.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final item = visible[index];
                        final uid = item.advertiser.uid;
                        return AdvertiserCard(
                          item: item,
                          hasRedScamFlag: redAdvUids.contains(uid),
                          hasPurpleScamResponse: purpleAdvUids.contains(uid),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AdvertiserDetailScreen(
                                advertiser: item.advertiser,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                '$value',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.labelSmall,
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}
