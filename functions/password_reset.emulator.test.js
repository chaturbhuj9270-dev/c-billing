/** Runs against the Firestore and Auth emulators: npm run test:password */
const test = require("node:test");
const assert = require("node:assert/strict");
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Needs the emulators: npm run test:password");
}
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { createService } = require("./password_reset");

const PROJECT = "demo-cbilling";
initializeApp({ projectId: PROJECT });
const db = getFirestore();
const auth = getAuth();
const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`;
const EMAIL = "owner@example.com";
const T0 = Date.now();
const MINUTE = 60000;

let mails;
let ready;
let mailFails;
const service = createService({
  db,
  auth,
  mailReady: () => ready,
  sendMail: async (mail) => {
    if (mailFails) throw new Error("smtp down");
    mails.push(mail);
  },
});
const ask = (now = T0, email = EMAIL, language) =>
  service.request({ data: { email, language } }, now);
const reset = (otp, now = T0, newPassword = "new-secret", email = EMAIL) =>
  service.confirm({ data: { email, otp, newPassword } }, now);
const lastCode = () => mails.at(-1).text.match(/\d{6}/)[0];
const otherThan = (code) => (code === "123456" ? "654321" : "123456");
const reason = (value) => (e) => e.details?.reason === value;
const signIn = async (password) =>
  (
    await fetch(
      `${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=x`,
      {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ email: EMAIL, password }),
      }
    )
  ).ok;

test.beforeEach(async () => {
  await Promise.all([
    fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/accounts`, { method: "DELETE" }),
    fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
      { method: "DELETE" }
    ),
  ]);
  mails = [];
  ready = true;
  mailFails = false;
  await auth.createUser({ uid: "o", email: EMAIL, password: "old-secret" });
});

test("the emailed code sets the new password, once", async () => {
  await ask(T0, " Owner@Example.com ");
  assert.equal(mails[0].to, EMAIL);
  const code = lastCode();
  await reset(code);
  assert.equal(await signIn("new-secret"), true);
  assert.equal(await signIn("old-secret"), false);
  assert.equal((await auth.getUser("o")).emailVerified, true);
  await assert.rejects(reset(code, T0, "third-secret"), reason("code"));
  assert.equal(await signIn("new-secret"), true);
});

test("the code is not stored readable, and other data is not touched", async () => {
  await db.doc("users/o").set({ shopName: "Demo", subscriptionStatus: "active" });
  await ask();
  const saved = JSON.stringify((await db.doc("password_reset_otps/o").get()).data());
  assert.ok(!saved.includes(lastCode()));
  await reset(lastCode());
  assert.deepEqual((await db.doc("users/o").get()).data(), {
    shopName: "Demo",
    subscriptionStatus: "active",
  });
});

test("five wrong codes stop even the right one", async () => {
  await ask();
  const code = lastCode();
  for (let i = 0; i < 5; i++) {
    await assert.rejects(reset(otherThan(code)), reason("code"));
  }
  await assert.rejects(reset(code), reason("code"));
  assert.equal(await signIn("old-secret"), true);
});

test("a code expires after 10 minutes, and a new one replaces it", async () => {
  await ask();
  const first = lastCode();
  await assert.rejects(reset(first, T0 + 11 * MINUTE), reason("code"));
  await ask(T0 + 2 * MINUTE);
  const second = lastCode();
  if (first !== second) {
    await assert.rejects(reset(first, T0 + 2 * MINUTE), reason("code"));
  }
  await reset(second, T0 + 2 * MINUTE);
});

test("limits emails: 45 seconds apart, five an hour, also after a reset", async () => {
  await ask();
  await ask(T0 + 10000);
  assert.equal(mails.length, 1);
  await reset(lastCode());
  for (let i = 1; i <= 6; i++) await ask(T0 + i * MINUTE);
  assert.equal(mails.length, 5);
  await ask(T0 + 61 * MINUTE);
  assert.equal(mails.length, 6);
});

test("does not tell whether an account exists", async () => {
  assert.deepEqual(await ask(T0, "nobody@example.com"), await ask());
  assert.equal(mails.length, 1);
  await assert.rejects(reset("123456", T0, "new-secret", "nobody@example.com"), reason("code"));
});

test("a deactivated employee gets no code", async () => {
  await auth.updateUser("o", { disabled: true });
  await ask();
  assert.equal(mails.length, 0);
});

test("without email sending the app is told to use the link", async () => {
  ready = false;
  await assert.rejects(ask(), reason("no-mail"));
  await assert.rejects(ask(T0, "nobody@example.com"), reason("no-mail"));
  ready = true;
  mailFails = true;
  await assert.rejects(ask(), reason("no-mail"));
});

test("refuses a short password without using up the code", async () => {
  await ask();
  await assert.rejects(reset(lastCode(), T0, "12345"), reason("password"));
  await assert.rejects(ask(T0, "not-an-email"), reason("email"));
  await reset(lastCode());
});

test("the link email opens Firebase's reset and keeps an earlier code", async () => {
  const link = (now, email = EMAIL) =>
    service.request({ data: { email, link: true } }, now);
  await ask();
  const code = lastCode();
  await link(T0 + 10000); // Too soon.
  assert.equal(mails.length, 1);
  assert.deepEqual(await link(T0, "nobody@example.com"), await link(T0 + MINUTE));
  assert.equal(mails.length, 2);
  const url = new URL(mails[1].text.match(/https?:\S+/)[0]);
  assert.equal(url.searchParams.get("mode"), "resetPassword");
  assert.ok(url.searchParams.get("oobCode"));
  await reset(code, T0 + 2 * MINUTE);
  assert.equal(await signIn("new-secret"), true);
});

test("writes the email in the user's language", async () => {
  await ask(T0, EMAIL, "Marathi");
  assert.match(mails[0].text, /तुमचा/);
});
