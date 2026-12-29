import '../constants/app_constants.dart';
import 'advertiser.dart';

/// Mirrors the `listings/{id}` Firestore document.
///
/// [advertiserSubscriptionStatus] / [advertiserPaidUntil] are denormalised
/// copies maintained by the admin app and verified against the live
/// advertiser/member doc on writes.
///
/// Content moderation is disabled (Requirement 20): all user-submitted
/// wording and images are accepted without word filtering or censorship.
class Listing {
  const Listing({
    required this.id,
    required this.advertiserUid,
    required this.title,
    required this.description,
    this.services = const [],
    this.nonServices = const [],
    this.greekEnabled = false,
    this.greekDetails = '',
    required this.province,
    required this.city,
    this.suburb = '',
    this.imageUrls = const [],
    required this.isActive,
    required this.updatedAt,
    this.advertiserSubscriptionStatus,
    this.advertiserPaidUntil,
    this.ownerAccountType = 'advertiser',
    this.advertiserUsername = '',
    this.advertiserBusinessName = '',
  });

  final String id; // document id; not stored in the body
  final String advertiserUid;
  final String title;
  final String description;
  final List<String> services;

  /// Items or services the advertiser explicitly does NOT offer.
  final List<String> nonServices;

  /// Hidden "Greek" service block — hidden from normal browsing and standard
  /// listing views; displayed only in advertiser dashboard, admin app, and
  /// when a user explicitly searches for "greek".
  final bool greekEnabled;
  final String greekDetails;

  final String province;
  final String city;
  final String suburb;
  final List<String> imageUrls; // max 6 (free) or 20 (paid)
  final bool isActive; // advertiser-controlled switch
  final DateTime updatedAt;
  final String? advertiserSubscriptionStatus; // admin-synced
  final DateTime? advertiserPaidUntil; // admin-synced
  final String ownerAccountType; // 'advertiser' or 'member'
  final String advertiserUsername;
  final String advertiserBusinessName;

  bool get hasGreekBlock =>
      greekEnabled || greekDetails.trim().isNotEmpty;

  /// The full public-visibility rule, applied in app queries:
  /// listing active AND advertiser active AND paidUntil in the future.
  bool isPubliclyVisible(Advertiser advertiser, DateTime now) =>
      isActive && advertiser.uid == advertiserUid && advertiser.isPaidActiveAt(now);

  /// Returns technical validation errors only (no word filtering/censorship).
  List<String> validate({int maxImages = ListingLimits.maxFreeImages}) {
    final errors = <String>[];
    if (title.trim().isEmpty) errors.add('Title is required.');
    if (title.length > ListingLimits.maxTitleLength) {
      errors.add('Title is too long (max ${ListingLimits.maxTitleLength}).');
    }
    if (description.length > ListingLimits.maxDescriptionLength) {
      errors.add(
          'Description is too long (max ${ListingLimits.maxDescriptionLength}).');
    }
    if (services.length > ListingLimits.maxServices) {
      errors.add('Too many services/tags (max ${ListingLimits.maxServices}).');
    }
    if (nonServices.length > ListingLimits.maxNonServices) {
      errors.add('Too many non-services (max ${ListingLimits.maxNonServices}).');
    }
    if (imageUrls.length > maxImages) {
      errors.add('Too many images (max $maxImages).');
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
      nonServices: strings(map['nonServices']),
      greekEnabled: map['greekEnabled'] == true,
      greekDetails: map['greekDetails'] as String? ?? '',
      province: map['province'] as String? ?? '',
      city: map['city'] as String? ?? '',
      suburb: map['suburb'] as String? ?? '',
      imageUrls: strings(map['imageUrls']),
      isActive: map['isActive'] == true,
      updatedAt: dateTimeFrom(map['updatedAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      advertiserSubscriptionStatus:
          map['advertiserSubscriptionStatus'] as String?,
      advertiserPaidUntil: dateTimeFrom(map['advertiserPaidUntil']),
      ownerAccountType: map['ownerAccountType'] as String? ?? 'advertiser',
      advertiserUsername: map['advertiserUsername'] as String? ?? '',
      advertiserBusinessName: map['advertiserBusinessName'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'advertiserUid': advertiserUid,
        'title': title,
        'description': description,
        'services': services,
        'nonServices': nonServices,
        'greekEnabled': greekEnabled,
        'greekDetails': greekDetails,
        'province': province,
        'city': city,
        'suburb': suburb,
        'imageUrls': imageUrls,
        'isActive': isActive,
        'updatedAt': updatedAt,
        'ownerAccountType': ownerAccountType,
        'advertiserUsername': advertiserUsername,
        'advertiserBusinessName': advertiserBusinessName,
        if (advertiserSubscriptionStatus != null)
          'advertiserSubscriptionStatus': advertiserSubscriptionStatus,
        if (advertiserPaidUntil != null)
          'advertiserPaidUntil': advertiserPaidUntil,
      };

  Listing copyWith({
    String? title,
    String? description,
    List<String>? services,
    List<String>? nonServices,
    bool? greekEnabled,
    String? greekDetails,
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
        nonServices: nonServices ?? this.nonServices,
        greekEnabled: greekEnabled ?? this.greekEnabled,
        greekDetails: greekDetails ?? this.greekDetails,
        province: province ?? this.province,
        city: city ?? this.city,
        suburb: suburb ?? this.suburb,
        imageUrls: imageUrls ?? this.imageUrls,
        isActive: isActive ?? this.isActive,
        updatedAt: updatedAt ?? this.updatedAt,
        advertiserSubscriptionStatus: advertiserSubscriptionStatus,
        advertiserPaidUntil: advertiserPaidUntil,
        ownerAccountType: ownerAccountType,
        advertiserUsername: advertiserUsername,
        advertiserBusinessName: advertiserBusinessName,
      );
}
