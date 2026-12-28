/**
 * Forgot password: a 6-digit code by email, then a new password. With
 * `link: true` the email has a button to Firebase's reset page instead.
 *
 * The caller is not signed in, so nothing here tells whether an account
 * exists. When email sending (SMTP_*) is not set up, the app uses Firebase's
 * own reset link instead.
 */
const crypto = require("crypto");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { Timestamp } = require("firebase-admin/firestore");
const { codeEmail, linkEmail, LINK_TEXTS } = require("./email_layout");

const REGION = "asia-south1";
const MINUTE = 60 * 1000;
const CODE_TTL_MS = 10 * MINUTE;
const MAX_ATTEMPTS = 5;
const RESEND_WAIT_MS = 45 * 1000;
const MAX_CODES_PER_HOUR = 5;
/** Only the Admin SDK reaches it: firestore.rules denies unlisted paths. */
const COLLECTION = "password_reset_otps";

const TEXTS = {
  Hindi: {
    subject: "C-Billing पासवर्ड रीसेट कोड",
    intro: "आपका C-Billing पासवर्ड रीसेट कोड है:",
    note: "यह 10 मिनट तक मान्य है। इसे किसी को न बताएँ।",
    ignore: "अगर आपने यह नहीं माँगा, तो इस ईमेल को अनदेखा करें। आपका पासवर्ड नहीं बदला है।",
    lang: "hi",
    title: "पासवर्ड रीसेट करें",
    lead: "आपके C-Billing खाते का पासवर्ड रीसेट करने का अनुरोध मिला है। नया पासवर्ड चुनने के लिए यह कोड ऐप में डालें।",
    codeLabel: "आपका कोड",
    ignoreTitle: "आपने यह नहीं माँगा?",
    footer: "C-Billing का स्वचालित संदेश। कृपया जवाब न दें।",
    linkSubject: "अपना C-Billing पासवर्ड रीसेट करें",
    linkPreview: "अपने C-Billing खाते के लिए नया पासवर्ड चुनें।",
    linkLead: "आपके C-Billing खाते का पासवर्ड रीसेट करने का अनुरोध मिला है। अपने बिलों पर वापस जाने के लिए नया पासवर्ड चुनें।",
    accountLabel: "खाता",
    linkButton: "नया पासवर्ड चुनें",
    linkNote: "यह लिंक एक बार काम करता है और जल्द समाप्त हो जाता है।",
    linkIgnore: "आप इस ईमेल को अनदेखा कर सकते हैं। आपका पासवर्ड वही रहेगा। यह लिंक किसी को न भेजें।",
    linkCopy: "बटन काम नहीं कर रहा? यह लिंक अपने ब्राउज़र में कॉपी करें:",
  },
  Marathi: {
    subject: "C-Billing पासवर्ड रीसेट कोड",
    intro: "तुमचा C-Billing पासवर्ड रीसेट कोड आहे:",
    note: "तो 10 मिनिटे वैध आहे. तो कोणालाही सांगू नका.",
    ignore: "तुम्ही ही विनंती केली नसेल तर या ईमेलकडे दुर्लक्ष करा. तुमचा पासवर्ड बदललेला नाही.",
    lang: "mr",
    title: "पासवर्ड रीसेट करा",
    lead: "तुमच्या C-Billing खात्याचा पासवर्ड रीसेट करण्याची विनंती मिळाली आहे. नवीन पासवर्ड निवडण्यासाठी हा कोड ॲपमध्ये टाका.",
    codeLabel: "तुमचा कोड",
    ignoreTitle: "तुम्ही ही विनंती केली नाही?",
    footer: "C-Billing कडून स्वयंचलित संदेश. कृपया उत्तर देऊ नका.",
    linkSubject: "तुमचा C-Billing पासवर्ड रीसेट करा",
    linkPreview: "तुमच्या C-Billing खात्यासाठी नवीन पासवर्ड निवडा.",
    linkLead: "तुमच्या C-Billing खात्याचा पासवर्ड रीसेट करण्याची विनंती मिळाली आहे. तुमच्या बिलांकडे परत जाण्यासाठी नवीन पासवर्ड निवडा.",
    accountLabel: "खाते",
    linkButton: "नवीन पासवर्ड निवडा",
    linkNote: "ही लिंक एकदाच चालते आणि लवकरच संपते.",
    linkIgnore: "तुम्ही या ईमेलकडे दुर्लक्ष करू शकता. तुमचा पासवर्ड तोच राहील. ही लिंक कोणालाही पाठवू नका.",
    linkCopy: "बटण चालत नाही? ही लिंक तुमच्या ब्राउझरमध्ये कॉपी करा:",
  },
  English: {
    ...LINK_TEXTS,
    linkSubject: "Reset your C-Billing password",
    subject: "C-Billing password reset code",
    intro: "Your C-Billing password reset code is:",
    note: "It is valid for 10 minutes. Do not share it with anyone.",
    ignore: "If you did not ask for this, ignore this email. Your password has not changed.",
    lead: "We got a request to reset the password for your C-Billing account. Enter this code in the app to choose a new one.",
    codeLabel: "Your code",
  },
};

function buildEmail(code, language) {
  const t = TEXTS[language] || TEXTS.English;
  return {
    subject: t.subject,
    text: `${t.intro} ${code}\n\n${t.note}\n${t.ignore}`,
    ...codeEmail(code, t),
  };
}

function buildLinkEmail(email, link, language) {
  const t = TEXTS[language] || TEXTS.English;
  return {
    subject: t.linkSubject,
    text: `${t.linkLead}\n\n${link}\n\n${t.linkNote}\n${t.linkIgnore}`,
    ...linkEmail(email, link, t),
  };
}

const hash = (code, salt) =>
  crypto.createHmac("sha256", salt).update(code).digest("hex");

function readEmail(raw) {
  const email = String(raw || "").trim().toLowerCase();
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError("invalid-argument", "Valid email required", {
      reason: "email",
    });
  }
  return email;
}

/**
 * [sendMail] sends { to, subject, text, html, attachments }; [mailReady] tells whether
 * email sending is set up.
 */
function createService({ db, auth, sendMail, mailReady }) {
  /** The account that may reset its password, or null. */
  async function findUser(email) {
    let user;
    try {
      user = await auth.getUserByEmail(email);
    } catch (e) {
      if (e?.code === "auth/user-not-found") return null;
      throw e;
    }
    // A deactivated employee must not get back in.
    return user.disabled ? null : user;
  }

  async function request({ data }, now = Date.now()) {
    const email = readEmail(data?.email);
    // Before the account is looked up, so it is the same for every email.
    if (!mailReady()) {
      throw new HttpsError("failed-precondition", "Email is not set up", {
        reason: "no-mail",
      });
    }
    const answer = { ok: true, expiresInSeconds: CODE_TTL_MS / 1000 };
    const user = await findUser(email);
    if (!user) return answer;

    const byLink = data?.link === true;
    const code = String(crypto.randomInt(100000, 1000000));
    const salt = crypto.randomBytes(16).toString("hex");
    const ref = db.collection(COLLECTION).doc(user.uid);
    const allowed = await db.runTransaction(async (tx) => {
      const old = (await tx.get(ref)).data() || {};
      const sent = (old.sent || []).filter((at) => now - at < 60 * MINUTE);
      if (
        sent.length >= MAX_CODES_PER_HOUR ||
        now - (sent.at(-1) || 0) < RESEND_WAIT_MS
      ) {
        return false;
      }
      if (byLink) {
        // Keeps a code that was sent before; both count for the limit.
        tx.set(ref, { sent: [...sent, now] }, { merge: true });
        return true;
      }
      tx.set(ref, {
        hash: hash(code, salt),
        salt,
        attempts: 0,
        expiresAt: Timestamp.fromMillis(now + CODE_TTL_MS),
        sent: [...sent, now],
      });
      return true;
    });
    if (!allowed) {
      console.warn("Password reset email not sent: too many requests");
      return answer;
    }
    try {
      const mail = byLink
        ? buildLinkEmail(
            email,
            await auth.generatePasswordResetLink(email),
            data?.language
          )
        : buildEmail(code, data?.language);
      await sendMail({ to: email, ...mail });
    } catch (e) {
      console.error("Password reset email failed", e?.message);
      throw new HttpsError("failed-precondition", "Email could not be sent", {
        reason: "no-mail",
      });
    }
    return answer;
  }

  async function confirm({ data }, now = Date.now()) {
    const email = readEmail(data?.email);
    const code = String(data?.otp || "").trim();
    const password = String(data?.newPassword ?? "");
    if (password.length < 6 || password.length > 128) {
      throw new HttpsError("invalid-argument", "Password too short or long", {
        reason: "password",
      });
    }
    const wrong = () =>
      new HttpsError("permission-denied", "Wrong or expired code", {
        reason: "code",
      });
    if (!/^\d{6}$/.test(code)) throw wrong();
    const user = await findUser(email);
    if (!user) throw wrong();

    const ref = db.collection(COLLECTION).doc(user.uid);
    // The result is returned, not thrown: throwing would undo the attempt count.
    const ok = await db.runTransaction(async (tx) => {
      const saved = (await tx.get(ref)).data();
      if (
        !saved?.hash ||
        saved.attempts >= MAX_ATTEMPTS ||
        now > saved.expiresAt.toMillis()
      ) {
        return false;
      }
      const same = crypto.timingSafeEqual(
        Buffer.from(hash(code, saved.salt)),
        Buffer.from(saved.hash)
      );
      // A code works once. The send times stay, for the hourly limit.
      tx.update(
        ref,
        same ? { hash: null, salt: null } : { attempts: saved.attempts + 1 }
      );
      return same;
    });
    if (!ok) throw wrong();

    // The code proves the email address, as Firebase's own reset link does.
    await auth.updateUser(user.uid, { password, emailVerified: true });
    // Whoever knew the old password is signed out on every device.
    await auth.revokeRefreshTokens(user.uid);
    return { ok: true };
  }

  return { request, confirm };
}

function createFunctions(deps) {
  const service = createService(deps);
  const options = { region: REGION, maxInstances: 5 };
  return {
    requestPasswordReset: onCall(options, (r) => service.request(r)),
    confirmPasswordReset: onCall(options, (r) => service.confirm(r)),
  };
}

module.exports = { buildEmail, buildLinkEmail, createFunctions, createService };
