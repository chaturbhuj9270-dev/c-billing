/**
 * Sign in with a contact number.
 *
 * Firebase signs in by email, and contact numbers are neither unique nor
 * verified. So the password is checked here against the accounts that hold the
 * number, and the email is told only to a caller who knows the password. The
 * app then signs in with that email, through all its normal checks.
 */
const crypto = require("crypto");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { Timestamp } = require("firebase-admin/firestore");

const REGION = "asia-south1";
const WINDOW_MS = 15 * 60 * 1000;
/** Tries in one window. A shop can share one internet address. */
const MAX_PER_PHONE = 10;
const MAX_PER_IP = 60;
const MAX_ACCOUNTS = 5;
/** Only the Admin SDK reaches it: firestore.rules denies unlisted paths. */
const COLLECTION = "phone_login_limits";
/** The public web key of the app (also in lib/firebase_options.dart). */
const WEB_API_KEY = "AIzaSyBx6NEyMZJOhPTjt9lGav26BtE_q2h1-kc";

const fail = (code, message, reason) => new HttpsError(code, message, { reason });

function readPhone(raw) {
  const digits = String(raw ?? "").replace(/[\s\-().]/g, "");
  const phone = /^(?:\+?91|0)?([6-9]\d{9})$/.exec(digits)?.[1];
  if (!phone) throw fail("invalid-argument", "Valid contact number required", "phone");
  return phone;
}

/** Employees' numbers are saved as the owner typed them. */
const spellings = (d) => [
  d,
  `+91${d}`,
  `+91 ${d}`,
  `91${d}`,
  `0${d}`,
  `${d.slice(0, 5)} ${d.slice(5)}`,
  `+91 ${d.slice(0, 5)} ${d.slice(5)}`,
];

/** Cloud Run adds the real address last; the caller can invent the others. */
function callerIp(rawRequest) {
  const forwarded = String(rawRequest?.headers?.["x-forwarded-for"] || "");
  return forwarded.split(",").pop().trim() || rawRequest?.ip || "unknown";
}

/** True when Firebase accepts the password. */
async function checkPassword(email, password) {
  const emulator = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  const base = emulator ? `http://${emulator}` : "https:/";
  const response = await fetch(
    `${base}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${WEB_API_KEY}`,
    {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ email, password, returnSecureToken: false }),
      signal: AbortSignal.timeout(8000),
    }
  );
  if (response.ok) return true;
  const code = String((await response.json().catch(() => ({})))?.error?.message);
  if (/^(INVALID_LOGIN_CREDENTIALS|INVALID_PASSWORD|EMAIL_NOT_FOUND|USER_DISABLED)/.test(code)) {
    return false;
  }
  if (code.startsWith("TOO_MANY_ATTEMPTS")) {
    throw fail("resource-exhausted", "Too many attempts", "too-many");
  }
  throw new Error(`Password check failed: ${response.status} ${code}`);
}

function createService({ db, auth, verify = checkPassword }) {
  const users = db.collection("users");
  const limitRef = (kind, value) =>
    db
      .collection(COLLECTION)
      .doc(`${kind}_${crypto.createHash("sha256").update(value).digest("hex")}`);

  /** Counted before the password is checked, so parallel tries count too. */
  async function countTry(limits, now) {
    const allowed = await db.runTransaction(async (tx) => {
      const saved = await Promise.all(limits.map(({ ref }) => tx.get(ref)));
      const next = saved.map((snap) => {
        const old = snap.data();
        return old && now < old.expiresAt.toMillis()
          ? { count: old.count + 1, expiresAt: old.expiresAt }
          : { count: 1, expiresAt: Timestamp.fromMillis(now + WINDOW_MS) };
      });
      if (next.some(({ count }, i) => count > limits[i].max)) return false;
      next.forEach((data, i) => tx.set(limits[i].ref, data));
      return true;
    });
    if (!allowed) throw fail("resource-exhausted", "Too many attempts", "too-many");
  }

  /** Enabled accounts with this number. The email comes from Auth, not from the profile. */
  async function findEmails(phone) {
    const found = await Promise.all(
      ["contact", "phone"].map((field) =>
        users
          .where(field, "in", spellings(phone))
          .limit(MAX_ACCOUNTS + 1)
          .select()
          .get()
      )
    );
    const uids = [...new Set(found.flatMap((s) => s.docs.map((d) => d.id)))];
    if (uids.length === 0) return [];
    const { users: accounts } = await auth.getUsers(uids.map((uid) => ({ uid })));
    return accounts.filter((u) => u.email && !u.disabled).map((u) => u.email);
  }

  async function resolve({ data, rawRequest }, now = Date.now()) {
    const phone = readPhone(data?.phone);
    const password = String(data?.password ?? "");
    const wrong = () =>
      fail("permission-denied", "Wrong contact number or password", "wrong");
    if (!password || password.length > 4096) throw wrong();

    const phoneLimit = { ref: limitRef("phone", phone), max: MAX_PER_PHONE };
    const ipLimit = { ref: limitRef("ip", callerIp(rawRequest)), max: MAX_PER_IP };
    await countTry([phoneLimit, ipLimit], now);

    const emails = await findEmails(phone);
    if (emails.length > MAX_ACCOUNTS) {
      throw fail("failed-precondition", "Use the email", "many");
    }
    // An unknown number takes a password check too, so it answers alike.
    const checked = emails.length ? emails : ["nobody@phone-login.invalid"];
    const matches = await Promise.all(checked.map((e) => verify(e, password)));
    const right = emails.filter((_, i) => matches[i]);
    if (right.length === 0) throw wrong();
    // Whoever gets here knows the password, so this tells nothing to others.
    if (right.length > 1) throw fail("failed-precondition", "Use the email", "many");
    await phoneLimit.ref.delete();
    return { email: right[0] };
  }

  return { resolve };
}

function createFunctions(deps) {
  const service = createService(deps);
  return {
    resolvePhoneLogin: onCall({ region: REGION, maxInstances: 5 }, async (request) => {
      try {
        return await service.resolve(request);
      } catch (e) {
        if (e instanceof HttpsError) throw e;
        console.error("Phone sign-in failed", e?.message);
        throw new HttpsError("unavailable", "Try again");
      }
    }),
  };
}

module.exports = { createFunctions, createService, readPhone, callerIp };
