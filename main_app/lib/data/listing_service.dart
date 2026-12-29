import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared/shared.dart';

/// Firestore access for listings, reviews, scam flags, Proofs of Payment,
/// and EFT payment details.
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

  Future<void> setActive(String listingId, bool active) {
    return _listings.doc(listingId).update({
      'isActive': active,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Creates or updates a listing, stamping denormalised status fields from
  /// the live `advertisers/{uid}` or `members/{uid}` document.
  Future<String> saveListing({
    String? existingId,
    bool isNew = false,
    required Map<String, dynamic> clientMap,
  }) async {
    final data = Map<String, dynamic>.of(clientMap);
    final uid = data['advertiserUid'] as String?;
    if (uid != null && uid.isNotEmpty) {
      final advSnap = await _db.collection(Collections.advertisers).doc(uid).get();
      if (advSnap.exists && advSnap.data() != null) {
        final adv = advSnap.data()!;
        data['advertiserSubscriptionStatus'] = adv['subscriptionStatus'];
        data['advertiserPaidUntil'] = adv['paidUntil'];
        data['ownerAccountType'] = 'advertiser';
        data['advertiserUsername'] = adv['username'] ?? '';
        data['advertiserBusinessName'] = adv['businessName'] ?? '';
      } else {
        final memSnap = await _db.collection(Collections.members).doc(uid).get();
        if (!memSnap.exists || memSnap.data() == null) {
          throw StateError(
              'Account profile not found. Please register or contact support.');
        }
        final mem = memSnap.data()!;
        data['advertiserSubscriptionStatus'] = mem['subscriptionStatus'];
        data['advertiserPaidUntil'] = mem['paidUntil'];
        data['ownerAccountType'] = 'member';
        data['advertiserUsername'] = mem['username'] ?? '';
        data['advertiserBusinessName'] = mem['username'] ?? '';
      }
    }
    if (isNew) {
      final ref = (existingId != null && existingId.isNotEmpty)
          ? _listings.doc(existingId)
          : _listings.doc();
      await ref.set(data);
      return ref.id;
    }
    if (existingId != null && existingId.isNotEmpty) {
      await _listings.doc(existingId).update(data);
      return existingId;
    }
    final ref = _listings.doc();
    await ref.set(data);
    return ref.id;
  }

  Future<void> deleteListing(String listingId) =>
      _listings.doc(listingId).delete();

  // ---- Ratings & Comments (Requirement 17) ----
  Stream<List<ListingReview>> watchReviews(String advertiserUid) {
    return _db
        .collection(Collections.advertisers)
        .doc(advertiserUid)
        .collection(Collections.reviews)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ListingReview.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> submitReview({
    required String advertiserUid,
    required int rating,
    required String comment,
    required String authorName,
    String? authorUid,
  }) {
    final safeName = authorName.trim().isEmpty ? 'Anonymous' : authorName.trim();
    return _db
        .collection(Collections.advertisers)
        .doc(advertiserUid)
        .collection(Collections.reviews)
        .add({
      'rating': rating.clamp(1, 5),
      'comment': comment.trim(),
      'authorName': safeName.length > 100 ? safeName.substring(0, 100) : safeName,
      if (authorUid != null && authorUid.isNotEmpty) 'authorUid': authorUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---- Scam Flagging Workflow (Requirements 18 & 19) ----
  Future<void> submitScamFlag({
    required String advertiserUid,
    String advertiserUsername = '',
    String advertiserBusinessName = '',
    String listingId = '',
    String listingTitle = '',
    String reason = '',
    String? reporterUid,
    String reporterName = '',
  }) {
    return _db.collection(Collections.scamFlags).add({
      'advertiserUid': advertiserUid,
      'advertiserUsername': advertiserUsername,
      'advertiserBusinessName': advertiserBusinessName,
      'listingId': listingId,
      'listingTitle': listingTitle,
      'reason': reason.trim(),
      if (reporterUid != null && reporterUid.isNotEmpty) 'reporterUid': reporterUid,
      'reporterName': reporterName.trim().isEmpty ? 'Anonymous' : reporterName.trim(),
      'status': ScamFlagStatus.flagged.storageValue,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<ScamFlag>> watchOwnScamFlags(String advertiserUid) {
    return _db
        .collection(Collections.scamFlags)
        .where('advertiserUid', isEqualTo: advertiserUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ScamFlag.fromMap(d.id, d.data())).toList());
  }

  Future<void> respondToScamFlag({
    required String flagId,
    required String response,
  }) {
    return _db.collection(Collections.scamFlags).doc(flagId).update({
      'status': ScamFlagStatus.advertiserResponded.storageValue,
      'advertiserResponse': response.trim(),
      'advertiserRespondedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---- Proof of Payment PDF upload (Requirements 11 & 12) ----
  /// Saves a validated PDF to Firestore `proof_of_payments/{id}` (chunking
  /// cleanly if larger than 600 KB base64) so Admin app can view/download it.
  /// Returns the created proof document ID and full base64 string.
  Future<({String id, String base64Pdf})> saveProofOfPayment({
    required String uid,
    required String username,
    required String email,
    required String accountType,
    required String fileName,
    required Uint8List pdfBytes,
    required bool eftCheckboxAccepted,
    String note = '',
  }) async {
    if (pdfBytes.length > ListingLimits.maxPdfBytes) {
      throw StateError('PDF file exceeds the 5 MB maximum size.');
    }
    if (pdfBytes.length < 4 ||
        String.fromCharCodes(pdfBytes.sublist(0, 4)) != '%PDF') {
      throw StateError('Only valid PDF files are accepted.');
    }
    if (!eftCheckboxAccepted) {
      throw StateError('Please accept the Prepaid EFT terms checkbox first.');
    }

    final base64Pdf = base64Encode(pdfBytes);
    const chunkSize = 550 * 1024;
    final fitsInline = base64Pdf.length <= chunkSize;
    final ref = _db.collection(Collections.proofOfPayments).doc();

    if (fitsInline) {
      await ref.set({
        'uid': uid,
        'username': username,
        'email': email,
        'accountType': accountType,
        'fileName': fileName,
        'pdfSizeBytes': pdfBytes.length,
        'chunkCount': 0,
        'inlinePdfBase64': base64Pdf,
        'status': 'pending',
        'eftCheckboxAccepted': true,
        'note': note.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      final chunkCount = (base64Pdf.length / chunkSize).ceil();
      await ref.set({
        'uid': uid,
        'username': username,
        'email': email,
        'accountType': accountType,
        'fileName': fileName,
        'pdfSizeBytes': pdfBytes.length,
        'chunkCount': chunkCount,
        'inlinePdfBase64': null,
        'status': 'pending',
        'eftCheckboxAccepted': true,
        'note': note.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      for (var i = 0; i < chunkCount; i++) {
        final start = i * chunkSize;
        final end = (start + chunkSize).clamp(0, base64Pdf.length);
        await ref.collection(Collections.chunks).doc('$i').set({
          'index': i,
          'data': base64Pdf.substring(start, end),
        });
      }
    }

    return (id: ref.id, base64Pdf: base64Pdf);
  }

  /// Fetches configurable EFT payment details from Firestore `config/payment_details`.
  Future<Map<String, String>> fetchPaymentDetails() async {
    try {
      final snap = await _db
          .collection(Collections.config)
          .doc('payment_details')
          .get();
      if (snap.exists && snap.data() != null) {
        final d = snap.data()!;
        return {
          'bankName': (d['bankName'] as String?) ?? 'To be confirmed by Admin',
          'accountHolder': (d['accountHolder'] as String?) ?? 'SA Listings',
          'accountNumber': (d['accountNumber'] as String?) ?? 'Configured in Admin',
          'branchCode': (d['branchCode'] as String?) ?? 'Configured in Admin',
          'accountType': (d['accountType'] as String?) ?? 'Cheque / Business',
          'monthlyFee': (d['monthlyFee'] as String?) ?? 'Contact Support for current 30-day rate',
          'referenceHint': (d['referenceHint'] as String?) ?? 'Use your exact Username as payment reference',
        };
      }
    } catch (_) {}
    return {
      'bankName': 'To be confirmed by Admin',
      'accountHolder': 'SA Listings',
      'accountNumber': 'Please contact support for banking details',
      'branchCode': '—',
      'accountType': 'EFT (Once-off 30-day prepaid)',
      'monthlyFee': 'Once-off prepaid 30-day access (no recurring billing)',
      'referenceHint': 'Use your exact Username as payment reference',
    };
  }
}
