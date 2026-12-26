import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared/shared.dart';

/// Username + password login.
///
/// The username is resolved to an email one of two ways:
/// 1. Preferred: the `usernames/{username}` Firestore doc (created at
///    registration) maps username -> {uid, email}. Rules allow public
///    `get` on that doc, but not `list`.
/// 2. Fallback: synthesized `username@yourapp.local` email, mirroring
///    how the Auth user was created. No Firestore read needed.
class AdvertiserAuthService {
  AdvertiserAuthService([FirebaseAuth? auth, FirebaseFirestore? db])
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const String syntheticDomain = 'yourapp.local';

  User? get currentUser => _auth.currentUser;

  String normalizeUsername(String username) => username.trim().toLowerCase();

  Future<String> resolveEmail(String username) async {
    final normalized = normalizeUsername(username);
    try {
      final doc =
          await _db.collection(Collections.usernames).doc(normalized).get();
      final email = doc.data()?['email'] as String?;
      if (email != null && email.isNotEmpty) return email;
    } catch (_) {
      // Fall through to the synthesized address.
    }
    return '$normalized@$syntheticDomain';
  }

  Future<UserCredential> signInWithUsername({
    required String username,
    required String password,
  }) async {
    final email = await resolveEmail(username);
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> signOut() => _auth.signOut();

  /// Live advertiser profile for the signed-in user, or null if the
  /// `advertisers/{uid}` doc does not exist yet (account created without
  /// a profile — an admin needs to complete it).
  Stream<Advertiser?> watchCurrentAdvertiser() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db
        .collection(Collections.advertisers)
        .doc(uid)
        .snapshots()
        .map((snap) =>
            snap.exists ? Advertiser.fromMap(snap.data()!) : null);
  }

  Future<Advertiser?> fetchAdvertiser(String uid) async {
    final snap = await _db.collection(Collections.advertisers).doc(uid).get();
    return snap.exists ? Advertiser.fromMap(snap.data()!) : null;
  }
}
