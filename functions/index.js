/**
 * Subscription payment Cloud Functions (Google Play Billing).
 *
 * Play Billing secrets:
 *   firebase functions:secrets:set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
 *   (Paste the full Play Console linked service-account JSON)
 *
 * Deploy:
 *   firebase deploy --only functions,firestore:rules
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineString } = require("firebase-functions/params");
const { google } = require("googleapis");
const { initializeApp } = require("firebase-admin/app");
const {
  getFirestore,
  Timestamp,
  FieldValue,
} = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const {
  classifyAdminAccess,
  cashExpiryBaseMs,
  restoreStatusAfterRevoke,
  previousStatusForRevoke,
  shouldRewriteExpiryAsTimestamp,
} = require("./admin_access");
const { normalizeCashTransaction } = require("./cash_payment");

initializeApp();

const db = getFirestore();

/** Secret name for Play Billing (bound only on verifyPlayPurchase). */
const PLAY_SERVICE_ACCOUNT_SECRET = "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON";

// Defaults used only until `app_config/subscription` is seeded / updated.
// amount = original list price; offerAmount charged when offerEnabled is true.
const DEFAULT_SUBSCRIPTION_PRICING = {
  amount: 9999,
  offerAmount: 7999,
  offerEnabled: true,
  currency: "INR",
  durationDays: 365,
};
const STALE_SUBSCRIPTION_OFFER_AMOUNTS = new Set([3999, 4999]);
const SUBSCRIPTION_DAYS = DEFAULT_SUBSCRIPTION_PRICING.durationDays;
const PLAY_YEARLY_PRODUCT_ID = "cbilling_yearly";
const PLAY_PACKAGE_NAME = "com.cbilling.app";

/** Server clock + N days → Firestore Timestamp (authoritative expiry). */
function expiryTimestampFrom(baseMs, days) {
  return Timestamp.fromMillis(
    baseMs + days * 24 * 60 * 60 * 1000
  );
}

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

/**
 * Resolve access from user doc using **server time**.
 * Prefers stored subscriptionExpiresAt (written only by Functions).
 * Trial timestamps never grant access.
 */
async function resolveSubscriptionAccess(uid, userRef, data) {
  const serverNowMs = Date.now();
  const serverNow = new Date(serverNowMs);
  const patch = {};

  // Admin revoke: Inactive is a hard deny and beats leftover expiry fields.
  const statusNorm = String(data.subscriptionStatus || "").toLowerCase();
  if (statusNorm === "inactive") {
    return {
      allowed: false,
      status: "inactive",
      source: "revoked",
      expiresAt: null,
      serverNow: serverNow.toISOString(),
      remainingDays: 0,
    };
  }

  let subDate = toDate(data.subscriptionDate);
  let paidExpires = toDate(data.subscriptionExpiresAt);
  // Console / legacy grant: status "active" but subscriptionDate never set.
  // Treat as a paid year.
  if (!subDate && !paidExpires && statusNorm === "active") {
    subDate =
      toDate(data.trialStartedAt) || toDate(data.createdAt) || serverNow;
    patch.subscriptionDate = Timestamp.fromDate(subDate);
  }
  // Older trial builds also wrote subscriptionDate as the trial start, so it
  // only means a paid year when the status says "active".
  if (subDate && !paidExpires && statusNorm === "active") {
    paidExpires = new Date(subDate.getTime() + SUBSCRIPTION_DAYS * 86400000);
    patch.subscriptionExpiresAt = Timestamp.fromDate(paidExpires);
  }
  // Rules require a Timestamp. Rewrite legacy ISO / Date expiry so the next
  // shop_details save is not permission-denied after a paid login.
  if (paidExpires && shouldRewriteExpiryAsTimestamp(data.subscriptionExpiresAt)) {
    patch.subscriptionExpiresAt = Timestamp.fromDate(paidExpires);
  }
  if (statusNorm === "active" && data.subscriptionStatus !== "active") {
    patch.subscriptionStatus = "active";
  }

  if (paidExpires) {
    if (Object.keys(patch).length) {
      await userRef.set(patch, { merge: true });
    }
    const allowed = serverNowMs < paidExpires.getTime();
    return {
      allowed,
      status: allowed ? "active" : "expired",
      source: "paid",
      expiresAt: paidExpires.toISOString(),
      serverNow: serverNow.toISOString(),
      remainingDays: allowed
        ? Math.ceil((paidExpires.getTime() - serverNowMs) / 86400000)
        : 0,
    };
  }

  return {
    allowed: false,
    status: "none",
    source: "none",
    expiresAt: null,
    serverNow: serverNow.toISOString(),
    remainingDays: 0,
  };
}

function parsePositiveNumber(value, fallback) {
  const n = Number(value);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

function parseOfferEnabled(value, fallback = true) {
  if (typeof value === "boolean") return value;
  if (typeof value === "string") {
    const normalized = value.trim().toLowerCase();
    if (["true", "1", "yes", "y"].includes(normalized)) return true;
    if (["false", "0", "no", "n"].includes(normalized)) return false;
  }
  if (typeof value === "number") return value !== 0;
  return fallback;
}

/**
 * Source of truth for Play Billing / app display prices.
 * Edit in Firestore: app_config/subscription
 * ({ amount, offerAmount, offerEnabled, currency, durationDays })
 *
 * Legacy docs with { amount, regularAmount } are mapped automatically.
 */
function normalizeSubscriptionPricing(data = {}) {
  const durationDays = parsePositiveNumber(
    data.durationDays,
    DEFAULT_SUBSCRIPTION_PRICING.durationDays
  );
  const currency =
    typeof data.currency === "string" && data.currency.trim()
      ? data.currency.trim().toUpperCase()
      : DEFAULT_SUBSCRIPTION_PRICING.currency;

  const hasOfferAmount = data.offerAmount != null && data.offerAmount !== "";
  const hasLegacyRegular =
    data.regularAmount != null && data.regularAmount !== "";

  let amount;
  let offerAmount;
  let offerEnabled;

  if (hasOfferAmount) {
    // New schema: amount = original, offerAmount = offer price.
    amount = parsePositiveNumber(data.amount, DEFAULT_SUBSCRIPTION_PRICING.amount);
    offerAmount = parsePositiveNumber(
      data.offerAmount,
      DEFAULT_SUBSCRIPTION_PRICING.offerAmount
    );
    offerEnabled = parseOfferEnabled(
      data.offerEnabled,
      DEFAULT_SUBSCRIPTION_PRICING.offerEnabled
    );
  } else if (hasLegacyRegular) {
    // Legacy: amount was charge price, regularAmount was list price.
    amount = parsePositiveNumber(
      data.regularAmount,
      DEFAULT_SUBSCRIPTION_PRICING.amount
    );
    offerAmount = parsePositiveNumber(
      data.amount,
      DEFAULT_SUBSCRIPTION_PRICING.offerAmount
    );
    offerEnabled = parseOfferEnabled(data.offerEnabled, true);
  } else {
    amount = parsePositiveNumber(data.amount, DEFAULT_SUBSCRIPTION_PRICING.amount);
    offerAmount = amount;
    offerEnabled = parseOfferEnabled(data.offerEnabled, false);
  }

  const payableAmount =
    offerEnabled && offerAmount > 0 ? offerAmount : amount;

  return {
    amount,
    offerAmount,
    offerEnabled,
    payableAmount,
    currency,
    durationDays,
    // Keep for older clients that still read regularAmount.
    regularAmount: amount,
  };
}

async function loadSubscriptionPricing() {
  const ref = db.collection("app_config").doc("subscription");
  const snap = await ref.get();

  if (!snap.exists) {
    await ref.set({
      amount: DEFAULT_SUBSCRIPTION_PRICING.amount,
      offerAmount: DEFAULT_SUBSCRIPTION_PRICING.offerAmount,
      offerEnabled: DEFAULT_SUBSCRIPTION_PRICING.offerEnabled,
      currency: DEFAULT_SUBSCRIPTION_PRICING.currency,
      durationDays: DEFAULT_SUBSCRIPTION_PRICING.durationDays,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return normalizeSubscriptionPricing(DEFAULT_SUBSCRIPTION_PRICING);
  }

  const data = snap.data() || {};
  // Price bump: migrate stale offer docs (3999 / 4999) to current defaults
  // (offer ₹7999, list ₹9999).
  if (STALE_SUBSCRIPTION_OFFER_AMOUNTS.has(Number(data.offerAmount))) {
    const migrated = {
      ...data,
      amount: DEFAULT_SUBSCRIPTION_PRICING.amount,
      offerAmount: DEFAULT_SUBSCRIPTION_PRICING.offerAmount,
      offerEnabled: DEFAULT_SUBSCRIPTION_PRICING.offerEnabled,
      updatedAt: FieldValue.serverTimestamp(),
    };
    await ref.set(
      {
        amount: DEFAULT_SUBSCRIPTION_PRICING.amount,
        offerAmount: DEFAULT_SUBSCRIPTION_PRICING.offerAmount,
        offerEnabled: DEFAULT_SUBSCRIPTION_PRICING.offerEnabled,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return normalizeSubscriptionPricing(migrated);
  }

  return normalizeSubscriptionPricing(data);
}

async function activateSubscription(uid, orderId, orderData = {}) {
  const now = FieldValue.serverTimestamp();
  // Expiry is computed on the server clock — clients never decide the end date.
  const subscriptionExpiresAt = expiryTimestampFrom(Date.now(), SUBSCRIPTION_DAYS);
  const userRef = db.collection("users").doc(uid);
  const paymentRef = userRef.collection("subscription_payments").doc(orderId);
  const provider = orderData.provider || "play";
  const pricing = await loadSubscriptionPricing();
  const amountFromOrder = Number(
    orderData.amount ?? orderData.order_amount ?? NaN
  );
  const amount =
    Number.isFinite(amountFromOrder) && amountFromOrder > 0
      ? amountFromOrder
      : pricing.payableAmount;
  const currency =
    (typeof orderData.currency === "string" && orderData.currency) ||
    (typeof orderData.order_currency === "string" && orderData.order_currency) ||
    pricing.currency;

  await db.runTransaction(async (tx) => {
    const paymentSnap = await tx.get(paymentRef);
    if (paymentSnap.exists && paymentSnap.data()?.status === "PAID") {
      return; // already activated
    }

    tx.set(
      paymentRef,
      {
        orderId,
        amount,
        currency,
        status: "PAID",
        provider,
        productId: orderData.productId || PLAY_YEARLY_PRODUCT_ID,
        purchaseToken: orderData.purchaseToken || null,
        cashfreeOrderStatus: orderData.order_status || null,
        paymentSessionId: orderData.payment_session_id || null,
        playSubscriptionState: orderData.playSubscriptionState || null,
        updatedAt: now,
        paidAt: now,
        expiresAt: subscriptionExpiresAt,
      },
      { merge: true }
    );

    tx.set(
      userRef,
      {
        subscriptionDate: now,
        subscriptionExpiresAt,
        lastSubscriptionUpdate: now,
        lastSubscriptionOrderId: orderId,
        subscriptionStatus: "active",
        subscriptionProvider: provider,
      },
      { merge: true }
    );
  });

  return subscriptionExpiresAt.toDate().toISOString();
}

function getPlayAuthClient() {
  const raw = process.env[PLAY_SERVICE_ACCOUNT_SECRET];
  if (!raw) {
    throw new HttpsError(
      "failed-precondition",
      "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON secret is not configured"
    );
  }

  let credentials;
  try {
    credentials = JSON.parse(raw);
  } catch (_) {
    throw new HttpsError(
      "failed-precondition",
      "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON is not valid JSON"
    );
  }

  // Reject placeholder / incomplete SA keys (must have private_key + client_email).
  const privateKey = credentials?.private_key;
  const clientEmail = credentials?.client_email;
  if (
    !privateKey ||
    typeof privateKey !== "string" ||
    !privateKey.includes("BEGIN PRIVATE KEY") ||
    !clientEmail ||
    typeof clientEmail !== "string" ||
    !clientEmail.includes("@") ||
    credentials?.project_id === "placeholder"
  ) {
    throw new HttpsError(
      "failed-precondition",
      "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON is a placeholder. Set a real Play API service account JSON (with private_key and client_email) and grant it Play Console access."
    );
  }

  return new google.auth.GoogleAuth({
    credentials,
    scopes: ["https://www.googleapis.com/auth/androidpublisher"],
  });
}

async function verifyGooglePlayPurchase({
  packageName,
  productId,
  purchaseToken,
}) {
  const auth = getPlayAuthClient();
  const androidpublisher = google.androidpublisher({ version: "v3", auth });

  // Prefer subscriptionsv2 (Play Billing subscriptions).
  try {
    const subRes = await androidpublisher.purchases.subscriptionsv2.get({
      packageName,
      token: purchaseToken,
    });
    const data = subRes.data || {};
    const state = String(data.subscriptionState || "");
    const lineItems = data.lineItems || [];
    const productIds = lineItems
      .map((item) => item.productId)
      .filter(Boolean);

    const productMatches =
      productIds.length === 0 || productIds.includes(productId);
    const active =
      state === "SUBSCRIPTION_STATE_ACTIVE" ||
      state === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD";

    if (!productMatches) {
      throw new HttpsError(
        "failed-precondition",
        `Purchase product mismatch. Expected ${productId}`
      );
    }
    if (!active) {
      throw new HttpsError(
        "failed-precondition",
        `Subscription not active (state: ${state || "unknown"})`
      );
    }

    return {
      kind: "subscription",
      playSubscriptionState: state,
      raw: data,
    };
  } catch (error) {
    // Fallback: one-time / non-subscription managed product.
    if (error instanceof HttpsError) throw error;

    try {
      const productRes = await androidpublisher.purchases.products.get({
        packageName,
        productId,
        token: purchaseToken,
      });
      const data = productRes.data || {};
      const purchaseState = Number(data.purchaseState);
      // 0 = purchased
      if (purchaseState !== 0) {
        throw new HttpsError(
          "failed-precondition",
          `Play product not purchased (state: ${purchaseState})`
        );
      }
      return {
        kind: "product",
        playSubscriptionState: "PURCHASED",
        raw: data,
      };
    } catch (productError) {
      if (productError instanceof HttpsError) throw productError;
      console.error("Play verification failed", error, productError);
      throw new HttpsError(
        "failed-precondition",
        productError?.message ||
          error?.message ||
          "Google Play purchase verification failed"
      );
    }
  }
}

/**
 * Callable: verify Google Play purchase token and activate yearly subscription.
 */
exports.verifyPlayPurchase = onCall(
  {
    secrets: [PLAY_SERVICE_ACCOUNT_SECRET],
    region: "asia-south1",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    const uid = request.auth.uid;
    const productId = request.data?.productId || PLAY_YEARLY_PRODUCT_ID;
    const purchaseToken = request.data?.purchaseToken;
    const packageName = request.data?.packageName || PLAY_PACKAGE_NAME;
    const source = request.data?.source || "google_play";

    if (!purchaseToken || typeof purchaseToken !== "string") {
      throw new HttpsError("invalid-argument", "purchaseToken is required");
    }
    if (productId !== PLAY_YEARLY_PRODUCT_ID) {
      throw new HttpsError("invalid-argument", "Unsupported productId");
    }

    if (source === "app_store") {
      // iOS StoreKit verification can be added later; activate with token record for now
      // only after App Store server verification is wired.
      throw new HttpsError(
        "unimplemented",
        "App Store purchase verification is not configured yet. Use Google Play on Android."
      );
    }

    const verified = await verifyGooglePlayPurchase({
      packageName,
      productId,
      purchaseToken,
    });

    // Stable doc id from token (Firestore doc ids max ~1500 chars; tokens are shorter).
    const orderId = `play_${purchaseToken.slice(0, 80)}`;

    const expiresAt = await activateSubscription(uid, orderId, {
      provider: "google_play",
      productId,
      purchaseToken,
      playSubscriptionState: verified.playSubscriptionState,
    });

    return {
      success: true,
      status: "ACTIVE",
      orderId,
      productId,
      expiresAt,
      message: "Google Play subscription activated for 1 year",
    };
  }
);

/**
 * Callable: return current subscription pricing from Firestore.
 * Seeds app_config/subscription with defaults on first call.
 */
exports.getSubscriptionPricing = onCall(
  {
    region: "asia-south1",
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Login required.");
    }
    const pricing = await loadSubscriptionPricing();
    return {
      amount: pricing.amount,
      offerAmount: pricing.offerAmount,
      offerEnabled: pricing.offerEnabled,
      payableAmount: pricing.payableAmount,
      // Legacy alias for older app builds.
      regularAmount: pricing.amount,
      currency: pricing.currency,
      durationDays: pricing.durationDays,
    };
  }
);

/**
 * Callable: server-authoritative subscription check.
 * Returns expiresAt from Cloud Functions clock — clients must not invent this date.
 *
 * Response:
 *   { allowed, status, source, expiresAt, serverNow, remainingDays }
 */
exports.getSubscriptionAccess = onCall(
  { region: "asia-south1" },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    // Shop owners: own uid. Employees: tenant owner carries the subscription.
    const ownerId =
      (typeof request.auth.token?.tenantOwnerId === "string" &&
        request.auth.token.tenantOwnerId) ||
      request.auth.uid;

    const userRef = db.collection("users").doc(ownerId);
    const snap = await userRef.get();
    if (!snap.exists) {
      // Brand-new account — unpaid until a paid subscription is activated.
      await userRef.set(
        {
          subscriptionStatus: "inactive",
          subscriptionDate: null,
        },
        { merge: true }
      );
      return {
        allowed: false,
        status: "inactive",
        source: "none",
        expiresAt: null,
        serverNow: new Date().toISOString(),
        remainingDays: 0,
      };
    }

    return resolveSubscriptionAccess(ownerId, userRef, snap.data() || {});
  }
);

// ─── Employee management ───────────────────────────────────────────────────

function sanitizeModules(raw) {
  const allow = new Set([
    "dashboard",
    "customers",
    "billing",
    "availability",
    "purchase",
    "invoices",
    "products",
    "suppliers",
    "companies",
    "purchase_return",
    "events",
    "quotations",
    "barcode",
    "expenses",
    "password",
  ]);
  const list = Array.isArray(raw)
    ? raw.map(String).filter((k) => allow.has(k))
    : [];
  // Password always allowed; dashboard/expenses stay opt-in from admin.
  if (!list.includes("password")) list.push("password");
  return [...new Set(list)].sort();
}

async function assertOwner(uid) {
  const snap = await db.collection("users").doc(uid).get();
  if (!snap.exists) {
    throw new HttpsError("failed-precondition", "Owner profile not found");
  }
  const data = snap.data() || {};
  if (data.role === "employee") {
    throw new HttpsError("permission-denied", "Only shop admin can manage employees");
  }
  return data;
}

function normalizeEmployeeLoginLimit(raw) {
  const parsed = Number(raw);
  if (!Number.isFinite(parsed) || parsed < 1) return 1;
  return Math.floor(parsed);
}

async function countActiveEmployees(ownerId) {
  const snap = await db
    .collection("users")
    .doc(ownerId)
    .collection("employees")
    .get();
  var count = 0;
  snap.forEach((doc) => {
    if (doc.data()?.active !== false) count += 1;
  });
  return count;
}

async function assertEmployeeLoginSeat(ownerId, ownerData) {
  const limit = normalizeEmployeeLoginLimit(ownerData?.employeeLoginLimit);
  if (ownerData?.employeeLoginLimit == null) {
    await db.collection("users").doc(ownerId).set(
      { employeeLoginLimit: limit },
      { merge: true }
    );
  }
  const activeCount = await countActiveEmployees(ownerId);
  if (activeCount >= limit) {
    throw new HttpsError(
      "resource-exhausted",
      "Employee login limit reached. Contact the support team to add another employee."
    );
  }
}

async function nextEmployeeToken(ownerId) {
  const snap = await db
    .collection("users")
    .doc(ownerId)
    .collection("employees")
    .orderBy("tokenNumber", "desc")
    .limit(1)
    .get();
  if (snap.empty) return 1;
  const max = Number(snap.docs[0].data()?.tokenNumber || 0);
  return Number.isFinite(max) ? max + 1 : 1;
}

exports.createEmployee = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const ownerId = request.auth.uid;
  const owner = await assertOwner(ownerId);
  await assertEmployeeLoginSeat(ownerId, owner);

  const email = String(request.data?.email || "").trim().toLowerCase();
  const password = String(request.data?.password || "");
  const displayName = String(request.data?.displayName || "").trim();
  const phone = request.data?.phone ? String(request.data.phone).trim() : null;
  const counterAccess =
    typeof request.data?.counterAccess === "boolean"
      ? request.data.counterAccess
      : true;
  let modules = sanitizeModules(request.data?.allowedModules);
  if (!counterAccess) {
    modules = modules.filter((m) => m !== "billing");
  }
  const tokenNumber =
    Number(request.data?.tokenNumber) > 0
      ? Number(request.data.tokenNumber)
      : await nextEmployeeToken(ownerId);
  const profile = {
    dateOfBirth: request.data?.dateOfBirth
      ? String(request.data.dateOfBirth)
      : null,
    address: request.data?.address ? String(request.data.address).trim() : null,
    pinCode: request.data?.pinCode ? String(request.data.pinCode).trim() : null,
    govIdNumber: request.data?.govIdNumber
      ? String(request.data.govIdNumber).trim()
      : null,
    govIdType: request.data?.govIdType
      ? String(request.data.govIdType).trim()
      : null,
    salary:
      request.data?.salary != null && Number.isFinite(Number(request.data.salary))
        ? Number(request.data.salary)
        : null,
    dateOfJoining: request.data?.dateOfJoining
      ? String(request.data.dateOfJoining)
      : null,
  };

  if (!email || !email.includes("@")) {
    throw new HttpsError("invalid-argument", "Valid email required");
  }
  if (password.length < 6) {
    throw new HttpsError("invalid-argument", "Password must be at least 6 characters");
  }
  if (!displayName) {
    throw new HttpsError("invalid-argument", "Display name required");
  }

  let userRecord;
  try {
    userRecord = await getAuth().createUser({
      email,
      password,
      displayName,
      emailVerified: false,
      disabled: false,
    });
  } catch (err) {
    console.error("createEmployee auth error", err);
    throw new HttpsError("already-exists", err.message || "Could not create user");
  }

  const uid = userRecord.uid;
  const now = FieldValue.serverTimestamp();
  const employeePayload = {
    id: uid,
    email,
    displayName,
    phone,
    tokenNumber,
    counterAccess,
    points: 0,
    ...profile,
    allowedModules: modules,
    active: true,
    createdAt: now,
    updatedAt: now,
  };

  await db.collection("users").doc(ownerId).collection("employees").doc(uid).set(employeePayload);
  await db.collection("users").doc(uid).set(
    {
      email,
      displayName,
      phone,
      tokenNumber,
      counterAccess,
      points: 0,
      ...profile,
      allowedModules: modules,
      active: true,
      role: "employee",
      tenantOwnerId: ownerId,
      createdAt: now,
      updatedAt: now,
    },
    { merge: true }
  );

  await getAuth().setCustomUserClaims(uid, {
    role: "employee",
    tenantOwnerId: ownerId,
    modules,
    tokenNumber,
    counterAccess,
  });

  return { uid, email, displayName, tokenNumber, counterAccess, allowedModules: modules };
});

exports.updateEmployee = onCall(async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }
  const ownerId = request.auth.uid;
  await assertOwner(ownerId);

  const employeeUid = String(request.data?.employeeUid || "");
  if (!employeeUid) {
    throw new HttpsError("invalid-argument", "employeeUid required");
  }

  const empRef = db.collection("users").doc(ownerId).collection("employees").doc(employeeUid);
  const empSnap = await empRef.get();
  if (!empSnap.exists) {
    throw new HttpsError("not-found", "Employee not found");
  }

  const counterAccess =
    typeof request.data?.counterAccess === "boolean"
      ? request.data.counterAccess
      : empSnap.data()?.counterAccess !== false;
  let modules = sanitizeModules(
    request.data?.allowedModules ?? empSnap.data()?.allowedModules
  );
  if (!counterAccess) {
    modules = modules.filter((m) => m !== "billing");
  }
  const active =
    typeof request.data?.active === "boolean"
      ? request.data.active
      : empSnap.data()?.active !== false;
  const wasActive = empSnap.data()?.active !== false;
  if (active && !wasActive) {
    const owner = await assertOwner(ownerId);
    await assertEmployeeLoginSeat(ownerId, owner);
  }
  const displayName =
    request.data?.displayName != null
      ? String(request.data.displayName).trim()
      : empSnap.data()?.displayName;
  const phone =
    request.data?.phone !== undefined
      ? request.data.phone
        ? String(request.data.phone).trim()
        : null
      : empSnap.data()?.phone;
  const tokenNumber =
    Number(request.data?.tokenNumber) > 0
      ? Number(request.data.tokenNumber)
      : Number(empSnap.data()?.tokenNumber || 0);

  const now = FieldValue.serverTimestamp();
  const patch = {
    displayName,
    phone,
    tokenNumber,
    counterAccess,
    allowedModules: modules,
    active,
    dateOfBirth:
      request.data?.dateOfBirth !== undefined
        ? request.data.dateOfBirth
          ? String(request.data.dateOfBirth)
          : null
        : empSnap.data()?.dateOfBirth ?? null,
    address:
      request.data?.address !== undefined
        ? request.data.address
          ? String(request.data.address).trim()
          : null
        : empSnap.data()?.address ?? null,
    pinCode:
      request.data?.pinCode !== undefined
        ? request.data.pinCode
          ? String(request.data.pinCode).trim()
          : null
        : empSnap.data()?.pinCode ?? null,
    govIdNumber:
      request.data?.govIdNumber !== undefined
        ? request.data.govIdNumber
          ? String(request.data.govIdNumber).trim()
          : null
        : empSnap.data()?.govIdNumber ?? null,
    govIdType:
      request.data?.govIdType !== undefined
        ? request.data.govIdType
          ? String(request.data.govIdType).trim()
          : null
        : empSnap.data()?.govIdType ?? null,
    salary:
      request.data?.salary !== undefined
        ? request.data.salary != null && Number.isFinite(Number(request.data.salary))
          ? Number(request.data.salary)
          : null
        : empSnap.data()?.salary ?? null,
    dateOfJoining:
      request.data?.dateOfJoining !== undefined
        ? request.data.dateOfJoining
          ? String(request.data.dateOfJoining)
          : null
        : empSnap.data()?.dateOfJoining ?? null,
    updatedAt: now,
  };

  await empRef.set(patch, { merge: true });
  await db.collection("users").doc(employeeUid).set(
    {
      ...patch,
      role: "employee",
      tenantOwnerId: ownerId,
    },
    { merge: true }
  );

  await getAuth().setCustomUserClaims(employeeUid, {
    role: "employee",
    tenantOwnerId: ownerId,
    modules,
    tokenNumber,
    counterAccess,
  });
  await getAuth().updateUser(employeeUid, {
    displayName,
    disabled: !active,
  });

  return { uid: employeeUid, ok: true };
});


// ---------------------------------------------------------------------------
// Two-step verification (email OTP on login)
// Delivery:
 // 1) Always queues to Firestore `mail` (use Firebase "Trigger Email" extension)
 // 2) Optionally sends via SMTP if params are set:
 //      firebase functions:config is not used; set params / .env:
 //      SMTP_USER, SMTP_PASS, SMTP_FROM, SMTP_HOST, SMTP_PORT
// ---------------------------------------------------------------------------

const crypto = require("crypto");
const nodemailer = require("nodemailer");

const SMTP_USER = defineString("SMTP_USER", { default: "" });
const SMTP_PASS = defineString("SMTP_PASS", { default: "" });
const SMTP_FROM = defineString("SMTP_FROM", { default: "" });
const SMTP_HOST = defineString("SMTP_HOST", { default: "smtp.gmail.com" });
const SMTP_PORT = defineString("SMTP_PORT", { default: "465" });

const OTP_TTL_MS = 10 * 60 * 1000;
const OTP_MAX_ATTEMPTS = 5;

function hashOtp(otp) {
  return crypto.createHash("sha256").update(String(otp)).digest("hex");
}

function generateOtp() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

async function sendOtpEmail({ to, otp }) {
  const subject = "C-Billing login verification code";
  const text =
    `Your C-Billing login code is ${otp}. It expires in 10 minutes. ` +
    "If you did not try to sign in, ignore this email.";
  const html =
    `<p>Your C-Billing login code is:</p>` +
    `<p style="font-size:28px;font-weight:700;letter-spacing:4px;">${otp}</p>` +
    `<p>It expires in 10 minutes.</p>` +
    `<p>If you did not try to sign in, ignore this email.</p>`;

  // Queue for Firebase "Trigger Email from Firestore" extension.
  await db.collection("mail").add({
    to: [to],
    message: { subject, text, html },
    createdAt: FieldValue.serverTimestamp(),
  });

  const user = String(SMTP_USER.value() || "").trim();
  const pass = String(SMTP_PASS.value() || "").trim();
  const from = String(SMTP_FROM.value() || user).trim();
  if (!user || !pass) {
    return { queued: true, smtp: false };
  }

  const port = Number(SMTP_PORT.value() || 465);
  const transporter = nodemailer.createTransport({
    host: SMTP_HOST.value() || "smtp.gmail.com",
    port,
    secure: port === 465,
    auth: { user, pass },
  });

  await transporter.sendMail({
    from: from || user,
    to,
    subject,
    text,
    html,
  });

  return { queued: true, smtp: true };
}

exports.sendLoginOtp = onCall({ region: "asia-south1" }, async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }

  const uid = request.auth.uid;
  const force = request.data?.force === true;
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  const enabled = snap.data()?.twoStepVerificationEnabled === true;

  if (!force && !enabled) {
    throw new HttpsError(
      "failed-precondition",
      "Two-step verification is not enabled"
    );
  }

  const authUser = await getAuth().getUser(uid);
  const email = authUser.email;
  if (!email) {
    throw new HttpsError("failed-precondition", "No email on this account");
  }

  const otp = generateOtp();
  const expiresAt = Timestamp.fromMillis(Date.now() + OTP_TTL_MS);

  await userRef.collection("security").doc("loginOtp").set({
    hash: hashOtp(otp),
    expiresAt,
    attempts: 0,
    createdAt: FieldValue.serverTimestamp(),
  });

  try {
    const result = await sendOtpEmail({ to: email, otp });
    return {
      ok: true,
      email,
      expiresInSeconds: Math.floor(OTP_TTL_MS / 1000),
      delivery: result,
    };
  } catch (e) {
    console.error("sendLoginOtp email failed", e);
    throw new HttpsError(
      "internal",
      "Failed to send verification email. Install the Trigger Email extension or set SMTP_USER/SMTP_PASS."
    );
  }
});

exports.verifyLoginOtp = onCall({ region: "asia-south1" }, async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required");
  }

  const uid = request.auth.uid;
  const otp = String(request.data?.otp || "").trim();
  if (!/^\d{6}$/.test(otp)) {
    throw new HttpsError("invalid-argument", "Enter the 6-digit code");
  }

  const otpRef = db
    .collection("users")
    .doc(uid)
    .collection("security")
    .doc("loginOtp");

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(otpRef);
    if (!snap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "No code pending. Request a new one."
      );
    }

    const data = snap.data() || {};
    const attempts = Number(data.attempts || 0);
    if (attempts >= OTP_MAX_ATTEMPTS) {
      tx.delete(otpRef);
      throw new HttpsError(
        "resource-exhausted",
        "Too many attempts. Request a new code."
      );
    }

    const expiresAt = data.expiresAt?.toMillis?.() ?? 0;
    if (!expiresAt || Date.now() > expiresAt) {
      tx.delete(otpRef);
      throw new HttpsError(
        "deadline-exceeded",
        "Code expired. Request a new one."
      );
    }

    if (hashOtp(otp) !== data.hash) {
      tx.update(otpRef, { attempts: attempts + 1 });
      throw new HttpsError("permission-denied", "Invalid code");
    }

    tx.delete(otpRef);
  });

  // Server-side stamp so clients cannot skip OTP before claiming a session.
  await db
    .collection("users")
    .doc(uid)
    .collection("security")
    .doc("loginVerified")
    .set({
      verifiedAt: FieldValue.serverTimestamp(),
    });

  return { ok: true };
});

exports.setTwoStepVerification = onCall(
  { region: "asia-south1" },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Sign in required");
    }

    const uid = request.auth.uid;
    const enabled = request.data?.enabled === true;
    const otp = String(request.data?.otp || "").trim();

    // Both enable and disable require a fresh email OTP so the flag cannot
    // be flipped with password alone (client writes are blocked in rules).
    if (!/^\d{6}$/.test(otp)) {
      throw new HttpsError(
        "invalid-argument",
        "Verify with the 6-digit email code first"
      );
    }

    const otpRef = db
      .collection("users")
      .doc(uid)
      .collection("security")
      .doc("loginOtp");
    const snap = await otpRef.get();
    if (!snap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "Request a verification code first"
      );
    }
    const data = snap.data() || {};
    const expiresAt = data.expiresAt?.toMillis?.() ?? 0;
    if (!expiresAt || Date.now() > expiresAt) {
      await otpRef.delete();
      throw new HttpsError("deadline-exceeded", "Code expired");
    }
    if (hashOtp(otp) !== data.hash) {
      throw new HttpsError("permission-denied", "Invalid code");
    }
    await otpRef.delete();

    await db.collection("users").doc(uid).set(
      {
        twoStepVerificationEnabled: enabled,
        twoStepVerificationUpdatedAt:
          FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return { ok: true, enabled };
  }
);

// ─── Account deletion (Play Store web + in-app) ─────────────────────────────
//
// Play requires:
//   1) In-app delete (Profile → Delete account)
//   2) Public web URL where users can request / complete deletion
//
// Deploy hosting pages + these callables, then paste accountDeletionUrl in
 // Play Console → App content → Data safety / Account deletion.

const DELETION_CONFIRMATION = "DELETE";
const DELETION_OTP_TTL_MS = 15 * 60 * 1000;
const DELETION_OTP_MAX_ATTEMPTS = 5;

function normalizeEmail(raw) {
  return String(raw || "")
    .trim()
    .toLowerCase();
}

async function listEmployeeUidsForOwner(ownerId) {
  const snap = await db
    .collection("users")
    .doc(ownerId)
    .collection("employees")
    .get();
  return snap.docs.map((d) => d.id);
}

/**
 * Deletes Auth user + Firestore profile tree we control for this uid.
 * Employee accounts owned by this shop are disabled and marked deleted.
 */
async function deleteAccountForUid(uid, { source, requestedByEmail } = {}) {
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  const profile = snap.exists ? snap.data() || {} : {};
  const role = profile.role || "owner";
  const email =
    requestedByEmail ||
    profile.email ||
    (await admin
      .auth()
      .getUser(uid)
      .then((u) => u.email || null)
      .catch(() => null));

  await db.collection("account_deletion_logs").add({
    uid,
    email: email || null,
    role,
    source: source || "unknown",
    status: "started",
    createdAt: FieldValue.serverTimestamp(),
  });

  // Disable / mark employee accounts belonging to this shop owner.
  if (role !== "employee") {
    try {
      const employeeUids = await listEmployeeUidsForOwner(uid);
      for (const employeeUid of employeeUids) {
        try {
          await getAuth().updateUser(employeeUid, { disabled: true });
        } catch (e) {
          console.warn("disable employee auth failed", employeeUid, e.message);
        }
        try {
          await db.collection("users").doc(employeeUid).set(
            {
              active: false,
              deletedAt: FieldValue.serverTimestamp(),
              deletionReason: "owner_account_deleted",
            },
            { merge: true }
          );
        } catch (e) {
          console.warn("mark employee profile failed", employeeUid, e.message);
        }
      }
    } catch (e) {
      console.warn("list employees failed", e.message);
    }
  }

  // Remove owner employee index entries when an employee deletes themselves.
  if (role === "employee" && typeof profile.tenantOwnerId === "string") {
    try {
      await db
        .collection("users")
        .doc(profile.tenantOwnerId)
        .collection("employees")
        .doc(uid)
        .delete();
    } catch (e) {
      console.warn("employee index delete failed", e.message);
    }
  }

  // Wipe cloud profile + subcollections under users/{uid}.
  try {
    if (typeof db.recursiveDelete === "function") {
      await db.recursiveDelete(userRef);
    } else {
      await userRef.set(
        {
          deletedAt: FieldValue.serverTimestamp(),
          deletionRequested: true,
          email: email || null,
        },
        { merge: true }
      );
      await userRef.delete();
    }
  } catch (e) {
    console.error("Firestore recursive delete failed; falling back", e);
    try {
      await userRef.set(
        {
          deletedAt: FieldValue.serverTimestamp(),
          deletionRequested: true,
          email: email || null,
        },
        { merge: true }
      );
      await userRef.delete();
    } catch (inner) {
      console.error("Firestore profile delete failed", inner);
    }
  }

  try {
    await getAuth().deleteUser(uid);
  } catch (e) {
    // Already gone is fine (idempotent).
    if (e?.code !== "auth/user-not-found") {
      console.error("Auth deleteUser failed", e);
      throw new HttpsError(
        "internal",
        e.message || "Failed to delete authentication account"
      );
    }
  }

  await db.collection("account_deletion_logs").add({
    uid,
    email: email || null,
    role,
    source: source || "unknown",
    status: "completed",
    createdAt: FieldValue.serverTimestamp(),
  });

  return { ok: true, uid, email: email || null };
}

async function sendDeletionOtpEmail({ to, otp }) {
  const subject = "C-Billing account deletion code";
  const text =
    `Your C-Billing account deletion code is ${otp}. It expires in 15 minutes. ` +
    "If you did not request account deletion, ignore this email and secure your account.";
  const html =
    `<p>You requested deletion of your <strong>C-Billing</strong> account.</p>` +
    `<p>Your confirmation code is:</p>` +
    `<p style="font-size:28px;font-weight:700;letter-spacing:4px;">${otp}</p>` +
    `<p>It expires in 15 minutes.</p>` +
    `<p>If you did not request this, ignore this email.</p>`;

  await db.collection("mail").add({
    to: [to],
    message: { subject, text, html },
    createdAt: FieldValue.serverTimestamp(),
  });

  const user = String(SMTP_USER.value() || "").trim();
  const pass = String(SMTP_PASS.value() || "").trim();
  const from = String(SMTP_FROM.value() || user).trim();
  if (!user || !pass) {
    return { queued: true, smtp: false };
  }

  const port = Number(SMTP_PORT.value() || 465);
  const transporter = nodemailer.createTransport({
    host: SMTP_HOST.value() || "smtp.gmail.com",
    port,
    secure: port === 465,
    auth: { user, pass },
  });

  await transporter.sendMail({
    from: from || user,
    to,
    subject,
    text,
    html,
  });

  return { queued: true, smtp: true };
}

/**
 * In-app + signed-in web: delete the currently authenticated account.
 * Body: { confirmation: "DELETE" }
 */
exports.deleteMyAccount = onCall({ region: "asia-south1" }, async (request) => {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in required to delete your account.");
  }

  const confirmation = String(request.data?.confirmation || "").trim();
  if (confirmation !== DELETION_CONFIRMATION) {
    throw new HttpsError(
      "invalid-argument",
      `Type ${DELETION_CONFIRMATION} to confirm account deletion.`
    );
  }

  const source = String(request.data?.source || "app");
  return deleteAccountForUid(request.auth.uid, {
    source,
    requestedByEmail: request.auth.token?.email || null,
  });
});

/**
 * Web (unsigned): email a one-time code to the account email.
 * Always returns ok to avoid email enumeration.
 */
exports.requestAccountDeletionOtp = onCall(
  { region: "asia-south1" },
  async (request) => {
    const email = normalizeEmail(request.data?.email);
    if (!email || !email.includes("@")) {
      throw new HttpsError("invalid-argument", "Valid email required");
    }

    let userRecord;
    try {
      userRecord = await getAuth().getUserByEmail(email);
    } catch (_) {
      return {
        ok: true,
        message:
          "If an account exists for that email, a deletion code was sent.",
      };
    }

    const otp = generateOtp();
    const expiresAt = Timestamp.fromMillis(
      Date.now() + DELETION_OTP_TTL_MS
    );

    await db.collection("account_deletion_otps").doc(userRecord.uid).set({
      email,
      hash: hashOtp(otp),
      expiresAt,
      attempts: 0,
      createdAt: FieldValue.serverTimestamp(),
    });

    try {
      await sendDeletionOtpEmail({ to: email, otp });
    } catch (e) {
      console.error("requestAccountDeletionOtp email failed", e);
      throw new HttpsError(
        "internal",
        "Could not send deletion email. Try again or email support@cbilling.app."
      );
    }

    return {
      ok: true,
      message:
        "If an account exists for that email, a deletion code was sent.",
      expiresInSeconds: Math.floor(DELETION_OTP_TTL_MS / 1000),
    };
  }
);

/**
 * Web: confirm email OTP and permanently delete the account.
 * Body: { email, otp }
 */
exports.confirmAccountDeletionWithOtp = onCall(
  { region: "asia-south1" },
  async (request) => {
    const email = normalizeEmail(request.data?.email);
    const otp = String(request.data?.otp || "").trim();
    if (!email || !email.includes("@")) {
      throw new HttpsError("invalid-argument", "Valid email required");
    }
    if (!/^\d{6}$/.test(otp)) {
      throw new HttpsError("invalid-argument", "Enter the 6-digit code");
    }

    let userRecord;
    try {
      userRecord = await getAuth().getUserByEmail(email);
    } catch (_) {
      throw new HttpsError(
        "not-found",
        "No account found for that email, or the code is invalid."
      );
    }

    const otpRef = db.collection("account_deletion_otps").doc(userRecord.uid);

    await db.runTransaction(async (tx) => {
      const snap = await tx.get(otpRef);
      if (!snap.exists) {
        throw new HttpsError(
          "failed-precondition",
          "No deletion code pending. Request a new one."
        );
      }
      const data = snap.data() || {};
      if (normalizeEmail(data.email) !== email) {
        throw new HttpsError("permission-denied", "Email does not match code.");
      }
      const attempts = Number(data.attempts || 0);
      if (attempts >= DELETION_OTP_MAX_ATTEMPTS) {
        tx.delete(otpRef);
        throw new HttpsError(
          "resource-exhausted",
          "Too many attempts. Request a new code."
        );
      }
      const expiresAt = data.expiresAt?.toMillis?.() ?? 0;
      if (!expiresAt || Date.now() > expiresAt) {
        tx.delete(otpRef);
        throw new HttpsError(
          "deadline-exceeded",
          "Code expired. Request a new one."
        );
      }
      if (hashOtp(otp) !== data.hash) {
        tx.update(otpRef, { attempts: attempts + 1 });
        throw new HttpsError("permission-denied", "Invalid code");
      }
      tx.delete(otpRef);
    });

    return deleteAccountForUid(userRecord.uid, {
      source: "web_otp",
      requestedByEmail: email,
    });
  }
);

// ─── C-Billing admin panel ─────────────────────────────────────────────────

function requirePlatformAdmin(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Login required.");
  }
  if (request.auth.token?.platformAdmin !== true) {
    throw new HttpsError("permission-denied", "Platform admin only.");
  }
  return request.auth.uid;
}

async function loadShopOwner(uid) {
  if (!uid || typeof uid !== "string") {
    throw new HttpsError("invalid-argument", "User id is required.");
  }
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "User profile not found.");
  }
  const data = snap.data() || {};
  if (data.role === "employee") {
    throw new HttpsError(
      "failed-precondition",
      "Activate the shop owner account, not an employee."
    );
  }
  return { userRef, data };
}

async function writeAdminAudit({ actorUid, targetUid, action, amount, note, extra }) {
  await db.collection("admin_audit").add({
    actorUid,
    targetUid,
    action,
    amount: amount ?? null,
    note: note || null,
    extra: extra || null,
    at: FieldValue.serverTimestamp(),
  });
}

exports.adminActivateCashSubscription = onCall(
  { region: "asia-south1" },
  async (request) => {
    const actorUid = requirePlatformAdmin(request);
    const uid = String(request.data?.uid || "").trim();
    const { userRef, data } = await loadShopOwner(uid);
    const pricing = await loadSubscriptionPricing();
    const parsed = normalizeCashTransaction(request.data || {}, {
      payableAmount: pricing.payableAmount,
    });
    if (parsed.error) {
      throw new HttpsError("invalid-argument", parsed.error);
    }
    const cash = parsed.value;
    const amount = cash.amount;
    const note = cash.note || "";
    const requestedDays = Number(request.data?.durationDays);
    const durationDays =
      Number.isFinite(requestedDays) && requestedDays > 0
        ? Math.min(Math.round(requestedDays), 3650)
        : pricing.durationDays;
    const currency =
      (typeof request.data?.currency === "string" &&
        request.data.currency.trim().toUpperCase()) ||
      pricing.currency;

    if (cash.receiptNumber) {
      const duplicate = await userRef
        .collection("subscription_payments")
        .where("receiptNumber", "==", cash.receiptNumber)
        .limit(1)
        .get();
      if (!duplicate.empty) {
        throw new HttpsError(
          "already-exists",
          "This receipt number is already recorded for the shop."
        );
      }
    }

    const nowMs = Date.now();
    const baseMs = cashExpiryBaseMs(data, nowMs, durationDays);
    const subscriptionExpiresAt = expiryTimestampFrom(baseMs, durationDays);
    const orderId = `cash_${uid}_${nowMs}`;
    const paymentRef = userRef.collection("subscription_payments").doc(orderId);
    const now = FieldValue.serverTimestamp();
    const paymentReceivedAt = cash.paymentReceivedAt
      ? Timestamp.fromDate(cash.paymentReceivedAt)
      : now;

    await db.runTransaction(async (tx) => {
      tx.set(paymentRef, {
        orderId,
        amount,
        currency,
        status: "PAID",
        provider: "cash",
        productId: PLAY_YEARLY_PRODUCT_ID,
        note: note || null,
        activatedBy: actorUid,
        updatedAt: now,
        paidAt: now,
        expiresAt: subscriptionExpiresAt,
        durationDays,
        paymentMethod: cash.paymentMethod,
        receiptNumber: cash.receiptNumber,
        referenceNumber: cash.referenceNumber,
        paymentReceivedAt,
        payerName: cash.payerName,
        payerPhone: cash.payerPhone,
        collectedBy: cash.collectedBy,
        collectionPlace: cash.collectionPlace,
        listPrice: cash.listPrice,
        adjustmentReason: cash.adjustmentReason,
      });
      tx.set(
        userRef,
        {
          subscriptionDate: now,
          subscriptionExpiresAt,
          lastSubscriptionUpdate: now,
          lastSubscriptionOrderId: orderId,
          subscriptionStatus: "active",
          subscriptionProvider: "cash",
          adminPreviousSubscriptionStatus: FieldValue.delete(),
          adminAccessRevokedAt: FieldValue.delete(),
        },
        { merge: true }
      );
    });

    await writeAdminAudit({
      actorUid,
      targetUid: uid,
      action: "cash_activate",
      amount,
      note,
      extra: {
        orderId,
        durationDays,
        currency,
        paymentMethod: cash.paymentMethod,
        receiptNumber: cash.receiptNumber,
        referenceNumber: cash.referenceNumber,
        collectedBy: cash.collectedBy,
      },
    });

    const access = classifyAdminAccess(
      {
        ...data,
        subscriptionStatus: "active",
        subscriptionExpiresAt,
      },
      Date.now(),
      durationDays
    );

    return {
      success: true,
      orderId,
      expiresAt: subscriptionExpiresAt.toDate().toISOString(),
      status: access.bucket,
      remainingDays: access.remainingDays,
    };
  }
);

exports.adminSetUserAccess = onCall(
  { region: "asia-south1" },
  async (request) => {
    const actorUid = requirePlatformAdmin(request);
    const uid = String(request.data?.uid || "").trim();
    const enabled = request.data?.enabled === true;
    const note =
      typeof request.data?.note === "string"
        ? request.data.note.trim().slice(0, 500)
        : "";
    const { userRef, data } = await loadShopOwner(uid);

    if (!enabled) {
      await userRef.set(
        {
          adminPreviousSubscriptionStatus: previousStatusForRevoke(data),
          subscriptionStatus: "inactive",
          adminAccessRevokedAt: FieldValue.serverTimestamp(),
          lastSubscriptionUpdate: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      await writeAdminAudit({
        actorUid,
        targetUid: uid,
        action: "access_disable",
        note,
      });
      return { success: true, status: "inactive", allowed: false };
    }

    const restored = restoreStatusAfterRevoke(data);
    await userRef.set(
      {
        subscriptionStatus: restored,
        adminAccessRevokedAt: FieldValue.delete(),
        lastSubscriptionUpdate: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    await writeAdminAudit({
      actorUid,
      targetUid: uid,
      action: "access_enable",
      note,
      extra: { restoredStatus: restored },
    });

    const access = classifyAdminAccess({ ...data, subscriptionStatus: restored });
    return {
      success: true,
      status: access.bucket,
      allowed: access.allowed,
    };
  }
);

// Support raises employee login seats on the owner registration doc.
exports.adminSetEmployeeLoginLimit = onCall(
  { region: "asia-south1" },
  async (request) => {
    const actorUid = requirePlatformAdmin(request);
    const uid = String(request.data?.uid || "").trim();
    const rawLimit = Number(request.data?.limit);
    if (!Number.isInteger(rawLimit) || rawLimit < 1) {
      throw new HttpsError("invalid-argument", "limit must be an integer >= 1");
    }
    const limit = rawLimit;
    const note =
      typeof request.data?.note === "string"
        ? request.data.note.trim().slice(0, 500)
        : "";
    const { userRef } = await loadShopOwner(uid);
    await userRef.set(
      {
        employeeLoginLimit: limit,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    await writeAdminAudit({
      actorUid,
      targetUid: uid,
      action: "employee_login_limit",
      note,
      extra: { employeeLoginLimit: limit },
    });
    return { success: true, employeeLoginLimit: limit };
  }
);

// ─── WhatsApp reminders for pending amounts ────────────────────────────────

Object.assign(
  exports,
  require("./whatsapp").createFunctions({ db, resolveSubscriptionAccess })
);

// ─── Forgot password (email code) ──────────────────────────────────────────

Object.assign(
  exports,
  require("./password_reset").createFunctions({
    db,
    auth: getAuth(),
    mailReady: () => Boolean(SMTP_USER.value().trim() && SMTP_PASS.value().trim()),
    sendMail: (mail) => {
      const port = Number(SMTP_PORT.value() || 465);
      const user = SMTP_USER.value().trim();
      return nodemailer
        .createTransport({
          host: SMTP_HOST.value() || "smtp.gmail.com",
          port,
          secure: port === 465,
          auth: { user, pass: SMTP_PASS.value().trim() },
        })
        .sendMail({ from: SMTP_FROM.value().trim() || user, ...mail });
    },
  })
);

// ─── Sign in with a contact number ─────────────────────────────────────────

Object.assign(
  exports,
  require("./phone_login").createFunctions({ db, auth: getAuth() })
);
