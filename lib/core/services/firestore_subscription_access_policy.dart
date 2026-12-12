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
  /// Trial: unpaid trialExpiresAt / trialStartedAt / createdAt, or a legacy
  /// non-active `subscriptionDate` used as a 30-day trial start. Status
  /// `trial` with no usable timestamps is allowed for the first moments after
  /// signup before serverTimestamp resolves.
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

    final unpaid = subscriptionDate == null;
    final status = subscriptionStatus?.toLowerCase();

    final paidByExpiry = subscriptionExpiresAt != null &&
        now.isBefore(subscriptionExpiresAt);
    final paidActive = status == 'active' || paidByExpiry;

    final trialByExpiry =
        unpaid && trialExpiresAt != null && now.isBefore(trialExpiresAt);
    final trialByField = trialStartedAt != null &&
        now.isBefore(trialStartedAt.add(const Duration(days: trialDays)));
    final trialByCreated = unpaid &&
        createdAt != null &&
        now.isBefore(createdAt.add(const Duration(days: trialDays)));
    // Older trial builds wrote subscriptionDate as the trial start — never a
    // paid year unless status is active (handled above).
    final trialBySubDate = status != 'active' &&
        subscriptionExpiresAt == null &&
        subscriptionDate != null &&
        now.isBefore(subscriptionDate.add(const Duration(days: trialDays)));
    final trialByStatus = unpaid &&
        status == 'trial' &&
        trialStartedAt == null &&
        createdAt == null &&
        trialExpiresAt == null;

    return paidActive ||
        trialByExpiry ||
        trialByField ||
        trialByCreated ||
        trialBySubDate ||
        trialByStatus;
  }
}
