/** Runs against the Firestore and Auth emulators: npm run test:phone */
const test = require("node:test");
const assert = require("node:assert/strict");
if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Needs the emulators: npm run test:phone");
}
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { createService, readPhone, callerIp } = require("./phone_login");

const PROJECT = "demo-cbilling";
initializeApp({ projectId: PROJECT });
const db = getFirestore();
const auth = getAuth();
const service = createService({ db, auth });
const PHONE = "9876543210";
const T0 = Date.now();

const login = (phone, password, { now = T0, ip = "1.1.1.1", by = service } = {}) =>
  by.resolve(
    { data: { phone, password }, rawRequest: { headers: { "x-forwarded-for": ip } } },
    now
  );
const reason = (value) => (e) => e.details?.reason === value;
const account = async (uid, password, profile, extra = {}) => {
  await auth.createUser({ uid, email: `${uid}@example.com`, password, ...extra });
  await db.doc(`users/${uid}`).set(profile);
};

test.beforeEach(async () => {
  await Promise.all([
    fetch(
      `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/accounts`,
      { method: "DELETE" }
    ),
    fetch(
      `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
      { method: "DELETE" }
    ),
  ]);
  await account("owner", "owner-secret", { contact: PHONE, subscriptionStatus: "active" });
});

test("an owner gets the email with the right password, however the number is typed", async () => {
  for (const typed of [PHONE, "+91 98765 43210", "09876543210", "91-9876543210"]) {
    assert.deepEqual(await login(typed, "owner-secret"), { email: "owner@example.com" });
  }
});

test("an employee's number works as the owner saved it", async () => {
  await account("staff", "staff-secret", { phone: "+91 98111 22333", role: "employee" });
  assert.deepEqual(await login("9811122333", "staff-secret"), { email: "staff@example.com" });
});

test("wrong password and unknown number give the same answer, without an email", async () => {
  const errors = [];
  for (const [phone, password] of [[PHONE, "bad-secret"], ["9000000000", "owner-secret"]]) {
    await login(phone, password).catch((e) => errors.push(e));
  }
  assert.equal(errors.length, 2);
  assert.equal(errors[0].details.reason, "wrong");
  assert.deepEqual(errors[0].toJSON(), errors[1].toJSON());
  assert.ok(!JSON.stringify(errors[0].toJSON()).includes("@"));
});

test("two accounts with one number: the password decides", async () => {
  await account("other", "other-secret", { contact: PHONE });
  assert.deepEqual(await login(PHONE, "other-secret"), { email: "other@example.com" });
  assert.deepEqual(await login(PHONE, "owner-secret"), { email: "owner@example.com" });
});

test("two accounts with the same number and password must use the email", async () => {
  await account("other", "owner-secret", { contact: PHONE });
  await assert.rejects(login(PHONE, "owner-secret"), reason("many"));
});

test("a disabled employee cannot sign in", async () => {
  await account("staff", "staff-secret", { phone: "9811122333" }, { disabled: true });
  await assert.rejects(login("9811122333", "staff-secret"), reason("wrong"));
});

test("a false email in the profile is not used", async () => {
  await db.doc("users/owner").update({ email: "victim@example.com" });
  assert.deepEqual(await login(PHONE, "owner-secret"), { email: "owner@example.com" });
});

test("ten wrong tries lock the number for 15 minutes, also when sent together", async () => {
  const tries = await Promise.allSettled(
    Array.from({ length: 12 }, () => login(PHONE, "bad-secret"))
  );
  assert.ok(tries.filter((t) => t.reason?.details?.reason === "wrong").length <= 10);
  await assert.doesNotReject(async () => {
    for (let i = 0; i < 10; i++) await login(PHONE, "bad-secret").catch(() => {});
  });
  await assert.rejects(login(PHONE, "owner-secret"), reason("too-many"));
  assert.ok(await login(PHONE, "owner-secret", { now: T0 + 16 * 60000 }));
});

test("a right sign-in clears the count of the number", async () => {
  for (let round = 0; round < 2; round++) {
    for (let i = 0; i < 8; i++) {
      await assert.rejects(login(PHONE, "bad-secret"), reason("wrong"));
    }
    await login(PHONE, "owner-secret");
  }
});

test("one address cannot try many numbers", async () => {
  const quick = createService({ db, auth, verify: async () => false });
  for (let i = 0; i < 60; i++) {
    await assert.rejects(login(`98000000${10 + i}`, "x", { by: quick }), reason("wrong"));
  }
  await assert.rejects(login("9700000000", "x", { by: quick }), reason("too-many"));
  await assert.rejects(login("9700000000", "x", { by: quick, ip: "2.2.2.2" }), reason("wrong"));
});

test("nothing in the profile changes, and the number is not stored readable", async () => {
  await login(PHONE, "bad-secret").catch(() => {});
  await login(PHONE, "owner-secret");
  assert.deepEqual((await db.doc("users/owner").get()).data(), {
    contact: PHONE,
    subscriptionStatus: "active",
  });
  const limits = await db.collection("phone_login_limits").get();
  assert.ok(limits.docs.every((d) => !d.id.includes(PHONE) && d.data().count));
});

test("bad numbers are refused, and an invented address is ignored", () => {
  for (const bad of ["", "12345", "1234567890", "98765432101", null]) {
    assert.throws(() => readPhone(bad), reason("phone"));
  }
  assert.equal(callerIp({ headers: { "x-forwarded-for": "9.9.9.9, 3.3.3.3" } }), "3.3.3.3");
});
