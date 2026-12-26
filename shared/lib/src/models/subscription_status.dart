/// Subscription state stored on the `advertisers` document.
/// Only an admin (admin app / Admin SDK / Cloud Function) may change this.
enum SubscriptionStatus {
  active,
  expired,
  blocked;

  String get storageValue => name;

  bool get isActive => this == SubscriptionStatus.active;

  static SubscriptionStatus fromString(Object? value) {
    for (final status in values) {
      if (status.storageValue == value) return status;
    }
    return SubscriptionStatus.expired; // fail closed
  }
}
