import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared/shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class _Keys {
  static const favoriteLocations = 'favorite_locations_v1';
  static const blackBook = 'black_book_v1';
  static const ageGateAccepted = 'age_gate_accepted_v3';
}

/// A saved Province/City/Suburb combination (suburb may be empty =
/// whole city/town).
class FavoriteLocation {
  const FavoriteLocation({
    required this.province,
    required this.city,
    this.suburb = '',
  });

  final String province;
  final String city;
  final String suburb;

  String get key => '$province|$city|$suburb';

  String get label =>
      suburb.isEmpty ? '$city, $province' : '$suburb, $city • $province';

  Map<String, dynamic> toJson() =>
      {'province': province, 'city': city, 'suburb': suburb};

  factory FavoriteLocation.fromJson(Map<String, dynamic> json) =>
      FavoriteLocation(
        province: json['province'] as String? ?? '',
        city: json['city'] as String? ?? '',
        suburb: json['suburb'] as String? ?? '',
      );

  @override
  bool operator ==(Object other) =>
      other is FavoriteLocation && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// A Black Book entry: a self-contained snapshot of a listing, so the
/// Black Book still works offline / if the listing later goes inactive.
class BlackBookEntry {
  const BlackBookEntry({required this.listing});

  final Listing listing;

  Map<String, dynamic> toJson() => {
        'id': listing.id,
        'advertiserUid': listing.advertiserUid,
        'title': listing.title,
        'description': listing.description,
        'services': listing.services,
        'nonServices': listing.nonServices,
        'province': listing.province,
        'city': listing.city,
        'suburb': listing.suburb,
        'imageUrls': listing.imageUrls,
        'isActive': listing.isActive,
        'updatedAt': listing.updatedAt.toIso8601String(),
        'ownerAccountType': listing.ownerAccountType,
        'advertiserUsername': listing.advertiserUsername,
        'advertiserBusinessName': listing.advertiserBusinessName,
      };

  factory BlackBookEntry.fromJson(Map<String, dynamic> json) =>
      BlackBookEntry(
        listing: Listing.fromMap(
          json['id'] as String? ?? '',
          json.cast<String, dynamic>(),
        ),
      );
}

/// Local persistence (SharedPreferences): favorite locations, Black Book,
/// and 18+ age gate consent flag.
class LocalStore {
  LocalStore._(this._prefs);

  final SharedPreferences _prefs;

  final ValueNotifier<int> version = ValueNotifier<int>(0);
  final List<FavoriteLocation> favoriteLocations = [];
  final List<BlackBookEntry> blackBook = [];
  bool _ageGateAccepted = false;

  bool get ageGateAccepted => _ageGateAccepted;

  static Future<LocalStore> create() async {
    final store = LocalStore._(await SharedPreferences.getInstance());
    store._load();
    return store;
  }

  void _load() {
    _ageGateAccepted = _prefs.getBool(_Keys.ageGateAccepted) ?? false;

    favoriteLocations.clear();
    for (final raw in _prefs.getStringList(_Keys.favoriteLocations) ?? []) {
      try {
        favoriteLocations.add(
            FavoriteLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Skip corrupt entry.
      }
    }
    blackBook.clear();
    for (final raw in _prefs.getStringList(_Keys.blackBook) ?? []) {
      try {
        blackBook.add(
            BlackBookEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Skip corrupt entry.
      }
    }
  }

  void _persist() {
    _prefs.setStringList(
      _Keys.favoriteLocations,
      favoriteLocations.map((f) => jsonEncode(f.toJson())).toList(),
    );
    _prefs.setStringList(
      _Keys.blackBook,
      blackBook.map((b) => jsonEncode(b.toJson())).toList(),
    );
    version.value++;
  }

  Future<void> acceptAgeGate() async {
    _ageGateAccepted = true;
    await _prefs.setBool(_Keys.ageGateAccepted, true);
    version.value++;
  }

  // ---- Favorite locations ----
  bool isFavoriteLocation(FavoriteLocation location) =>
      favoriteLocations.contains(location);

  Future<void> toggleFavoriteLocation(FavoriteLocation location) async {
    if (favoriteLocations.contains(location)) {
      favoriteLocations.remove(location);
    } else {
      favoriteLocations.insert(0, location);
    }
    _persist();
  }

  Future<void> removeFavoriteLocation(FavoriteLocation location) async {
    favoriteLocations.remove(location);
    _persist();
  }

  // ---- Black Book ----
  bool isInBlackBook(String listingId) =>
      blackBook.any((b) => b.listing.id == listingId);

  Future<void> toggleBlackBook(Listing listing) async {
    final index = blackBook.indexWhere((b) => b.listing.id == listing.id);
    if (index >= 0) {
      blackBook.removeAt(index);
    } else {
      blackBook.insert(0, BlackBookEntry(listing: listing));
    }
    _persist();
  }

  Future<void> removeFromBlackBook(String listingId) async {
    blackBook.removeWhere((b) => b.listing.id == listingId);
    _persist();
  }
}
