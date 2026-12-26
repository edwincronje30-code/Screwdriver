import 'package:flutter/material.dart';
import 'package:shared/shared.dart';

/// Three stacked cascading dropdowns: Province -> City/Town -> Suburb.
/// Changing the province resets city+suburb; changing the city resets
/// suburb. Both callbacks fire so the parent keeps one state.
class LocationCascade extends StatelessWidget {
  const LocationCascade({
    super.key,
    required this.catalog,
    required this.province,
    required this.city,
    required this.suburb,
    required this.onProvinceChanged,
    required this.onCityChanged,
    required this.onSuburbChanged,
    this.suburbOptional = true,
  });

  final SaLocationCatalog catalog;
  final String? province;
  final String? city;
  final String? suburb; // null/'' = whole city/town (when optional)
  final ValueChanged<String?> onProvinceChanged;
  final ValueChanged<String?> onCityChanged;
  final ValueChanged<String?> onSuburbChanged;
  final bool suburbOptional;

  @override
  Widget build(BuildContext context) {
    final cities = province == null ? const <String>[] : catalog.citiesFor(province!);
    final suburbs = (province == null || city == null)
        ? const <String>[]
        : catalog.suburbsFor(province!, city!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          value: province,
          decoration: const InputDecoration(
            labelText: 'Province',
            prefixIcon: Icon(Icons.map_outlined),
            border: OutlineInputBorder(),
          ),
          hint: const Text('Select province'),
          items: catalog.provinceNames
              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
              .toList(),
          onChanged: (value) {
            onProvinceChanged(value);
            onCityChanged(null);
            onSuburbChanged(null);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: city,
          decoration: const InputDecoration(
            labelText: 'City / Town',
            prefixIcon: Icon(Icons.location_city_outlined),
            border: OutlineInputBorder(),
          ),
          hint: Text(province == null ? 'Select a province first' : 'Select city / town'),
          items: cities
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: province == null
              ? null
              : (value) {
                  onCityChanged(value);
                  onSuburbChanged(null);
                },
        ),
        const SizedBox(height: 12),
        if (suburbs.isEmpty && city != null)
          const InputDecorator(
            decoration: InputDecoration(
              labelText: 'Suburb',
              prefixIcon: Icon(Icons.pin_drop_outlined),
              border: OutlineInputBorder(),
            ),
            child: Text('No suburbs listed for this town — whole town applies'),
          )
        else
          DropdownButtonFormField<String?>(
            value: suburb,
            decoration: InputDecoration(
              labelText: suburbOptional ? 'Suburb (optional)' : 'Suburb',
              prefixIcon: const Icon(Icons.pin_drop_outlined),
              border: const OutlineInputBorder(),
            ),
            hint: Text(city == null ? 'Select a city first' : 'Select suburb'),
            items: [
              if (suburbOptional)
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Whole city / town'),
                ),
              ...suburbs.map(
                (s) => DropdownMenuItem<String?>(value: s, child: Text(s)),
              ),
            ],
            onChanged: city == null ? null : onSuburbChanged,
          ),
      ],
    );
  }
}
