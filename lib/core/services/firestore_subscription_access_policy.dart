/// Pure Dart mirror of `hasActiveSubscription` / `creatingInactiveSubscription`
/// in `firestore.rules`. Regression tests keep rule intent aligned with the
/// signup + first-time shop-details write path.
///
/// Timestamps are non-null [DateTime] values (rules: `is timestamp`).
/// Missing fields are `null`. Explicit Firestore `null` on `subscriptionDate`
/// is unpaid, matching `isUnpaid` in rules.
class FirestoreSubscriptionAccessPolicy {
  FirestoreSubscriptionAccessPolicy._();

  static const trialDays = 30;
  static const paidDays = 365;

  /// Mirrors `creatingInactiveSubscription()` — new owner profiles must not
  /// invent a paid `subscriptionDate`.
  static bool allowsOwnerProfileCreate({
    required bool hasSubscriptionDateKey,
    DateTime? subscriptionDate,
    String? subscriptionStatus,
    bool hasSubscriptionExpiresAt = false,
    bool hasTrialExpiresAt = false,
  }) {
    final noPaid = !hasSubscriptionDateKey || subscriptionDate == null;
    final statusOk = subscriptionStatus == null ||
        subscriptionStatus == 'inactive' ||
        subscriptionStatus == 'trial';
    final noServerExpiry = !hasSubscriptionExpiresAt && !hasTrialExpiresAt;
    return noPaid && statusOk && noServerExpiry;
  }

  /// True when admin revoked access (`inactive`, any casing).
  static bool isInactiveStatus(String? subscriptionStatus) =>
      subscriptionStatus?.toLowerCase() == 'inactive';

  /// Mirrors `hasActiveSubscriptionData` after `exists(users/{uid})`.
  ///
  /// Paid: `subscriptionExpiresAt` still valid, or status `active`.
  /// Trial timestamps (`trialExpiresAt` / `trialStartedAt` / `createdAt` /
  /// legacy non-active `subscriptionDate`) do NOT grant access.
  ///
  /// Status `inactive` (any casing) is a hard deny and beats leftover expiry
  /// fields (admin revoke in the console).
  static bool hasActiveSubscriptionData({
    required DateTime now,
    DateTime? subscriptionExpiresAt,
    DateTime? subscriptionDate,
    DateTime? trialExpiresAt,
    DateTime? trialStartedAt,
    DateTime? createdAt,
    String? subscriptionStatus,
  }) {
    if (isInactiveStatus(subscriptionStatus)) return false;

    final status = subscriptionStatus?.toLowerCase();

    final paidByExpiry = subscriptionExpiresAt != null &&
        now.isBefore(subscriptionExpiresAt);
    final paidActive = status == 'active' || paidByExpiry;

    return paidActive;
  }
}
