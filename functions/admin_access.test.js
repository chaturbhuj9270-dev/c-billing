const test = require("node:test");
const assert = require("node:assert/strict");
const {
  classifyAdminAccess,
  cashExpiryBaseMs,
  restoreStatusAfterRevoke,
  previousStatusForRevoke,
  shouldRewriteExpiryAsTimestamp,
} = require("./admin_access");

const now = Date.parse("2026-06-15T00:00:00.000Z");
const future = new Date("2027-01-01T00:00:00.000Z");
const past = new Date("2026-01-01T00:00:00.000Z");

test("inactive hard-denies even with leftover paid expiry", () => {
  const result = classifyAdminAccess(
    { subscriptionStatus: "Inactive", subscriptionExpiresAt: future },
    now
  );
  assert.equal(result.bucket, "inactive");
  assert.equal(result.allowed, false);
});

test("paid expiry in the future is active", () => {
  const result = classifyAdminAccess(
    { subscriptionStatus: "active", subscriptionExpiresAt: future },
    now
  );
  assert.equal(result.bucket, "active");
  assert.equal(result.allowed, true);
});

test("expired paid window is expired", () => {
  const result = classifyAdminAccess(
    { subscriptionStatus: "active", subscriptionExpiresAt: past },
    now
  );
  assert.equal(result.bucket, "expired");
  assert.equal(result.allowed, false);
});

test("legacy trial is trial and does not grant access", () => {
  const result = classifyAdminAccess(
    { subscriptionStatus: "trial", trialStartedAt: new Date("2026-06-01") },
    now
  );
  assert.equal(result.bucket, "trial");
  assert.equal(result.allowed, false);
});

test("cash renew extends from remaining paid expiry", () => {
  const base = cashExpiryBaseMs(
    { subscriptionStatus: "active", subscriptionExpiresAt: future },
    now
  );
  assert.equal(base, future.getTime());
});

test("cash activate after expiry starts from now", () => {
  const base = cashExpiryBaseMs(
    { subscriptionStatus: "active", subscriptionExpiresAt: past },
    now
  );
  assert.equal(base, now);
});

test("restore keeps paid access when expiry remains", () => {
  assert.equal(
    restoreStatusAfterRevoke(
      {
        subscriptionStatus: "inactive",
        subscriptionExpiresAt: future,
        adminPreviousSubscriptionStatus: "active",
      },
      now
    ),
    "active"
  );
});

test("restore does not invent a paid year after expiry", () => {
  assert.equal(
    restoreStatusAfterRevoke(
      {
        subscriptionStatus: "inactive",
        subscriptionExpiresAt: past,
        adminPreviousSubscriptionStatus: "active",
      },
      now
    ),
    "inactive"
  );
});

test("restore returns legacy trial when that was the previous status", () => {
  assert.equal(
    restoreStatusAfterRevoke(
      {
        subscriptionStatus: "inactive",
        adminPreviousSubscriptionStatus: "trial",
      },
      now
    ),
    "trial"
  );
});

test("revoke remembers non-inactive status", () => {
  assert.equal(previousStatusForRevoke({ subscriptionStatus: "active" }), "active");
  assert.equal(
    previousStatusForRevoke({
      subscriptionStatus: "inactive",
      adminPreviousSubscriptionStatus: "trial",
    }),
    "trial"
  );
});

test("ISO expiry strings must be rewritten as Firestore Timestamps", () => {
  assert.equal(shouldRewriteExpiryAsTimestamp("2027-12-20T12:16:06.561Z"), true);
  assert.equal(shouldRewriteExpiryAsTimestamp(future), true);
  assert.equal(
    shouldRewriteExpiryAsTimestamp({ toDate: () => future }),
    false
  );
  assert.equal(shouldRewriteExpiryAsTimestamp(null), false);
  assert.equal(shouldRewriteExpiryAsTimestamp("not-a-date"), false);
});
