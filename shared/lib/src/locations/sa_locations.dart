import 'dart:convert';

import 'package:flutter/services.dart';

import '../constants/app_constants.dart';

/// One province in the bundled dataset.
class SaProvince {
  const SaProvince({required this.name, required this.code, required this.cities});

  final String name;
  final String code; // e.g. GP, WC
  final List<SaCity> cities;

  factory SaProvince.fromJson(Map<String, dynamic> json) => SaProvince(
        name: json['name'] as String? ?? '',
        code: json['code'] as String? ?? '',
        cities: ((json['cities'] as List?) ?? [])
            .map((c) => SaCity.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

/// One city/town and its suburbs/areas (may be empty for small towns).
class SaCity {
  const SaCity({required this.name, this.suburbs = const []});

  final String name;
  final List<String> suburbs;

  factory SaCity.fromJson(Map<String, dynamic> json) => SaCity(
        name: json['name'] as String? ?? '',
        suburbs: ((json['suburbs'] as List?) ?? [])
            .map((s) => s.toString())
            .where((s) => s.trim().isNotEmpty)
            .toList(),
      );
}

/// Parsed `south_africa_locations.json` — load once at app start and feed
/// the cascading province → city → suburb dropdowns from memory
/// (instant, works offline, no Firestore reads).
class SaLocationCatalog {
  SaLocationCatalog(this.provinces);

  factory SaLocationCatalog.fromJsonString(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return SaLocationCatalog(
      ((decoded['provinces'] as List?) ?? [])
          .map((p) => SaProvince.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }

  static Future<SaLocationCatalog> loadFromAsset([
    String assetPath = Assets.saLocations,
  ]) async {
    final source = await rootBundle.loadString(assetPath);
    return SaLocationCatalog.fromJsonString(source);
  }

  final List<SaProvince> provinces;

  List<String> get provinceNames => provinces.map((p) => p.name).toList();

  SaProvince? provinceByName(String name) {
    for (final p in provinces) {
      if (p.name == name) return p;
    }
    return null;
  }

  List<String> citiesFor(String provinceName) =>
      provinceByName(provinceName)?.cities.map((c) => c.name).toList() ?? const [];

  List<String> suburbsFor(String provinceName, String cityName) {
    final cities = provinceByName(provinceName)?.cities ?? const [];
    for (final c in cities) {
      if (c.name == cityName) return c.suburbs;
    }
    return const [];
  }
}
