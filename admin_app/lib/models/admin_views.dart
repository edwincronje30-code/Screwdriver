import 'package:shared/shared.dart';

/// Derived admin-facing subscription category.
enum AdminStatusCategory {
  activePaid,
  expiringSoon,
  expired,
  blocked;

  String get badgeLabel => switch (this) {
        AdminStatusCategory.activePaid => 'ACTIVE',
        AdminStatusCategory.expiringSoon => 'EXPIRING',
        AdminStatusCategory.expired => 'EXPIRED',
        AdminStatusCategory.blocked => 'BLOCKED',
      };

  /// Summary cards group expired + blocked together.
  bool get isExpiredOrBlocked =>
      this == AdminStatusCategory.expired || this == AdminStatusCategory.blocked;
}

/// Derived from the advertiser doc at a point in time ([now]):
/// blocked wins; otherwise paid+active with > 7 days left is Active,
/// paid+active with <= 7 days is Expiring Soon, everything else Expired.
AdminStatusCategory adminCategoryFor(Advertiser advertiser, DateTime now) {
  if (advertiser.subscriptionStatus == SubscriptionStatus.blocked) {
    return AdminStatusCategory.blocked;
  }
  if (!advertiser.isPaidActiveAt(now)) return AdminStatusCategory.expired;
  return advertiser.paidUntil.difference(now) <= const Duration(days: 7)
      ? AdminStatusCategory.expiringSoon
      : AdminStatusCategory.activePaid;
}

/// One row on the dashboard: advertiser + location/visibility summarised
/// from their listings (the advertiser doc itself has no location field).
class AdvertiserListItem {
  const AdvertiserListItem({
    required this.advertiser,
    required this.listingCount,
    required this.activeListingCount,
    this.primaryListing,
  });

  final Advertiser advertiser;
  final int listingCount;
  final int activeListingCount;

  /// Most recently updated listing — used for the card's location.
  final Listing? primaryListing;

  AdminStatusCategory categoryAt(DateTime now) =>
      adminCategoryFor(advertiser, now);

  bool get hasActiveListing => activeListingCount > 0;

  /// e.g. "Sandton, Johannesburg" — falls back to "No listings yet".
  String get locationLabel {
    final listing = primaryListing;
    if (listing == null) return 'No listings yet';
    final suburb = listing.suburb.trim();
    if (suburb.isNotEmpty) return '$suburb, ${listing.city}';
    return listing.city;
  }

  String get townForSearch {
    final listing = primaryListing;
    if (listing == null) return '';
    return '${listing.province} ${listing.city} ${listing.suburb}'.toLowerCase();
  }
}

/// One document in `advertisers/{uid}/payments`.
class PaymentRecord {
  const PaymentRecord({
    required this.id,
    this.amount,
    this.currency = 'ZAR',
    this.paidUntilAfter,
    this.daysAdded,
    this.createdAt,
    this.method,
    this.note,
  });

  final String id;
  final num? amount;
  final String currency;
  final DateTime? paidUntilAfter;
  final int? daysAdded;
  final DateTime? createdAt;
  final String? method;
  final String? note;

  factory PaymentRecord.fromMap(String id, Map<String, dynamic> map) {
    return PaymentRecord(
      id: id,
      amount: (map['amount'] as num?),
      currency: map['currency'] as String? ?? 'ZAR',
      paidUntilAfter: dateTimeFrom(map['paidUntilAfter']),
      daysAdded: (map['daysAdded'] as num?)?.toInt(),
      createdAt: dateTimeFrom(map['createdAt']),
      method: map['method'] as String?,
      note: map['note'] as String?,
    );
  }
}
