import '../constants/app_constants.dart';
import 'advertiser.dart';
import 'subscription_status.dart';

/// Membership tier for members (and mirrored onto advertisers).
enum MembershipTier {
  free,
  paid;

  String get storageValue => name;

  String get displayLabel =>
      this == MembershipTier.paid ? 'Paid Membership' : 'Free Membership';

  bool get isPaid => this == MembershipTier.paid;

  static MembershipTier fromString(Object? value) {
    if (value == 'paid') return MembershipTier.paid;
    return MembershipTier.free;
  }
}

/// Mirrors the `members/{uid}` Firestore document.
class MemberProfile {
  const MemberProfile({
    required this.uid,
    required this.username,
    required this.email,
    required this.membershipTier,
    required this.subscriptionStatus,
    required this.paidUntil,
    this.lastPaymentDate,
    required this.createdAt,
    this.termsAccepted = false,
    this.termsStatus = '',
    this.termsAcceptedAt,
    this.termsVersion = '',
    this.passwordResetStatus = 'None',
    this.lastPasswordResetAt,
  });

  final String uid;
  final String username;
  final String email;
  final MembershipTier membershipTier;
  final SubscriptionStatus subscriptionStatus;
  final DateTime paidUntil;
  final DateTime? lastPaymentDate;
  final DateTime createdAt;

  // Terms & Legal acceptance tracking
  final bool termsAccepted;
  final String termsStatus;
  final DateTime? termsAcceptedAt;
  final String termsVersion;

  // Password reset tracking synced to Admin
  final String passwordResetStatus;
  final DateTime? lastPasswordResetAt;

  /// True only when paid tier, active status, AND paidUntil > now.
  bool isPaidActiveAt(DateTime now) =>
      membershipTier.isPaid &&
      subscriptionStatus.isActive &&
      paidUntil.isAfter(now);

  int maxImagesAt(DateTime now) => isPaidActiveAt(now)
      ? ListingLimits.maxPaidImages
      : ListingLimits.maxFreeImages;

  factory MemberProfile.fromMap(Map<String, dynamic> map) {
    return MemberProfile(
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      membershipTier: MembershipTier.fromString(map['membershipTier']),
      subscriptionStatus:
          SubscriptionStatus.fromString(map['subscriptionStatus']),
      paidUntil: dateTimeFrom(map['paidUntil']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      lastPaymentDate: dateTimeFrom(map['lastPaymentDate']),
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      termsAccepted: map['termsAccepted'] == true,
      termsStatus: map['termsStatus'] as String? ?? '',
      termsAcceptedAt: dateTimeFrom(map['termsAcceptedAt']),
      termsVersion: map['termsVersion'] as String? ?? '',
      passwordResetStatus: map['passwordResetStatus'] as String? ?? 'None',
      lastPasswordResetAt: dateTimeFrom(map['lastPasswordResetAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'username': username,
        'email': email,
        'membershipTier': membershipTier.storageValue,
        'subscriptionStatus': subscriptionStatus.storageValue,
        'paidUntil': paidUntil,
        'lastPaymentDate': lastPaymentDate,
        'createdAt': createdAt,
        'termsAccepted': termsAccepted,
        'termsStatus': termsStatus,
        'termsAcceptedAt': termsAcceptedAt,
        'termsVersion': termsVersion,
        'passwordResetStatus': passwordResetStatus,
        'lastPasswordResetAt': lastPasswordResetAt,
      };
}
