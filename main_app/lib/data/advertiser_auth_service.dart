import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared/shared.dart';

/// Account lookup result (used for Contact/Support email lookup and
/// Forgot Password recovery email verification).
class AccountLookupResult {
  const AccountLookupResult({
    required this.uid,
    required this.username,
    required this.email,
    required this.accountType,
  });

  final String uid;
  final String username;
  final String email;
  final String accountType;
}

/// Auth & profile service for BOTH Members and Advertisers.
class AdvertiserAuthService {
  AdvertiserAuthService([FirebaseAuth? auth, FirebaseFirestore? db])
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const String syntheticDomain = 'yourapp.local';

  User? get currentUser => _auth.currentUser;

  String normalize(String username) => normalizeUsername(username);

  Future<String> resolveEmail(String username) async {
    final normalized = normalize(username);
    try {
      final doc =
          await _db.collection(Collections.usernames).doc(normalized).get();
      final email = doc.data()?['email'] as String?;
      if (email != null && email.isNotEmpty) return email;
    } catch (_) {
      // Fall through to synthesized address.
    }
    return '$normalized@$syntheticDomain';
  }

  /// Looks up a user's registered email by username (`usernames/{username}`).
  Future<AccountLookupResult?> lookupByUsername(String username) async {
    final normalized = normalize(username);
    if (normalized.isEmpty) return null;
    try {
      final doc =
          await _db.collection(Collections.usernames).doc(normalized).get();
      if (!doc.exists || doc.data() == null) return null;
      final data = doc.data()!;
      final email = data['email'] as String? ?? '';
      if (email.isEmpty) return null;
      return AccountLookupResult(
        uid: data['uid'] as String? ?? '',
        username: normalized,
        email: email,
        accountType: data['accountType'] as String? ?? 'advertiser',
      );
    } catch (_) {
      return null;
    }
  }

  /// Verifies an email against the registered recovery email saved at sign-up
  /// (`emails/{emailKey}`).
  Future<AccountLookupResult?> lookupByEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) return null;
    try {
      final doc = await _db
          .collection(Collections.emails)
          .doc(emailToDocId(normalizedEmail))
          .get();
      if (!doc.exists || doc.data() == null) return null;
      final data = doc.data()!;
      final storedEmail = (data['email'] as String? ?? '').trim().toLowerCase();
      if (storedEmail != normalizedEmail) return null;
      return AccountLookupResult(
        uid: data['uid'] as String? ?? '',
        username: data['username'] as String? ?? '',
        email: storedEmail,
        accountType: data['accountType'] as String? ?? 'member',
      );
    } catch (_) {
      return null;
    }
  }

  Future<UserCredential> signInWithUsername({
    required String username,
    required String password,
  }) async {
    final input = username.trim();
    final email = input.contains('@') ? input.toLowerCase() : await resolveEmail(input);
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Registers a new Member OR Advertiser account, storing their verified
  /// recovery email, unique username, and Terms & Conditions acceptance status
  /// + timestamp.
  Future<UserCredential> registerAccount({
    required String accountType, // 'member' or 'advertiser'
    required String username,
    required String email,
    required String password,
    String businessName = '',
    required bool termsAccepted,
  }) async {
    if (!termsAccepted) {
      throw StateError(
        'You must read and agree to the Terms, Conditions & Privacy Policy.',
      );
    }
    final normalizedUser = normalize(username);
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedUser.length < 3) {
      throw StateError('Username must be at least 3 characters.');
    }

    // Ensure username is not already taken.
    final existingUsername =
        await _db.collection(Collections.usernames).doc(normalizedUser).get();
    if (existingUsername.exists) {
      throw StateError('Username "@$normalizedUser" is already taken.');
    }

    final credential = await _auth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );
    final uid = credential.user!.uid;
    final past = DateTime.fromMillisecondsSinceEpoch(0);

    try {
      final batch = _db.batch();
      batch.set(_db.collection(Collections.usernames).doc(normalizedUser), {
        'uid': uid,
        'email': normalizedEmail,
        'accountType': accountType,
      });
      batch.set(
        _db.collection(Collections.emails).doc(emailToDocId(normalizedEmail)),
        {
          'uid': uid,
          'username': normalizedUser,
          'email': normalizedEmail,
          'accountType': accountType,
        },
      );

      final commonTerms = {
        'termsAccepted': true,
        'termsStatus': SupportConfig.termsAgreementStatus,
        'termsAcceptedAt': FieldValue.serverTimestamp(),
        'termsVersion': SupportConfig.termsVersion,
        'passwordResetStatus': 'None',
        'lastPasswordResetAt': null,
      };

      if (accountType == 'advertiser') {
        batch.set(_db.collection(Collections.advertisers).doc(uid), {
          'uid': uid,
          'username': normalizedUser,
          'email': normalizedEmail,
          'businessName':
              businessName.trim().isEmpty ? normalizedUser : businessName.trim(),
          'subscriptionStatus': 'expired',
          'membershipTier': 'free',
          'paidUntil': Timestamp.fromDate(past),
          'lastPaymentDate': null,
          'createdAt': FieldValue.serverTimestamp(),
          'greekEnabled': false,
          'greekDetails': '',
          'nonServices': <String>[],
          ...commonTerms,
        });
      } else {
        batch.set(_db.collection(Collections.members).doc(uid), {
          'uid': uid,
          'username': normalizedUser,
          'email': normalizedEmail,
          'membershipTier': 'free',
          'subscriptionStatus': 'expired',
          'paidUntil': Timestamp.fromDate(past),
          'lastPaymentDate': null,
          'createdAt': FieldValue.serverTimestamp(),
          ...commonTerms,
        });
      }

      await batch.commit();
      return credential;
    } catch (e) {
      // Clean up auth user if profile save failed.
      try {
        await credential.user?.delete();
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> signOut() => _auth.signOut();

  Stream<Advertiser?> watchCurrentAdvertiser() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db
        .collection(Collections.advertisers)
        .doc(uid)
        .snapshots()
        .map((snap) =>
            snap.exists && snap.data() != null ? Advertiser.fromMap(snap.data()!) : null);
  }

  Stream<MemberProfile?> watchCurrentMember() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db
        .collection(Collections.members)
        .doc(uid)
        .snapshots()
        .map((snap) => snap.exists && snap.data() != null
            ? MemberProfile.fromMap(snap.data()!)
            : null);
  }

  Future<Advertiser?> fetchAdvertiser(String uid) async {
    final snap = await _db.collection(Collections.advertisers).doc(uid).get();
    return snap.exists && snap.data() != null ? Advertiser.fromMap(snap.data()!) : null;
  }

  /// Updates advertiser-editable Greek service block and Non-Services list
  /// on their profile document AND syncs them to all of their listings.
  Future<void> updateAdvertiserExtras({
    required String uid,
    required bool greekEnabled,
    required String greekDetails,
    required List<String> nonServices,
  }) async {
    final batch = _db.batch();
    batch.update(_db.collection(Collections.advertisers).doc(uid), {
      'greekEnabled': greekEnabled,
      'greekDetails': greekDetails.trim(),
      'nonServices': nonServices,
    });
    final listingsSnap = await _db
        .collection(Collections.listings)
        .where('advertiserUid', isEqualTo: uid)
        .get();
    for (final doc in listingsSnap.docs) {
      batch.update(doc.reference, {
        'greekEnabled': greekEnabled,
        'greekDetails': greekDetails.trim(),
        'nonServices': nonServices,
      });
    }
    await batch.commit();
  }
}
