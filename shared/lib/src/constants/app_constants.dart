/// Firestore collection names — single source of truth for both apps.
abstract final class Collections {
  static const advertisers = 'advertisers';
  static const listings = 'listings';
  static const usernames = 'usernames';
  static const admins = 'admins';
  static const locations = 'locations';
}

/// Business limits mirrored in firestore.rules / storage.rules.
abstract final class ListingLimits {
  static const maxImages = 6;
  static const maxTitleLength = 200;
  static const maxDescriptionLength = 10000;
  static const maxServices = 30;
  static const maxImageBytes = 10 * 1024 * 1024; // 10 MB
}

/// Bundled SA locations asset (copied into each app by
/// tools/sync_locations.ps1 — the copy in shared/assets is canonical).
abstract final class Assets {
  static const saLocations = 'assets/south_africa_locations.json';
}
