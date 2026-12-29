import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared/shared.dart';

import '../models/admin_views.dart';

/// Admin-side Firestore operations for Advertisers, Members, Proofs of Payment,
/// Scam Flags, Password Resets, Problem Reports, and EFT Payment Details.
class AdminAdvertiserService {
  AdminAdvertiserService([FirebaseFirestore? db, FirebaseAuth? auth])
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _advertisers =>
      _db.collection(Collections.advertisers);

  CollectionReference<Map<String, dynamic>> get _members =>
      _db.collection(Collections.members);

  CollectionReference<Map<String, dynamic>> _payments(String uid) =>
      _advertisers.doc(uid).collection(Collections.payments);

  CollectionReference<Map<String, dynamic>> _memberPayments(String uid) =>
      _members.doc(uid).collection(Collections.payments);

  // ---- Advertisers ----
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
          activeListingCount: listings.where((l) => l.isActive).length,
          primaryListing: primary,
        );
      }).toList();
    });
  }

  Stream<Advertiser?> watchAdvertiser(String uid) {
    return _advertisers.doc(uid).snapshots().map(
          (snap) => snap.exists && snap.data() != null
              ? Advertiser.fromMap(snap.data()!)
              : null,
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
    final newTier = newPaidUntil.isAfter(now) ? 'paid' : 'free';

    final batch = _db.batch();
    batch.update(_advertisers.doc(advertiser.uid), {
      'subscriptionStatus': newStatus.storageValue,
      'membershipTier': newTier,
      'paidUntil': Timestamp.fromDate(newPaidUntil),
      'lastPaymentDate': FieldValue.serverTimestamp(),
    });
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

  Future<void> setPaidUntil(Advertiser advertiser, DateTime date,
      {double? amount}) {
    final daysAdded = date.difference(advertiser.paidUntil).inDays;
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

  Future<String> createAdvertiser({
    required String username,
    required String email,
    required String password,
    required String businessName,
    required int initialPaidDays,
    double? amount,
    required FirebaseOptions options,
  }) async {
    final normalizedUsername = normalizeUsername(username);
    final normalizedEmail = email.trim().toLowerCase();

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
        email: normalizedEmail,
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

    final batch = _db.batch();
    batch.set(_advertisers.doc(uid), {
      'uid': uid,
      'username': normalizedUsername,
      'email': normalizedEmail,
      'businessName': businessName.trim(),
      'subscriptionStatus': isPaid ? 'active' : 'expired',
      'membershipTier': isPaid ? 'paid' : 'free',
      'paidUntil': Timestamp.fromDate(paidUntil),
      'lastPaymentDate': isPaid ? Timestamp.fromDate(now) : null,
      'createdAt': FieldValue.serverTimestamp(),
      'termsAccepted': false,
      'termsStatus': 'Created by Admin',
      'termsAcceptedAt': null,
      'termsVersion': '',
      'passwordResetStatus': 'None',
      'lastPasswordResetAt': null,
      'greekEnabled': false,
      'greekDetails': '',
      'nonServices': <String>[],
    });
    batch.set(_db.collection(Collections.usernames).doc(normalizedUsername), {
      'uid': uid,
      'email': normalizedEmail,
      'accountType': 'advertiser',
    });
    batch.set(
      _db.collection(Collections.emails).doc(emailToDocId(normalizedEmail)),
      {
        'uid': uid,
        'username': normalizedUsername,
        'email': normalizedEmail,
        'accountType': 'advertiser',
      },
    );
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
    return uid;
  }

  // ---- Members (Requirements 13 & 14) ----
  Stream<List<MemberProfile>> watchMembers() {
    return _members
        .orderBy('username')
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => MemberProfile.fromMap(d.data()))
            .toList());
  }

  Stream<MemberProfile?> watchMember(String uid) {
    return _members.doc(uid).snapshots().map(
          (snap) => snap.exists && snap.data() != null
              ? MemberProfile.fromMap(snap.data()!)
              : null,
        );
  }

  Stream<List<PaymentRecord>> watchMemberPayments(String uid) {
    return _memberPayments(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs
            .map((d) => PaymentRecord.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> setMemberPaidPlus30(MemberProfile member, {double? amount}) async {
    final now = DateTime.now();
    final base = member.paidUntil.isAfter(now) ? member.paidUntil : now;
    await updateMemberMembership(
      member: member,
      tier: MembershipTier.paid,
      newPaidUntil: base.add(const Duration(days: 30)),
      daysAdded: 30,
      amount: amount,
      method: 'admin_approve_paid_30d',
    );
  }

  Future<void> setMemberFree(MemberProfile member) async {
    await updateMemberMembership(
      member: member,
      tier: MembershipTier.free,
      newPaidUntil: DateTime.fromMillisecondsSinceEpoch(0),
      daysAdded: 0,
      method: 'admin_set_free',
    );
  }

  Future<void> updateMemberMembership({
    required MemberProfile member,
    required MembershipTier tier,
    required DateTime newPaidUntil,
    required int daysAdded,
    double? amount,
    String method = 'admin_update',
  }) async {
    final now = DateTime.now();
    final status = member.subscriptionStatus == SubscriptionStatus.blocked
        ? SubscriptionStatus.blocked
        : (tier.isPaid && newPaidUntil.isAfter(now)
            ? SubscriptionStatus.active
            : SubscriptionStatus.expired);

    final batch = _db.batch();
    batch.update(_members.doc(member.uid), {
      'membershipTier': tier.storageValue,
      'subscriptionStatus': status.storageValue,
      'paidUntil': Timestamp.fromDate(newPaidUntil),
      if (tier.isPaid) 'lastPaymentDate': FieldValue.serverTimestamp(),
    });
    final listingsSnap = await _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: member.uid)
        .get();
    for (final doc in listingsSnap.docs) {
      batch.update(doc.reference, {
        'advertiserSubscriptionStatus': status.storageValue,
        'advertiserPaidUntil': Timestamp.fromDate(newPaidUntil),
      });
    }
    batch.set(_memberPayments(member.uid).doc(), {
      'amount': amount,
      'currency': 'ZAR',
      'paidUntilAfter': Timestamp.fromDate(newPaidUntil),
      'previousPaidUntil': Timestamp.fromDate(member.paidUntil),
      'daysAdded': daysAdded,
      'createdAt': FieldValue.serverTimestamp(),
      'recordedByUid': _auth.currentUser?.uid,
      'method': method,
    });
    await batch.commit();
  }

  Future<void> setMemberBlocked(MemberProfile member, bool blocked) async {
    final status = blocked
        ? SubscriptionStatus.blocked
        : (member.membershipTier.isPaid && member.paidUntil.isAfter(DateTime.now())
            ? SubscriptionStatus.active
            : SubscriptionStatus.expired);
    final batch = _db.batch();
    batch.update(_members.doc(member.uid), {
      'subscriptionStatus': status.storageValue,
    });
    final listingsSnap = await _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: member.uid)
        .get();
    for (final doc in listingsSnap.docs) {
      batch.update(doc.reference, {
        'advertiserSubscriptionStatus': status.storageValue,
        'advertiserPaidUntil': Timestamp.fromDate(member.paidUntil),
      });
    }
    await batch.commit();
  }

  // ---- Proofs of Payment (PDF Access & Approval) ----
  Stream<List<ProofOfPayment>> watchAllProofsOfPayment() {
    return _db
        .collection(Collections.proofOfPayments)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ProofOfPayment.fromMap(d.id, d.data()))
            .toList());
  }

  Stream<List<ProofOfPayment>> watchProofsForUser(String uid) {
    return _db
        .collection(Collections.proofOfPayments)
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ProofOfPayment.fromMap(d.id, d.data()))
            .toList());
  }

  Future<Uint8List> downloadProofPdfBytes(ProofOfPayment pop) async {
    String base64Pdf = pop.inlinePdfBase64 ?? '';
    if (base64Pdf.isEmpty && pop.chunkCount > 0) {
      final snap = await _db
          .collection(Collections.proofOfPayments)
          .doc(pop.id)
          .collection(Collections.chunks)
          .orderBy('index')
          .get();
      base64Pdf = snap.docs.map((d) => (d.data()['data'] as String?) ?? '').join();
    }
    if (base64Pdf.isEmpty) {
      throw StateError('PDF data is empty or unavailable.');
    }
    return base64Decode(base64Pdf);
  }

  Future<void> updateProofStatus({
    required String popId,
    required String status, // 'approved' | 'rejected'
    String note = '',
  }) {
    return _db.collection(Collections.proofOfPayments).doc(popId).update({
      'status': status,
      'note': note.trim(),
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedByUid': _auth.currentUser?.uid,
    });
  }

  /// Approves a Proof of Payment and automatically activates Paid (+30 days)
  /// for the corresponding Member or Advertiser!
  Future<void> approveProofAndActivate(ProofOfPayment pop) async {
    if (pop.accountType == 'advertiser') {
      final advDoc = await _advertisers.doc(pop.uid).get();
      if (advDoc.exists && advDoc.data() != null) {
        await markPaidPlus30(Advertiser.fromMap(advDoc.data()!));
      }
    } else {
      final memDoc = await _members.doc(pop.uid).get();
      if (memDoc.exists && memDoc.data() != null) {
        await setMemberPaidPlus30(MemberProfile.fromMap(memDoc.data()!));
      }
    }
    await updateProofStatus(
      popId: pop.id,
      status: 'approved',
      note: 'Approved & +30 days Paid Membership activated',
    );
  }

  // ---- Scam Flags (Requirements 18 & 19) ----
  Stream<List<ScamFlag>> watchAllScamFlags() {
    return _db
        .collection(Collections.scamFlags)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ScamFlag.fromMap(d.id, d.data())).toList());
  }

  Stream<List<ScamFlag>> watchFlagsForAdvertiser(String uid) {
    return _db
        .collection(Collections.scamFlags)
        .where('advertiserUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ScamFlag.fromMap(d.id, d.data())).toList());
  }

  Future<void> resolveScamFlag(String flagId) {
    return _db.collection(Collections.scamFlags).doc(flagId).update({
      'status': ScamFlagStatus.resolved.storageValue,
      'resolvedAt': FieldValue.serverTimestamp(),
      'resolvedByUid': _auth.currentUser?.uid,
    });
  }

  // ---- Password Reset Status Sync (Requirement 14) ----
  Stream<List<PasswordResetRequest>> watchPasswordResetsForUser(String uid) {
    return _db
        .collection(Collections.passwordResetRequests)
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => PasswordResetRequest.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // ---- Problem Reports ----
  Stream<List<ProblemReport>> watchProblemReports() {
    return _db
        .collection(Collections.problemReports)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ProblemReport.fromMap(d.id, d.data()))
            .toList());
  }

  // ---- EFT Payment Details Config ----
  Future<Map<String, String>> fetchPaymentDetails() async {
    final snap = await _db
        .collection(Collections.config)
        .doc('payment_details')
        .get();
    final d = snap.data() ?? const <String, dynamic>{};
    return {
      'bankName': (d['bankName'] as String?) ?? '',
      'accountHolder': (d['accountHolder'] as String?) ?? 'SA Listings',
      'accountNumber': (d['accountNumber'] as String?) ?? '',
      'branchCode': (d['branchCode'] as String?) ?? '',
      'accountType': (d['accountType'] as String?) ?? 'Cheque / Business',
      'monthlyFee': (d['monthlyFee'] as String?) ?? '',
      'referenceHint': (d['referenceHint'] as String?) ?? 'Use your exact Username as reference',
    };
  }

  Future<void> savePaymentDetails(Map<String, String> details) {
    return _db.collection(Collections.config).doc('payment_details').set({
      ...details,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
