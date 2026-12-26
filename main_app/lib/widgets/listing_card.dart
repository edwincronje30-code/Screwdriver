import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../widgets/listing_image.dart';

/// Card for a listing in the public list and the Black Book.
/// Shows thumbnail, title, location and a Black Book heart toggle.
class ListingCard extends StatelessWidget {
  const ListingCard({
    super.key,
    required this.listing,
    required this.saved,
    required this.onToggleSaved,
    required this.onTap,
    this.onRemove,
  });

  final Listing listing;
  final bool saved;
  final VoidCallback onToggleSaved;
  final VoidCallback onTap;

  /// When set (Black Book), shows a remove (×) action instead of relying
  /// on the heart alone.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              height: 104,
              child: listing.imageUrls.isEmpty
                  ? Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.image_not_supported_outlined, size: 36),
                    )
                  : ListingImage(
                      source: listing.imageUrls.first,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image_outlined, size: 36),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            locationLabel(listing.province, listing.city, listing.suburb),
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (listing.services.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        listing.services.take(3).join(' • '),
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Column(
              children: [
                IconButton(
                  tooltip: saved ? 'Remove from Black Book' : 'Save to Black Book',
                  icon: Icon(
                    saved ? Icons.favorite : Icons.favorite_border,
                    color: saved ? theme.colorScheme.primary : null,
                  ),
                  onPressed: onToggleSaved,
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.close),
                    onPressed: onRemove,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
