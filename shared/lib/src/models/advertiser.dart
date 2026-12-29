import '../constants/app_constants.dart';
import 'member.dart';
import 'subscription_status.dart';

/// Converts dynamic Firestore values (Timestamp / DateTime / int / String)
/// to DateTime without depending on cloud_firestore in this package.
DateTime? dateTimeFrom(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.tryParse(value);
  // Firestore Timestamp exposes toDate().
  try {
    final result = (value as dynamic).toDate();
    if (result is DateTime) return result;
  } catch (_) {
    // Not a Timestamp — fall through.
  }
  return null;
}

/// Mirrors the `advertisers/{uid}` Firestore document.
///
/// [subscriptionStatus], [paidUntil] and [lastPaymentDate] are admin-only:
/// firestore.rules rejects client updates to them.
class Advertiser {
  const Advertiser({
    required this.uid,
    required this.username,
    required this.email,
    required this.businessName,
    required this.subscriptionStatus,
    required this.paidUntil,
    this.lastPaymentDate,
    required this.createdAt,
    this.membershipTier = MembershipTier.free,
    this.termsAccepted = false,
    this.termsStatus = '',
    this.termsAcceptedAt,
    this.termsVersion = '',
    this.passwordResetStatus = 'None',
    this.lastPasswordResetAt,
    this.greekEnabled = false,
    this.greekDetails = '',
    this.nonServices = const [],
  });

  final String uid;
  final String username; // unique; usernames/{username} doc maps it to uid
  final String email;
  final String businessName;
  final SubscriptionStatus subscriptionStatus;
  final DateTime paidUntil;
  final DateTime? lastPaymentDate;
  final DateTime createdAt;

  // Synced profile fields shown in Admin app
  final MembershipTier membershipTier;
  final bool termsAccepted;
  final String termsStatus;
  final DateTime? termsAcceptedAt;
  final String termsVersion;
  final String passwordResetStatus;
  final DateTime? lastPasswordResetAt;

  // Hidden "Greek" service block (only visible in advertiser dashboard,
  // admin app, and explicit "greek" search results)
  final bool greekEnabled;
  final String greekDetails;

  // Manual "Non-Services" list displayed on advertiser page
  final List<String> nonServices;

  /// True only when active AND paid-up at [now] — the public visibility gate.
  bool isPaidActiveAt(DateTime now) =>
      subscriptionStatus.isActive && paidUntil.isAfter(now);

  MembershipTier effectiveTierAt(DateTime now) =>
      isPaidActiveAt(now) ? MembershipTier.paid : membershipTier;

  int maxImagesAt(DateTime now) => isPaidActiveAt(now)
      ? ListingLimits.maxPaidImages
      : ListingLimits.maxFreeImages;

  factory Advertiser.fromMap(Map<String, dynamic> map) {
    final rawNonServices = map['nonServices'];
    final nonServices = rawNonServices is List
        ? rawNonServices.map((e) => e.toString()).toList()
        : const <String>[];
    return Advertiser(
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      businessName: map['businessName'] as String? ?? '',
      subscriptionStatus:
          SubscriptionStatus.fromString(map['subscriptionStatus']),
      paidUntil: dateTimeFrom(map['paidUntil']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      lastPaymentDate: dateTimeFrom(map['lastPaymentDate']),
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      membershipTier: MembershipTier.fromString(map['membershipTier']),
      termsAccepted: map['termsAccepted'] == true,
      termsStatus: map['termsStatus'] as String? ?? '',
      termsAcceptedAt: dateTimeFrom(map['termsAcceptedAt']),
      termsVersion: map['termsVersion'] as String? ?? '',
      passwordResetStatus: map['passwordResetStatus'] as String? ?? 'None',
      lastPasswordResetAt: dateTimeFrom(map['lastPasswordResetAt']),
      greekEnabled: map['greekEnabled'] == true,
      greekDetails: map['greekDetails'] as String? ?? '',
      nonServices: nonServices,
    );
  }

  /// DateTime values are accepted by cloud_firestore and stored as Timestamps.
  Map<String, dynamic> toMap() => {
        'uid': uid,
        'username': username,
        'email': email,
        'businessName': businessName,
        'subscriptionStatus': subscriptionStatus.storageValue,
        'paidUntil': paidUntil,
        'lastPaymentDate': lastPaymentDate,
        'createdAt': createdAt,
        'membershipTier': membershipTier.storageValue,
        'termsAccepted': termsAccepted,
        'termsStatus': termsStatus,
        'termsAcceptedAt': termsAcceptedAt,
        'termsVersion': termsVersion,
        'passwordResetStatus': passwordResetStatus,
        'lastPasswordResetAt': lastPasswordResetAt,
        'greekEnabled': greekEnabled,
        'greekDetails': greekDetails,
        'nonServices': nonServices,
      };

  Advertiser copyWith({
    String? businessName,
    SubscriptionStatus? subscriptionStatus,
    DateTime? paidUntil,
    DateTime? lastPaymentDate,
    MembershipTier? membershipTier,
    bool? termsAccepted,
    String? termsStatus,
    DateTime? termsAcceptedAt,
    String? termsVersion,
    String? passwordResetStatus,
    DateTime? lastPasswordResetAt,
    bool? greekEnabled,
    String? greekDetails,
    List<String>? nonServices,
  }) =>
      Advertiser(
        uid: uid,
        username: username,
        email: email,
        businessName: businessName ?? this.businessName,
        subscriptionStatus: subscriptionStatus ?? this.subscriptionStatus,
        paidUntil: paidUntil ?? this.paidUntil,
        lastPaymentDate: lastPaymentDate ?? this.lastPaymentDate,
        createdAt: createdAt,
        membershipTier: membershipTier ?? this.membershipTier,
        termsAccepted: termsAccepted ?? this.termsAccepted,
        termsStatus: termsStatus ?? this.termsStatus,
        termsAcceptedAt: termsAcceptedAt ?? this.termsAcceptedAt,
        termsVersion: termsVersion ?? this.termsVersion,
        passwordResetStatus: passwordResetStatus ?? this.passwordResetStatus,
        lastPasswordResetAt: lastPasswordResetAt ?? this.lastPasswordResetAt,
        greekEnabled: greekEnabled ?? this.greekEnabled,
        greekDetails: greekDetails ?? this.greekDetails,
        nonServices: nonServices ?? this.nonServices,
      );
}
