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
  });

  final String uid;
  final String username; // unique; usernames/{username} doc maps it to uid
  final String email;
  final String businessName;
  final SubscriptionStatus subscriptionStatus;
  final DateTime paidUntil;
  final DateTime? lastPaymentDate;
  final DateTime createdAt;

  /// True only when active AND paid-up at [now] — the public visibility gate.
  bool isPaidActiveAt(DateTime now) =>
      subscriptionStatus.isActive && paidUntil.isAfter(now);

  factory Advertiser.fromMap(Map<String, dynamic> map) {
    return Advertiser(
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      businessName: map['businessName'] as String? ?? '',
      subscriptionStatus:
          SubscriptionStatus.fromString(map['subscriptionStatus']),
      paidUntil: dateTimeFrom(map['paidUntil']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      lastPaymentDate: dateTimeFrom(map['lastPaymentDate']),
      createdAt: dateTimeFrom(map['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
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
      };

  Advertiser copyWith({
    String? businessName,
    SubscriptionStatus? subscriptionStatus,
    DateTime? paidUntil,
    DateTime? lastPaymentDate,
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
      );
}
