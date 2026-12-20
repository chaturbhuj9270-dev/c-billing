/**
 * Pure helpers for the C-Billing admin panel.
 * Access rules match resolveSubscriptionAccess / FirestoreSubscriptionAccessPolicy:
 * inactive is a hard deny; trial timestamps never grant paid access;
 * subscriptionStatus "active" or a future subscriptionExpiresAt is paid.
 */

function toDate(value) {
  if (!value) return null;
  if (value.toDate) return value.toDate();
  if (value instanceof Date) return value;
  if (typeof value === "string") {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  return null;
}

/// Firestore rules allow shop writes only when subscriptionExpiresAt is a
/// Timestamp. ISO strings / Date values still parse in Functions and the app,
/// so access can look paid while shop_details writes fail permission-denied.
function isFirestoreTimestamp(value) {
  return !!value && typeof value.toDate === "function";
}

function shouldRewriteExpiryAsTimestamp(value) {
  if (value == null || isFirestoreTimestamp(value)) return false;
  return toDate(value) != null;
}

function statusNorm(data) {
  return String(data?.subscriptionStatus || "").toLowerCase();
}

function isInactiveStatus(data) {
  return statusNorm(data) === "inactive";
}

function paidExpiresAt(data, subscriptionDays = 365) {
  const stored = toDate(data?.subscriptionExpiresAt);
  if (stored) return stored;
  if (statusNorm(data) !== "active") return null;
  const start =
    toDate(data?.subscriptionDate) ||
    toDate(data?.trialStartedAt) ||
    toDate(data?.createdAt);
  if (!start) return null;
  return new Date(start.getTime() + subscriptionDays * 86400000);
}

/**
 * Admin list/filter bucket: inactive | active | expired | trial
 * Unpaid new signups use status inactive.
 */
function classifyAdminAccess(data = {}, nowMs = Date.now(), subscriptionDays = 365) {
  if (isInactiveStatus(data)) {
    return {
      bucket: "inactive",
      allowed: false,
      expiresAt: null,
      remainingDays: 0,
    };
  }

  const expires = paidExpiresAt(data, subscriptionDays);
  if (expires) {
    const allowed = nowMs < expires.getTime();
    return {
      bucket: allowed ? "active" : "expired",
      allowed,
      expiresAt: expires,
      remainingDays: allowed
        ? Math.ceil((expires.getTime() - nowMs) / 86400000)
        : 0,
    };
  }

  if (statusNorm(data) === "active") {
    return {
      bucket: "active",
      allowed: true,
      expiresAt: null,
      remainingDays: 0,
    };
  }

  if (statusNorm(data) === "trial") {
    return {
      bucket: "trial",
      allowed: false,
      expiresAt: null,
      remainingDays: 0,
    };
  }

  return {
    bucket: "inactive",
    allowed: false,
    expiresAt: null,
    remainingDays: 0,
  };
}

function cashExpiryBaseMs(data = {}, nowMs = Date.now(), subscriptionDays = 365) {
  const expires = paidExpiresAt(data, subscriptionDays);
  if (expires && nowMs < expires.getTime()) {
    return expires.getTime();
  }
  return nowMs;
}

/**
 * Restore after admin revoke. Never invents a paid year.
 * Paid window still open -> active. Legacy trial -> trial. Else inactive.
 */
function restoreStatusAfterRevoke(data = {}, nowMs = Date.now(), subscriptionDays = 365) {
  const expires = paidExpiresAt(data, subscriptionDays);
  if (expires && nowMs < expires.getTime()) return "active";
  if (statusNorm({ subscriptionStatus: data.adminPreviousSubscriptionStatus }) === "trial") {
    return "trial";
  }
  if (statusNorm(data) === "trial") return "trial";
  return "inactive";
}

function previousStatusForRevoke(data = {}) {
  const current = statusNorm(data);
  if (current && current !== "inactive") return current;
  const previous = String(data.adminPreviousSubscriptionStatus || "").toLowerCase();
  return previous || "inactive";
}

module.exports = {
  toDate,
  classifyAdminAccess,
  cashExpiryBaseMs,
  restoreStatusAfterRevoke,
  previousStatusForRevoke,
  paidExpiresAt,
  isInactiveStatus,
  isFirestoreTimestamp,
  shouldRewriteExpiryAsTimestamp,
};
