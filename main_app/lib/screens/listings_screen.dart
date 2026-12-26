import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/listing_service.dart';
import '../data/local_store.dart';
import '../widgets/listing_card.dart';
import 'listing_detail_screen.dart';

/// Active, paid listings for one Province/City(/Suburb), with keyword
/// search over title, description and services.
class ListingsScreen extends StatefulWidget {
  const ListingsScreen({
    super.key,
    required this.store,
    required this.firebaseReady,
    required this.favoriteLocation,
    ListingService? listingService,
  }) : _listingService = listingService;

  final LocalStore store;
  final bool firebaseReady;
  final FavoriteLocation favoriteLocation;
  final ListingService? _listingService;

  @override
  State<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends State<ListingsScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(Listing listing) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return listing.title.toLowerCase().contains(q) ||
        listing.description.toLowerCase().contains(q) ||
        listing.services.any((s) => s.toLowerCase().contains(q)) ||
        listing.suburb.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.favoriteLocation;
    return Scaffold(
      appBar: AppBar(
        title: Text(loc.suburb.isEmpty ? loc.city : loc.suburb),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search keyword or service…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
        ),
      ),
      body: !widget.firebaseReady
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Firebase is not configured yet.\nRun `flutterfire configure` in main_app/ — see ../README.md.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListenableBuilder(
              listenable: widget.store.version,
              builder: (context, _) {
                final service = widget._listingService ?? ListingService();
                return StreamBuilder<List<Listing>>(
                  stream: service.watchPublicListings(
                    province: loc.province,
                    city: loc.city,
                    suburb: loc.suburb,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Could not load listings.\n${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    final all = snapshot.data ?? const <Listing>[];
                    final visible = all.where(_matches).toList();
                    if (visible.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            all.isEmpty
                                ? 'No active listings in ${loc.label} yet.'
                                : 'No listings match “$_query”.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final listing = visible[index];
                        final saved = widget.store.isInBlackBook(listing.id);
                        return ListingCard(
                          listing: listing,
                          saved: saved,
                          onToggleSaved: () => widget.store.toggleBlackBook(listing),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ListingDetailScreen(
                                listing: listing,
                                store: widget.store,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }
}
