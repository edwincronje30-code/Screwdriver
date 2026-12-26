import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared/shared.dart';

/// Admin sign-in + authorization check.
///
/// After email/password sign-in the UID is verified against
/// `admins/{uid}` (or an `admin: true` custom claim). Anything else is
/// signed straight back out — the rules would deny the data anyway,
/// this just fails fast with a clear "Unauthorized".
class AdminAuthService {
  AdminAuthService([FirebaseAuth? auth, FirebaseFirestore? db])
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  User? get currentUser => _auth.currentUser;

  /// True if [user] is an admin via custom claim or admins/{uid} doc.
  Future<bool> isAdminUser(User user) async {
    // Note: current firebase_auth has no `forceRefresh:` named parameter;
    // a fresh sign-in already yields a fresh token, and the admins/{uid}
    // doc check below covers claim staleness anyway.
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true) return true;
    final doc = await _db.collection(Collections.admins).doc(user.uid).get();
    return doc.exists;
  }

  /// Signs in and verifies admin rights.
  /// Throws [UnauthorizedAdminException] (and signs out) if not an admin.
  Future<User> signInAsAdmin(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user!;
    if (!await isAdminUser(user)) {
      await _auth.signOut();
      throw const UnauthorizedAdminException();
    }
    return user;
  }

  Future<void> signOut() => _auth.signOut();
}

class UnauthorizedAdminException implements Exception {
  const UnauthorizedAdminException();
  @override
  String toString() => 'Unauthorized';
}
