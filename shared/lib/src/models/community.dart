import 'advertiser.dart';

/// User rating & comment on an Advertiser page (`advertisers/{uid}/reviews/{id}`).
class ListingReview {
  const ListingReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.authorName,
    this.authorUid,
    required this.createdAt,
  });

  final String id;
  final int rating; // 1..5
  final String comment;
  final String authorName;
  final String? authorUid;
  final DateTime createdAt;

  factory ListingReview.fromMap(String id, Map<String, dynamic> map) {
    final rawRating = (map['rating'] as num?)?.toInt() ?? 5;
    return ListingReview(
      id: id,
      rating: rawRating.clamp(1, 5),
      comment: map['comment'] as String? ?? '',
      authorName: map['authorName'] as String? ?? 'Anonymous',
      authorUid: map['authorUid'] as String?,
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toMap() => {
        'rating': rating,
        'comment': comment,
        'authorName': authorName,
        if (authorUid != null) 'authorUid': authorUid,
        'createdAt': createdAt,
      };
}

/// Scam flag workflow status:
/// - [flagged]: raised by a user -> flashing RED alert in Admin app.
/// - [advertiserResponded]: advertiser reviewed & responded -> flashing PURPLE alert.
/// - [resolved]: cleared/reviewed by admin.
enum ScamFlagStatus {
  flagged('flagged'),
  advertiserResponded('advertiser_responded'),
  resolved('resolved');

  const ScamFlagStatus(this.storageValue);
  final String storageValue;

  static ScamFlagStatus fromString(Object? value) {
    for (final s in values) {
      if (s.storageValue == value) return s;
    }
    return ScamFlagStatus.flagged;
  }
}

/// Document in `scam_flags/{flagId}`.
class ScamFlag {
  const ScamFlag({
    required this.id,
    required this.advertiserUid,
    this.advertiserUsername = '',
    this.advertiserBusinessName = '',
    this.listingId = '',
    this.listingTitle = '',
    this.reason = '',
    this.reporterUid,
    this.reporterName = '',
    required this.status,
    required this.createdAt,
    this.advertiserResponse = '',
    this.advertiserRespondedAt,
    this.resolvedAt,
    this.resolvedByUid,
  });

  final String id;
  final String advertiserUid;
  final String advertiserUsername;
  final String advertiserBusinessName;
  final String listingId;
  final String listingTitle;
  final String reason;
  final String? reporterUid;
  final String reporterName;
  final ScamFlagStatus status;
  final DateTime createdAt;
  final String advertiserResponse;
  final DateTime? advertiserRespondedAt;
  final DateTime? resolvedAt;
  final String? resolvedByUid;

  bool get isFlashingRed => status == ScamFlagStatus.flagged;
  bool get isFlashingPurple => status == ScamFlagStatus.advertiserResponded;

  factory ScamFlag.fromMap(String id, Map<String, dynamic> map) {
    return ScamFlag(
      id: id,
      advertiserUid: map['advertiserUid'] as String? ?? '',
      advertiserUsername: map['advertiserUsername'] as String? ?? '',
      advertiserBusinessName: map['advertiserBusinessName'] as String? ?? '',
      listingId: map['listingId'] as String? ?? '',
      listingTitle: map['listingTitle'] as String? ?? '',
      reason: map['reason'] as String? ?? '',
      reporterUid: map['reporterUid'] as String?,
      reporterName: map['reporterName'] as String? ?? '',
      status: ScamFlagStatus.fromString(map['status']),
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      advertiserResponse: map['advertiserResponse'] as String? ?? '',
      advertiserRespondedAt: dateTimeFrom(map['advertiserRespondedAt']),
      resolvedAt: dateTimeFrom(map['resolvedAt']),
      resolvedByUid: map['resolvedByUid'] as String?,
    );
  }
}

/// Uploaded PDF Proof of Payment (`proof_of_payments/{id}`).
class ProofOfPayment {
  const ProofOfPayment({
    required this.id,
    required this.uid,
    required this.username,
    required this.email,
    required this.accountType,
    required this.fileName,
    required this.pdfSizeBytes,
    this.chunkCount = 0,
    this.inlinePdfBase64,
    this.status = 'pending',
    required this.createdAt,
    this.reviewedAt,
    this.reviewedByUid,
    this.note = '',
    this.eftCheckboxAccepted = false,
  });

  final String id;
  final String uid;
  final String username;
  final String email;
  final String accountType; // 'member' or 'advertiser'
  final String fileName;
  final int pdfSizeBytes;
  final int chunkCount;
  final String? inlinePdfBase64;
  final String status; // 'pending' | 'approved' | 'rejected'
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedByUid;
  final String note;
  final bool eftCheckboxAccepted;

  factory ProofOfPayment.fromMap(String id, Map<String, dynamic> map) {
    return ProofOfPayment(
      id: id,
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      accountType: map['accountType'] as String? ?? 'member',
      fileName: map['fileName'] as String? ?? 'proof_of_payment.pdf',
      pdfSizeBytes: (map['pdfSizeBytes'] as num?)?.toInt() ?? 0,
      chunkCount: (map['chunkCount'] as num?)?.toInt() ?? 0,
      inlinePdfBase64: map['inlinePdfBase64'] as String?,
      status: map['status'] as String? ?? 'pending',
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      reviewedAt: dateTimeFrom(map['reviewedAt']),
      reviewedByUid: map['reviewedByUid'] as String?,
      note: map['note'] as String? ?? '',
      eftCheckboxAccepted: map['eftCheckboxAccepted'] == true,
    );
  }
}

/// Contact / Problem report (`problem_reports/{id}`).
class ProblemReport {
  const ProblemReport({
    required this.id,
    required this.username,
    required this.registeredEmail,
    required this.message,
    this.userUid,
    this.status = 'open',
    required this.createdAt,
  });

  final String id;
  final String username;
  final String registeredEmail;
  final String message;
  final String? userUid;
  final String status;
  final DateTime createdAt;

  factory ProblemReport.fromMap(String id, Map<String, dynamic> map) {
    return ProblemReport(
      id: id,
      username: map['username'] as String? ?? '',
      registeredEmail: map['registeredEmail'] as String? ?? '',
      message: map['message'] as String? ?? '',
      userUid: map['userUid'] as String?,
      status: map['status'] as String? ?? 'open',
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Password reset audit entry (`password_reset_requests/{id}`).
class PasswordResetRequest {
  const PasswordResetRequest({
    required this.id,
    required this.uid,
    required this.username,
    required this.email,
    required this.accountType,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String uid;
  final String username;
  final String email;
  final String accountType;
  final String status; // 'sent' | 'queued' | 'pending'
  final DateTime createdAt;

  factory PasswordResetRequest.fromMap(String id, Map<String, dynamic> map) {
    return PasswordResetRequest(
      id: id,
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      accountType: map['accountType'] as String? ?? 'member',
      status: map['status'] as String? ?? 'pending',
      createdAt: dateTimeFrom(map['createdAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
