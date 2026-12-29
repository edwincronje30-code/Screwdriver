import 'package:flutter/material.dart';

import '../data/local_store.dart';
import '../widgets/listing_card.dart';
import '../widgets/support_footer.dart';
import 'listing_detail_screen.dart';

/// Black Book: locally saved listings (with offline snapshots),
/// tap to open detail, heart/× to remove.
class BlackBookScreen extends StatelessWidget {
  const BlackBookScreen({super.key, required this.store});

  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Black Book')),
      bottomNavigationBar: const GlobalSupportFooter(),
      body: ListenableBuilder(
        listenable: store.version,
        builder: (context, _) {
          if (store.blackBook.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Your Black Book is empty.\nTap the heart on any listing to save it here.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: store.blackBook.length,
            itemBuilder: (context, index) {
              final entry = store.blackBook[index];
              final listing = entry.listing;
              return ListingCard(
                listing: listing,
                saved: true,
                onToggleSaved: () => store.toggleBlackBook(listing),
                onRemove: () => store.removeFromBlackBook(listing.id),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ListingDetailScreen(
                      listing: listing,
                      store: store,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
