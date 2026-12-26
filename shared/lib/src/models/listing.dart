import '../constants/app_constants.dart';
import 'advertiser.dart';

/// Mirrors the `listings/{id}` Firestore document.
///
/// [advertiserSubscriptionStatus] / [advertiserPaidUntil] are denormalised
/// copies maintained by a Cloud Function (or Admin SDK) from the owning
/// advertiser. Clients must never write them — firestore.rules enforces
/// this. They exist so public *list* queries are provable by the rules
/// engine (cross-document get() cannot be proven for query results).
class Listing {
  const Listing({
    required this.id,
    required this.advertiserUid,
    required this.title,
    required this.description,
    this.services = const [],
    required this.province,
    required this.city,
    this.suburb = '',
    this.imageUrls = const [],
    required this.isActive,
    required this.updatedAt,
    this.advertiserSubscriptionStatus,
    this.advertiserPaidUntil,
  });

  final String id; // document id; not stored in the body
  final String advertiserUid;
  final String title;
  final String description;
  final List<String> services;
  final String province;
  final String city;
  final String suburb;
  final List<String> imageUrls; // max ListingLimits.maxImages
  final bool isActive; // advertiser-controlled switch
  final DateTime updatedAt;
  final String? advertiserSubscriptionStatus; // server-maintained
  final DateTime? advertiserPaidUntil; // server-maintained

  /// The full public-visibility rule, applied in app queries:
  /// listing active AND advertiser active AND paidUntil in the future.
  bool isPubliclyVisible(Advertiser advertiser, DateTime now) =>
      isActive && advertiser.uid == advertiserUid && advertiser.isPaidActiveAt(now);

  /// Returns human-readable validation errors (empty = valid).
  List<String> validate() {
    final errors = <String>[];
    if (title.trim().isEmpty) errors.add('Title is required.');
    if (title.length > ListingLimits.maxTitleLength) {
      errors.add('Title is too long (max ${ListingLimits.maxTitleLength}).');
    }
    if (description.length > ListingLimits.maxDescriptionLength) {
      errors.add('Description is too long (max ${ListingLimits.maxDescriptionLength}).');
    }
    if (services.length > ListingLimits.maxServices) {
      errors.add('Too many services/tags (max ${ListingLimits.maxServices}).');
    }
    if (imageUrls.length > ListingLimits.maxImages) {
      errors.add('Too many images (max ${ListingLimits.maxImages}).');
    }
    if (province.trim().isEmpty) errors.add('Province is required.');
    if (city.trim().isEmpty) errors.add('City/town is required.');
    return errors;
  }

  factory Listing.fromMap(String id, Map<String, dynamic> map) {
    List<String> strings(dynamic v) =>
        v is List ? v.map((e) => e.toString()).toList() : const [];
    return Listing(
      id: id,
      advertiserUid: map['advertiserUid'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      services: strings(map['services']),
      province: map['province'] as String? ?? '',
      city: map['city'] as String? ?? '',
      suburb: map['suburb'] as String? ?? '',
      imageUrls: strings(map['imageUrls']),
      isActive: map['isActive'] == true,
      updatedAt: dateTimeFrom(map['updatedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      advertiserSubscriptionStatus: map['advertiserSubscriptionStatus'] as String?,
      advertiserPaidUntil: dateTimeFrom(map['advertiserPaidUntil']),
    );
  }

  Map<String, dynamic> toMap() => {
        'advertiserUid': advertiserUid,
        'title': title,
        'description': description,
        'services': services,
        'province': province,
        'city': city,
        'suburb': suburb,
        'imageUrls': imageUrls,
        'isActive': isActive,
        'updatedAt': updatedAt,
        if (advertiserSubscriptionStatus != null)
          'advertiserSubscriptionStatus': advertiserSubscriptionStatus,
        if (advertiserPaidUntil != null)
          'advertiserPaidUntil': advertiserPaidUntil,
      };

  Listing copyWith({
    String? title,
    String? description,
    List<String>? services,
    String? province,
    String? city,
    String? suburb,
    List<String>? imageUrls,
    bool? isActive,
    DateTime? updatedAt,
  }) =>
      Listing(
        id: id,
        advertiserUid: advertiserUid,
        title: title ?? this.title,
        description: description ?? this.description,
        services: services ?? this.services,
        province: province ?? this.province,
        city: city ?? this.city,
        suburb: suburb ?? this.suburb,
        imageUrls: imageUrls ?? this.imageUrls,
        isActive: isActive ?? this.isActive,
        updatedAt: updatedAt ?? this.updatedAt,
        advertiserSubscriptionStatus: advertiserSubscriptionStatus,
        advertiserPaidUntil: advertiserPaidUntil,
      );
}
