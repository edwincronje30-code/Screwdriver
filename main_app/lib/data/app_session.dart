import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared/shared.dart';

/// Holds global auth & membership state for `main_app`.
/// Drives dynamic lilac theme switching:
/// - Guest / Free member -> lilac (`AppPalette.lilacBackground`)
/// - Logged-in active Paid member/advertiser -> darker lilac (`AppPalette.lilacPaidBackground`)
class AppSession {
  AppSession._();

  static final AppSession instance = AppSession._();

  final ValueNotifier<bool> isPaidActive = ValueNotifier<bool>(false);
  final ValueNotifier<User?> currentUser = ValueNotifier<User?>(null);
  final ValueNotifier<MemberProfile?> memberProfile =
      ValueNotifier<MemberProfile?>(null);
  final ValueNotifier<Advertiser?> advertiserProfile =
      ValueNotifier<Advertiser?>(null);
  final ValueNotifier<int> version = ValueNotifier<int>(0);

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _memberSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _advSub;
  bool _initialized = false;

  void init({required bool firebaseReady}) {
    if (_initialized || !firebaseReady) return;
    _initialized = true;
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onUserChanged);
    _onUserChanged(FirebaseAuth.instance.currentUser);
  }

  void _onUserChanged(User? user) {
    currentUser.value = user;
    _memberSub?.cancel();
    _advSub?.cancel();
    _memberSub = null;
    _advSub = null;
    memberProfile.value = null;
    advertiserProfile.value = null;

    if (user == null) {
      _recompute();
      return;
    }

    final db = FirebaseFirestore.instance;
    _memberSub = db
        .collection(Collections.members)
        .doc(user.uid)
        .snapshots()
        .listen((snap) {
      memberProfile.value =
          snap.exists && snap.data() != null ? MemberProfile.fromMap(snap.data()!) : null;
      _recompute();
    }, onError: (_) {
      memberProfile.value = null;
      _recompute();
    });

    _advSub = db
        .collection(Collections.advertisers)
        .doc(user.uid)
        .snapshots()
        .listen((snap) {
      advertiserProfile.value =
          snap.exists && snap.data() != null ? Advertiser.fromMap(snap.data()!) : null;
      _recompute();
    }, onError: (_) {
      advertiserProfile.value = null;
      _recompute();
    });
  }

  void _recompute() {
    final now = DateTime.now();
    final memPaid = memberProfile.value?.isPaidActiveAt(now) ?? false;
    final advPaid = advertiserProfile.value?.isPaidActiveAt(now) ?? false;
    isPaidActive.value = memPaid || advPaid;
    version.value++;
  }

  bool get isLoggedIn => currentUser.value != null;

  String get accountType {
    if (advertiserProfile.value != null) return 'advertiser';
    if (memberProfile.value != null) return 'member';
    return '';
  }

  String get username =>
      advertiserProfile.value?.username ??
      memberProfile.value?.username ??
      '';

  String get email =>
      advertiserProfile.value?.email ??
      memberProfile.value?.email ??
      currentUser.value?.email ??
      '';

  int get maxListingImages => isPaidActive.value
      ? ListingLimits.maxPaidImages
      : ListingLimits.maxFreeImages;

  String get tierLabel =>
      isPaidActive.value ? 'Paid Membership' : (isLoggedIn ? 'Free Membership' : 'Guest');

  void dispose() {
    _authSub?.cancel();
    _memberSub?.cancel();
    _advSub?.cancel();
  }
}
