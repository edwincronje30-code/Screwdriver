import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared/shared.dart';

import '../models/admin_views.dart';

/// Admin-side Firestore operations: advertiser list/detail, payment
/// controls, payment log, and new-advertiser creation.
///
/// Every write here relies on `isAdmin()` in firestore.rules
/// (admins/{uid} doc or `admin` custom claim).
class AdminAdvertiserService {
  AdminAdvertiserService([FirebaseFirestore? db, FirebaseAuth? auth])
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _advertisers =>
      _db.collection(Collections.advertisers);

  CollectionReference<Map<String, dynamic>> _payments(String uid) =>
      _advertisers.doc(uid).collection('payments');

  /// All advertisers, combined with their listings (for location /
  /// visibility summary). Listings are fetched once as a stream and
  /// joined in memory — fine at this scale, no extra reads per card.
  Stream<List<AdvertiserListItem>> watchAdvertiserItems() {
    return _advertisers
        .orderBy('businessName')
        .snapshots()
        .asyncMap((advSnap) async {
      final listingsSnap = await _db.collection(Collections.listings).get();
      final byAdvertiser = <String, List<Listing>>{};
      for (final doc in listingsSnap.docs) {
        final listing = Listing.fromMap(doc.id, doc.data());
        byAdvertiser
            .putIfAbsent(listing.advertiserUid, () => [])
            .add(listing);
      }
      return advSnap.docs.map((doc) {
        final advertiser = Advertiser.fromMap(doc.data());
        final listings = byAdvertiser[advertiser.uid] ?? const <Listing>[];
        Listing? primary;
        for (final l in listings) {
          if (primary == null || l.updatedAt.isAfter(primary.updatedAt)) {
            primary = l;
          }
        }
        return AdvertiserListItem(
          advertiser: advertiser,
          listingCount: listings.length,
          activeListingCount:
              listings.where((l) => l.isActive).length,
          primaryListing: primary,
        );
      }).toList();
    });
  }

  /// Live advertiser document (for the detail header after payment actions).
  Stream<Advertiser?> watchAdvertiser(String uid) {
    return _advertisers.doc(uid).snapshots().map(
          (snap) => snap.exists ? Advertiser.fromMap(snap.data()!) : null,
        );
  }

  Stream<List<Listing>> watchAdvertiserListings(String uid) {
    return _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map((d) => Listing.fromMap(d.id, d.data())).toList());
  }

  Stream<List<PaymentRecord>> watchPayments(String uid) {
    return _payments(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs
            .map((d) => PaymentRecord.fromMap(d.id, d.data()))
            .toList());
  }

  /// Shared write behind Mark-Paid / Custom-Extend / initial payment.
  /// Updates the advertiser doc and appends a `payments` log entry in
  /// one batch. [SubscriptionStatus.blocked] is preserved when only the
  /// date changes (extending a blocked account does not unblock it).
  Future<void> recordPayment({
    required Advertiser advertiser,
    required DateTime newPaidUntil,
    required int daysAdded,
    double? amount,
    String method = 'admin_mark_paid',
    String? note,
  }) async {
    final now = DateTime.now();
    final newStatus = advertiser.subscriptionStatus == SubscriptionStatus.blocked
        ? SubscriptionStatus.blocked
        : (newPaidUntil.isAfter(now)
            ? SubscriptionStatus.active
            : SubscriptionStatus.expired);

    final batch = _db.batch();
    batch.update(_advertisers.doc(advertiser.uid), {
      'subscriptionStatus': newStatus.storageValue,
      'paidUntil': Timestamp.fromDate(newPaidUntil),
      'lastPaymentDate': FieldValue.serverTimestamp(),
    });
    // Sync denormalised subscription fields onto every listing owned by
    // this advertiser so Spark-plan public queries stay accurate without
    // Cloud Functions.
    final listingsSnap = await _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: advertiser.uid)
        .get();
    for (final doc in listingsSnap.docs) {
      batch.update(doc.reference, {
        'advertiserSubscriptionStatus': newStatus.storageValue,
        'advertiserPaidUntil': Timestamp.fromDate(newPaidUntil),
      });
    }
    batch.set(_payments(advertiser.uid).doc(), {
      'amount': amount,
      'currency': 'ZAR',
      'paidUntilAfter': Timestamp.fromDate(newPaidUntil),
      'previousPaidUntil': Timestamp.fromDate(advertiser.paidUntil),
      'daysAdded': daysAdded,
      'createdAt': FieldValue.serverTimestamp(),
      'recordedByUid': _auth.currentUser?.uid,
      'method': method,
      if (note != null && note.isNotEmpty) 'note': note,
    });
    await batch.commit();
  }

  /// "+30 Days": extends from the current paidUntil if still active,
  /// otherwise 30 days from today.
  Future<void> markPaidPlus30(Advertiser advertiser, {double? amount}) {
    final now = DateTime.now();
    final base = advertiser.paidUntil.isAfter(now) ? advertiser.paidUntil : now;
    return recordPayment(
      advertiser: advertiser,
      newPaidUntil: base.add(const Duration(days: 30)),
      daysAdded: 30,
      amount: amount,
    );
  }

  /// Sets an exact expiry date (date + time from the pickers).
  Future<void> setPaidUntil(Advertiser advertiser, DateTime date,
      {double? amount}) {
    final daysAdded =
        date.difference(advertiser.paidUntil).inDays;
    return recordPayment(
      advertiser: advertiser,
      newPaidUntil: date,
      daysAdded: daysAdded,
      amount: amount,
      method: 'admin_custom_extend',
    );
  }

  Future<void> setBlocked(Advertiser advertiser, bool blocked) async {
    final status = blocked
        ? SubscriptionStatus.blocked
        : (advertiser.paidUntil.isAfter(DateTime.now())
            ? SubscriptionStatus.active
            : SubscriptionStatus.expired);
    final batch = _db.batch();
    batch.update(_advertisers.doc(advertiser.uid), {
      'subscriptionStatus': status.storageValue,
    });
    final listingsSnap = await _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: advertiser.uid)
        .get();
    for (final doc in listingsSnap.docs) {
      batch.update(doc.reference, {
        'advertiserSubscriptionStatus': status.storageValue,
        'advertiserPaidUntil': Timestamp.fromDate(advertiser.paidUntil),
      });
    }
    await batch.commit();
  }

  /// Creates a new advertiser account end-to-end:
  /// 1. Auth user via a *secondary* Firebase app instance, so the admin
  ///    stays signed in on the main app (createUser... on the default
  ///    instance would hijack the admin's session).
  ///    Production note: move this into a Cloud Function (Admin SDK)
  ///    later — client-side account creation relies on Auth sign-up
  ///    being enabled for this project.
  /// 2. `advertisers/{uid}` + `usernames/{username}` (+ first payment
  ///    log entry if a paid period/amount was given) in one batch,
  ///    written as the admin.
  ///
  /// Returns the new advertiser UID. Throws [FirebaseAuthException] for
  /// e.g. `email-already-in-use`, or [StateError] with a fix-up message
  /// if the Auth user was created but the Firestore batch failed.
  Future<String> createAdvertiser({
    required String username,
    required String email,
    required String password,
    required String businessName,
    required int initialPaidDays,
    double? amount,
    required FirebaseOptions options,
  }) async {
    final normalizedUsername = username.trim().toLowerCase();

    // Username uniqueness pre-check (doc id = username).
    final existing =
        await _db.collection(Collections.usernames).doc(normalizedUsername).get();
    if (existing.exists) {
      throw StateError('Username "$normalizedUsername" is already taken.');
    }

    final secondaryName = 'admin_create_${DateTime.now().microsecondsSinceEpoch}';
    final secondary = await Firebase.initializeApp(
      name: secondaryName,
      options: options,
    );
    late final String uid;
    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondary);
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      uid = credential.user!.uid;
      await secondaryAuth.signOut();
    } finally {
      await secondary.delete();
    }

    final now = DateTime.now();
    final paidUntil = now.add(Duration(days: initialPaidDays));
    final isPaid = initialPaidDays > 0;

    try {
      final batch = _db.batch();
      batch.set(_advertisers.doc(uid), {
        'uid': uid,
        'username': normalizedUsername,
        'email': email.trim(),
        'businessName': businessName.trim(),
        'subscriptionStatus':
            isPaid ? 'active' : 'expired',
        'paidUntil': Timestamp.fromDate(paidUntil),
        'lastPaymentDate': isPaid ? Timestamp.fromDate(now) : null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_db.collection(Collections.usernames).doc(normalizedUsername), {
        'uid': uid,
        'email': email.trim(),
      });
      if (isPaid || amount != null) {
        batch.set(_payments(uid).doc(), {
          'amount': amount,
          'currency': 'ZAR',
          'paidUntilAfter': Timestamp.fromDate(paidUntil),
          'previousPaidUntil': Timestamp.fromDate(now),
          'daysAdded': initialPaidDays,
          'createdAt': FieldValue.serverTimestamp(),
          'recordedByUid': _auth.currentUser?.uid,
          'method': 'admin_account_created',
        });
      }
      await batch.commit();
    } catch (e) {
      throw StateError(
        'Auth account was created (uid: $uid, email: $email) but the '
        'Firestore profile failed to save: $e\n'
        'Create advertisers/$uid and usernames/$normalizedUsername '
        'manually in the Firebase Console.',
      );
    }
    return uid;
  }
}
