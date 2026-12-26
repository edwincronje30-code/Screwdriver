import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

import '../data/local_store.dart';
import '../widgets/location_cascade.dart';
import 'advertiser_login_screen.dart';
import 'black_book_screen.dart';
import 'listings_screen.dart';

/// Home: Province -> City -> Suburb cascading selectors, favorite
/// locations, Black Book entry point, View Listings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.catalog,
    required this.store,
    required this.firebaseReady,
  });

  final SaLocationCatalog catalog;
  final LocalStore store;
  final bool firebaseReady;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _province;
  String? _city;
  String? _suburb;

  FavoriteLocation? get _selected {
    if (_province == null || _city == null) return null;
    return FavoriteLocation(
      province: _province!,
      city: _city!,
      suburb: _suburb ?? '',
    );
  }

  void _openListings(FavoriteLocation location) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ListingsScreen(
          store: widget.store,
          firebaseReady: widget.firebaseReady,
          favoriteLocation: location,
        ),
      ),
    );
  }

  void _viewListingsPressed() {
    final selected = _selected;
    if (selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a province and city/town first.')),
      );
      return;
    }
    _openListings(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SA Listings'),
        actions: [
          IconButton(
            tooltip: 'Advertiser Login',
            icon: const Icon(Icons.person_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AdvertiserLoginScreen(
                  firebaseReady: widget.firebaseReady,
                  catalog: widget.catalog,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.store.version,
        builder: (context, _) {
          final store = widget.store;
          final isFav = selected != null && store.isFavoriteLocation(selected);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Find products & services near you', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Pick your area, or jump straight to a saved location.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              LocationCascade(
                catalog: widget.catalog,
                province: _province,
                city: _city,
                suburb: _suburb,
                onProvinceChanged: (v) => setState(() => _province = v),
                onCityChanged: (v) => setState(() => _city = v),
                onSuburbChanged: (v) => setState(() => _suburb = v),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: Icon(isFav ? Icons.star : Icons.star_border),
                label: Text(
                  selected == null
                      ? 'Set as Favorite Location'
                      : isFav
                          ? 'Remove Favorite Location'
                          : 'Set as Favorite Location',
                ),
                onPressed: selected == null
                    ? null
                    : () => store.toggleFavoriteLocation(selected),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.list_alt),
                label: const Text('View Listings', style: TextStyle(fontSize: 17)),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: _viewListingsPressed,
              ),
              const SizedBox(height: 12),
              Card(
                color: Colors.black,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BlackBookScreen(store: store),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    child: Row(
                      children: [
                        const Icon(Icons.menu_book, color: Colors.white, size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Black Book',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                store.blackBook.isEmpty
                                    ? 'Your saved products & services'
                                    : '${store.blackBook.length} saved item(s)',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text('Favorite Locations', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (store.favoriteLocations.isEmpty)
                Text(
                  'No favorite locations yet. Select an area above and tap “Set as Favorite Location”.',
                  style: theme.textTheme.bodyMedium,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: store.favoriteLocations.map((fav) {
                    return InputChip(
                      avatar: const Icon(Icons.place_outlined, size: 18),
                      label: Text(fav.label),
                      deleteIcon: const Icon(Icons.close, size: 18),
                      onDeleted: () => store.removeFavoriteLocation(fav),
                      onPressed: () => _openListings(fav),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_outline),
                label: const Text('Advertiser Login'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdvertiserLoginScreen(
                      firebaseReady: widget.firebaseReady,
                      catalog: widget.catalog,
                    ),
                  ),
                ),
              ),
              if (!widget.firebaseReady) ...[
                const SizedBox(height: 20),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Firebase is not configured yet, so listings and advertiser login are disabled. '
                      'Run `flutterfire configure` in main_app/ — see ../README.md.',
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
