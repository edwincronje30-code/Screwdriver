/// Firestore collection names — single source of truth for both apps.
abstract final class Collections {
  static const advertisers = 'advertisers';
  static const members = 'members';
  static const listings = 'listings';
  static const usernames = 'usernames';
  static const emails = 'emails';
  static const admins = 'admins';
  static const locations = 'locations';
  static const proofOfPayments = 'proof_of_payments';
  static const problemReports = 'problem_reports';
  static const passwordResetRequests = 'password_reset_requests';
  static const scamFlags = 'scam_flags';
  static const mailOutbox = 'mail_outbox';
  static const config = 'config';
  static const reviews = 'reviews';
  static const media = 'media';
  static const chunks = 'chunks';
  static const payments = 'payments';
}

/// Business limits mirrored in firestore.rules.
abstract final class ListingLimits {
  static const maxImages = 6; // Free tier default
  static const maxFreeImages = 6;
  static const maxPaidImages = 20;
  static const maxTitleLength = 200;
  static const maxDescriptionLength = 10000;
  static const maxServices = 30;
  static const maxNonServices = 30;
  static const maxGreekDetailsLength = 2000;
  static const maxReviewLength = 2000;
  static const maxImageBytes = 10 * 1024 * 1024; // 10 MB
  static const maxPdfBytes = 5 * 1024 * 1024; // 5 MB max Proof of Payment PDF
  static const maxInlineBase64PerDoc = 650 * 1024; // keep listing doc < 1 MiB
}

/// Global support, payment, and legal constants.
abstract final class SupportConfig {
  static const problemsEmail = 'salistings123problems@gmail.com';
  static const paymentsEmail = 'salistings123payments@gmail.com';
  static const supportEmail = 'salistings123support@gmail.com';

  static const supportLinkText = 'If you have a problem, contact us.';
  static const activationNotice =
      'Your membership will be activated within 24 hours after payment verification.';
  static const mailSentConfirmation = 'Mail sent.';
  static const termsAgreementStatus =
      'Read and Agreed to all Terms, Conditions & Legals.';
  static const termsVersion = 'v3-2026-12-29';

  /// Optional override via `--dart-define=MAILER_API_URL=https://...`
  static const mailerApiUrl = String.fromEnvironment('MAILER_API_URL');
}

/// Global theme palette constants.
abstract final class AppPalette {
  /// Default lilac background for guests and free members.
  static const int lilacBackground = 0xFFE6D5F7;

  /// Darker shade of lilac for logged-in active paid members/advertisers.
  static const int lilacPaidBackground = 0xFFC39BE6;

  /// Seed accent color matching the lilac theme.
  static const int seedColor = 0xFF6D3BA3;

  /// Alert colors for the scam flagging workflow.
  static const int scamRedAlert = 0xFFD32F2F;
  static const int scamPurpleAlert = 0xFF7B1FA2;
}

/// Bundled SA locations asset (copied into each app by
/// tools/sync_locations.ps1 — the copy in shared/assets is canonical).
abstract final class Assets {
  static const saLocations = 'assets/south_africa_locations.json';
}

/// Normalizes an email address into a safe Firestore document ID.
String emailToDocId(String email) {
  final normalized = email.trim().toLowerCase();
  return Uri.encodeComponent(normalized).replaceAll('.', '%2E');
}

/// Normalizes a username for consistent lookup and uniqueness.
String normalizeUsername(String username) => username.trim().toLowerCase();
