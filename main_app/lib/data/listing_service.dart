import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared/shared.dart';

/// Firestore access for listings.
///
/// Public list queries include every filter the security rules need to
/// *prove* visibility, so `firestore.rules` (`publicVisibleDenorm`) can
/// approve the query:
///   isActive == true
///   advertiserSubscriptionStatus == 'active'   (denormalised, server-set)
///   advertiserPaidUntil > now                  (denormalised, server-set)
///   + province / city / suburb equality filters
/// Results are sorted client-side by updatedAt (an inequality filter on
/// advertiserPaidUntil cannot be combined with a server orderBy on a
/// different field).
class ListingService {
  ListingService([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _db.collection(Collections.listings);

  Stream<List<Listing>> watchPublicListings({
    required String province,
    required String city,
    String suburb = '',
  }) {
    Query<Map<String, dynamic>> query = _listings
        .where('isActive', isEqualTo: true)
        .where('advertiserSubscriptionStatus', isEqualTo: 'active')
        .where('advertiserPaidUntil',
            isGreaterThan: Timestamp.fromDate(DateTime.now()))
        .where('province', isEqualTo: province)
        .where('city', isEqualTo: city);
    if (suburb.isNotEmpty) {
      query = query.where('suburb', isEqualTo: suburb);
    }
    return query.snapshots().map((snap) {
      final now = DateTime.now();
      final results = snap.docs
          .map((d) => Listing.fromMap(d.id, d.data()))
          .where((l) =>
              l.isActive &&
              l.advertiserSubscriptionStatus == 'active' &&
              l.advertiserPaidUntil != null &&
              l.advertiserPaidUntil!.isAfter(now))
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return results;
    });
  }

  /// The advertiser's own listings (any status). The
  /// `advertiserUid == uid` filter is what makes this provable in rules.
  Stream<List<Listing>> watchOwnListings(String uid) {
    return _listings
        .where('advertiserUid', isEqualTo: uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => Listing.fromMap(d.id, d.data())).toList());
  }

  Future<Listing?> getListing(String id) async {
    final doc = await _listings.doc(id).get();
    if (!doc.exists) return null;
    return Listing.fromMap(doc.id, doc.data()!);
  }

  /// Immediately shows/hides a listing to public users.
  Future<void> setActive(String listingId, bool active) {
    return _listings.doc(listingId).update({
      'isActive': active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Creates or updates a listing from a *client-safe* map only.
  /// This map must never contain advertiserSubscriptionStatus /
  /// advertiserPaidUntil — those are server-maintained and the rules
  /// reject client writes to them.
  Future<String> saveListing({
    String? existingId,
    bool isNew = false,
    required Map<String, dynamic> clientMap,
  }) async {
    if (isNew) {
      // set() (not update()) — the doc does not exist yet, but the id was
      // generated up-front so image paths could reference it.
      final ref =
          (existingId != null && existingId.isNotEmpty) ? _listings.doc(existingId) : _listings.doc();
      await ref.set(clientMap);
      return ref.id;
    }
    if (existingId != null && existingId.isNotEmpty) {
      await _listings.doc(existingId).update(clientMap);
      return existingId;
    }
    final ref = _listings.doc();
    await ref.set(clientMap);
    return ref.id;
  }

  Future<void> deleteListing(String listingId) =>
      _listings.doc(listingId).delete();
}
