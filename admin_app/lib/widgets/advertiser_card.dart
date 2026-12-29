import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../models/admin_views.dart';
import 'flashing_alert.dart';

Color categoryColor(BuildContext context, AdminStatusCategory category) {
  return switch (category) {
    AdminStatusCategory.activePaid => Colors.green.shade700,
    AdminStatusCategory.expiringSoon => Colors.amber.shade800,
    AdminStatusCategory.expired => Colors.orange.shade800,
    AdminStatusCategory.blocked => Colors.red.shade700,
  };
}

/// Dashboard card: business + username, location, listing visibility,
/// subscription badge, exact countdown, plus flashing RED/PURPLE scam alerts.
class AdvertiserCard extends StatelessWidget {
  const AdvertiserCard({
    super.key,
    required this.item,
    required this.onTap,
    this.hasRedScamFlag = false,
    this.hasPurpleScamResponse = false,
  });

  final AdvertiserListItem item;
  final VoidCallback onTap;
  final bool hasRedScamFlag;
  final bool hasPurpleScamResponse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final advertiser = item.advertiser;
    final now = DateTime.now();
    final category = item.categoryAt(now);
    final color = categoryColor(context, category);
    final visibility = item.hasActiveListing
        ? 'Advertiser set: Active'
        : 'Advertiser set: Inactive';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasRedScamFlag || hasPurpleScamResponse) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (hasRedScamFlag)
                      const FlashingAlertBanner(
                        compact: true,
                        color: Color(AppPalette.scamRedAlert),
                        icon: Icons.report_problem,
                        title: 'SCAM FLAG',
                      ),
                    if (hasPurpleScamResponse)
                      const FlashingAlertBanner(
                        compact: true,
                        color: Color(AppPalette.scamPurpleAlert),
                        icon: Icons.rate_review,
                        title: 'RESPONSE REVIEW',
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          advertiser.businessName,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '@${advertiser.username} • ${advertiser.email}',
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(
                      category.badgeLabel,
                      style: TextStyle(color: color, fontWeight: FontWeight.w700),
                    ),
                    avatar: Icon(
                      category == AdminStatusCategory.activePaid
                          ? Icons.check_circle
                          : Icons.warning_amber,
                      size: 18,
                      color: color,
                    ),
                    side: BorderSide(color: color),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.locationLabel,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Icon(
                    item.hasActiveListing
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 17,
                    color: item.hasActiveListing ? null : theme.colorScheme.error,
                  ),
                  const SizedBox(width: 6),
                  Text(
                      '$visibility (${item.activeListingCount}/${item.listingCount} listings live)'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${countdownUntil(advertiser.paidUntil, now)}'
                      '  •  paid until ${formatDate(advertiser.paidUntil)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
