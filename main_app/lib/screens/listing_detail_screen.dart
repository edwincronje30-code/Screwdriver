import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../core/format.dart';
import '../data/local_store.dart';
import '../widgets/listing_image.dart';
import 'photo_viewer_screen.dart';

/// Full listing: description, service chips, location, all 6 pictures
/// in a gallery (tap -> fullscreen pinch-zoom lightbox), Black Book toggle.
class ListingDetailScreen extends StatelessWidget {
  const ListingDetailScreen({
    super.key,
    required this.listing,
    required this.store,
  });

  final Listing listing;
  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(listing.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListenableBuilder(
        listenable: store.version,
        builder: (context, _) {
          final saved = store.isInBlackBook(listing.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (listing.imageUrls.isEmpty)
                Container(
                  height: 200,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: const Center(
                    child: Icon(Icons.image_not_supported_outlined, size: 56),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: listing.imageUrls.length,
                  itemBuilder: (context, index) {
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PhotoViewerScreen(
                            imageUrls: listing.imageUrls,
                            initialIndex: index,
                          ),
                        ),
                      ),
                      child: ListingImage(
                        source: listing.imageUrls[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 16),
              Text(listing.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      locationLabel(listing.province, listing.city, listing.suburb),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
                label: Text(saved ? 'Saved to Black Book' : 'Save to Black Book'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => store.toggleBlackBook(listing),
              ),
              const SizedBox(height: 24),
              Text('Description', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                listing.description.isEmpty ? 'No description provided.' : listing.description,
              ),
              if (listing.services.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Services', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: listing.services
                      .map((s) => Chip(
                            avatar: const Icon(Icons.check, size: 16),
                            label: Text(s),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Updated ${formatDate(listing.updatedAt)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}
