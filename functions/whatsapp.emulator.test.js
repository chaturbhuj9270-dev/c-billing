/** Runs against the Firestore emulator: npm run test:whatsapp */
const test = require("node:test");
const assert = require("node:assert/strict");
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Needs the Firestore emulator: npm run test:whatsapp");
}
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const { createService } = require("./whatsapp");
const { nextRunAt, normalizePhone } = require("./whatsapp_rules");

const PROJECT = "demo-cbilling";
initializeApp({ projectId: PROJECT });
const db = getFirestore();
const HOST = `http://${process.env.FIRESTORE_EMULATOR_HOST}`;
const ist = (text) => Date.parse(`${text}+05:30`);
const NOON = ist("2026-12-25T12:00"); // Friday
const DAY = 86400000;

let sent;
let answer;
let paid;
const service = createService({
  db,
  resolveSubscriptionAccess: async () => ({ allowed: paid }),
  send: async (config, message) => {
    sent.push(message);
    return answer(message);
  },
});
const owner = { auth: { uid: "o" } };
const staff = { auth: { uid: "e" } };
const send = (items, now = NOON, who = owner) =>
  service.sendNow({ ...who, data: { items } }, now);
const code = (expected) => (e) => e.code === expected || e.message === expected;
const get = async (path) => (await db.doc(path).get()).data();
const customer = (id, amount, mobile) =>
  db.doc(`users/o/customers/${id}`).set({
    name: `Name ${id}`, mobile, currentPendingAmount: amount,
  });
const amountOf = (m) => m.template.components[0].parameters[2].text;

test.beforeEach(async () => {
  await fetch(`${HOST}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, {
    method: "DELETE",
  });
  sent = [];
  paid = true;
  answer = (m) => `wamid.${m.to}`;
  await Promise.all([
    db.doc("app_config/whatsapp").set({ enabled: true, phoneNumberId: "1" }),
    db.doc("users/o").set({ email: "o@x" }),
    db.doc("users/e").set({
      role: "employee", tenantOwnerId: "o", active: true, allowedModules: ["customers"],
    }),
    db.doc("users/o/shop_details/main").set({ shopName: "Test Shop", phone: "020123" }),
    customer("a", 500, "9876543210"),
    customer("b", 1000, "9876543211"),
    db.doc("users/o/eventOrders/1").set({ customerId: "a", status: 1, remainingAmount: 250 }),
    db.doc("users/o/eventOrders/2").set({ customerId: "a", status: 4, remainingAmount: 900 }),
  ]);
  await service.saveSettings({ ...owner, data: { agree: ["a", "b"] } }, NOON);
});

test("sends balance plus open orders and changes no customer or order", async () => {
  const read = async () =>
    JSON.stringify(
      await Promise.all(
        ["customers", "eventOrders"].map(async (c) =>
          (await db.collection(`users/o/${c}`).get()).docs.map((d) => d.data())
        )
      )
    );
  const before = await read();
  const result = await send([{ id: "a", amount: 750 }, { id: "b", amount: 1000 }]);
  assert.equal(result.sent, 2);
  assert.deepEqual(sent.map(amountOf).sort(), ["1,000", "750"]);
  assert.equal(await read(), before);
  const saved = await get("users/o/whatsapp_messages/2026-12-25_a");
  assert.equal(saved.status, "accepted");
  assert.equal(saved.waId, "wamid.919876543210");
  const names = (await db.doc("users/o").listCollections()).map((c) => c.id).sort();
  assert.deepEqual(names, [
    "customers", "eventOrders", "shop_details", "whatsapp", "whatsapp_messages",
  ]);
});

test("an amount that differs from the screen is not sent", async () => {
  const result = await send([{ id: "a", amount: 500 }]);
  assert.deepEqual(result.details, { a: "not_synced" });
  assert.equal(sent.length, 0);
});

test("one reminder a day, also when two phones send at the same moment", async () => {
  const items = [{ id: "b", amount: 1000 }];
  const both = await Promise.all([send(items), send(items, NOON, staff)]);
  assert.equal(both[0].sent + both[1].sent, 1);
  assert.equal((await send(items)).details.b, "already_today");
  assert.equal(sent.length, 1);
  assert.equal((await get("users/o/whatsapp/main")).monthCount, 1);
  assert.equal((await get("whatsapp_usage/2026-12-25")).count, 1);
  assert.equal((await send(items, NOON + DAY)).sent, 1);
});

test("a refused message can be sent again, an unclear one can not", async () => {
  const items = [{ id: "b", amount: 1000 }];
  answer = () => { throw Object.assign(new Error("no"), { code: 131026, rejected: true }); };
  assert.equal((await send(items)).failed, 1);
  assert.equal((await get("users/o/whatsapp/main")).monthCount, 0);
  answer = () => { throw new Error("timeout"); };
  assert.equal((await send(items)).sent, 1);
  assert.equal((await get("users/o/whatsapp_messages/2026-12-25_b")).status, "unknown");
  assert.equal((await send(items)).details.b, "already_today");
  assert.equal(sent.length, 2);
});

test("a problem with token or payment stops the rest", async () => {
  const items = [];
  await Promise.all(
    Array.from({ length: 20 }, async (_, i) => {
      items.push({ id: `x${i}`, amount: 10 });
      await customer(`x${i}`, 10, `98000000${10 + i}`);
    })
  );
  await service.saveSettings({ ...owner, data: { agree: items.map((i) => i.id) } });
  answer = () => { throw Object.assign(new Error("token"), { code: 190, rejected: true }); };
  const result = await send(items);
  assert.ok(sent.length <= 5);
  assert.equal(result.failed + result.skipped.service, 20);
  assert.equal((await get("users/o/whatsapp/main")).monthCount, 0);
});

test("month limit of the shop and day limit of all shops", async () => {
  const items = [{ id: "a", amount: 750 }, { id: "b", amount: 1000 }];
  await db.doc("app_config/whatsapp").update({ monthlyLimit: 1 });
  assert.deepEqual((await send(items)).skipped, { month_limit: 1 });
  assert.equal(sent.length, 1);
  await db.doc("app_config/whatsapp").update({ monthlyLimit: 500, dailyLimit: 1 });
  assert.deepEqual((await send(items)).skipped, { already_today: 1, day_limit: 1 });
  assert.equal((await send(items, ist("2027-01-02T12:00"))).sent, 1);
  assert.equal((await get("users/o/whatsapp/main")).monthCount, 1);
});

test("refused: night, switched off, no shop phone, bad input", async () => {
  const items = [{ id: "b", amount: 1000 }];
  await assert.rejects(send(items, ist("2026-12-25T21:00")), code("outside_hours"));
  await assert.rejects(send([]), code("invalid-argument"));
  await assert.rejects(send([{ id: "x/y", amount: 1 }]), code("invalid-argument"));
  await assert.rejects(send([{ id: "b" }]), code("invalid-argument"));
  await db.doc("users/o/shop_details/main").update({ phone: "" });
  await assert.rejects(send(items), code("shop_details"));
  await db.doc("app_config/whatsapp").update({ enabled: false });
  await assert.rejects(send(items), code("not_ready"));
  assert.equal(sent.length, 0);
});

test("rights: sign-in, Customers module, active staff, subscription", async () => {
  const items = [{ id: "b", amount: 1000 }];
  await assert.rejects(send(items, NOON, {}), code("unauthenticated"));
  await db.doc("users/e").update({ allowedModules: ["billing"] });
  await assert.rejects(send(items, NOON, staff), code("permission-denied"));
  await db.doc("users/e").update({ allowedModules: ["customers"], active: false });
  await assert.rejects(send(items, NOON, staff), code("permission-denied"));
  await db.doc("users/e").update({ active: true });
  const schedule = {
    enabled: true, frequency: "weekly", day: 5, hour: 12, minAmount: 0, language: "en",
  };
  await assert.rejects(
    service.saveSettings({ ...staff, data: { schedule } }), code("permission-denied")
  );
  paid = false;
  await assert.rejects(send(items), code("permission-denied"));
  await assert.rejects(service.status(owner), code("permission-denied"));
  assert.equal(sent.length, 0);
});

test("agreement: belongs to the number and can be taken back", async () => {
  await customer("b", 1000, "9876500000");
  assert.equal((await send([{ id: "b", amount: 1000 }])).details.b, "no_agreement");
  const { agreed } = await service.saveSettings({ ...staff, data: { disagree: ["a"] } });
  assert.deepEqual(agreed, { b: "919876543211" });
  assert.equal((await send([{ id: "a", amount: 750 }])).details.a, "no_agreement");
});

const saveSchedule = (change = {}, now = NOON) =>
  service.saveSettings({
    ...owner,
    data: {
      schedule: {
        enabled: true, frequency: "weekly", day: 6, hour: 10, minAmount: 800,
        language: "mr", ...change,
      },
    },
  }, now);
const SATURDAY = ist("2026-12-26T10:05");

test("schedule: runs once at its time, for those above the minimum", async () => {
  await saveSchedule();
  assert.equal(await service.runSchedules(ist("2026-12-26T09:05")), 0);
  assert.equal(await service.runSchedules(SATURDAY), 1);
  assert.deepEqual(sent.map((m) => m.to), [normalizePhone("9876543211")]);
  assert.equal(sent[0].template.language.code, "mr");
  assert.equal(await service.runSchedules(SATURDAY + 3600000), 0);
  const due = await get("whatsapp_due/o");
  assert.equal(due.at.toMillis(), ist("2027-01-02T10:00"));
  await saveSchedule({ enabled: false });
  assert.equal(await get("whatsapp_due/o"), undefined);
  const state = await service.status(owner, SATURDAY);
  assert.equal(state.schedule.enabled, false);
  assert.equal(state.lastRun.sent, 1);
  assert.equal(state.monthCount, 1);
  assert.equal(state.history[0].name, "Name b");
});

test("schedule: goes on tomorrow when the day limit is used up", async () => {
  await db.doc("app_config/whatsapp").update({ dailyLimit: 1 });
  await saveSchedule({ minAmount: 0 });
  await service.runSchedules(SATURDAY);
  await service.runSchedules(SATURDAY + DAY);
  await service.runSchedules(SATURDAY + 2 * DAY);
  assert.equal(new Set(sent.map((m) => m.to)).size, 2);
  assert.equal(sent.length, 2);
  assert.equal((await get("whatsapp_due/o")).at.toMillis(), ist("2027-01-02T10:00"));
});

test("schedule: an old missed run, an unpaid shop and a deleted shop send nothing", async () => {
  await saveSchedule();
  await service.runSchedules(SATURDAY + 3 * DAY);
  assert.equal((await get("whatsapp_due/o")).at.toMillis(), ist("2027-01-02T10:00"));
  paid = false;
  await service.runSchedules(ist("2027-01-02T10:05"));
  assert.equal((await get("whatsapp_due/o")).at.toMillis(), ist("2027-01-09T10:00"));
  await db.doc("whatsapp_due/gone").set({ at: Timestamp.fromMillis(NOON) });
  await service.runSchedules(NOON + 60000);
  assert.equal(await get("whatsapp_due/gone"), undefined);
  assert.equal(sent.length, 0);
});

test("schedule: a change during the run is kept", async () => {
  await saveSchedule();
  const wanted = { frequency: "weekly", day: 3, hour: 15 };
  answer = async () => {
    await saveSchedule(wanted, SATURDAY);
    return "id";
  };
  await service.runSchedules(SATURDAY);
  assert.equal((await get("whatsapp_due/o")).at.toMillis(), nextRunAt(wanted, SATURDAY));
});

const webhook = (value, field = "messages") =>
  service.handleWebhook({ entry: [{ changes: [{ field, value }] }] });
const statusCall = (status, more = {}) =>
  webhook({ statuses: [{ status, biz_opaque_callback_data: "o|2026-12-25_b", ...more }] });

test("webhook: delivery, failure gives the message back once", async () => {
  await send([{ id: "b", amount: 1000 }]);
  await statusCall("sent");
  await statusCall("failed", { errors: [{ code: 131026 }] });
  await statusCall("failed", { errors: [{ code: 131026 }] });
  const saved = await get("users/o/whatsapp_messages/2026-12-25_b");
  assert.equal(saved.status, "failed");
  assert.equal(saved.code, 131026);
  assert.equal((await get("users/o/whatsapp/main")).monthCount, 0);
  assert.equal((await send([{ id: "b", amount: 1000 }])).sent, 1);
  await statusCall("read");
  await statusCall("delivered");
  assert.equal((await get("users/o/whatsapp_messages/2026-12-25_b")).status, "read");
  await webhook({ statuses: [{ status: "sent", biz_opaque_callback_data: "o|none" }] });
});

test("webhook: STOP blocks the number", async () => {
  await webhook({ messages: [{ from: "919876543211", text: { body: "Stop" } }] });
  assert.equal((await send([{ id: "b", amount: 1000 }])).details.b, "stopped");
  assert.equal(sent.length, 0);
});

test("webhook: marketing price pauses all sending, unless allowed", async () => {
  await send([{ id: "b", amount: 1000 }]);
  await db.doc("app_config/whatsapp").update({ allowMarketing: true });
  await statusCall("sent", { pricing: { category: "marketing" } });
  assert.equal((await service.status(owner, NOON)).ready, true);
  await db.doc("app_config/whatsapp").update({ allowMarketing: false });
  await statusCall("delivered", { pricing: { category: "marketing" } });
  const state = await service.status(owner, NOON);
  assert.equal(state.ready, false);
  assert.equal(state.paused, true);
});

test("the phone app cannot read or write this data directly", async () => {
  const part = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const token = `${part({ alg: "none", typ: "JWT" })}.${part({
    sub: "o", user_id: "o", iat: 1, exp: 9999999999,
    iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT,
  })}.`;
  await db.doc("users/o").update({ subscriptionStatus: "active" });
  const call = (path, method = "GET") =>
    fetch(`${HOST}/v1/projects/${PROJECT}/databases/(default)/documents/${path}`, {
      method,
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      ...(method === "PATCH" && { body: JSON.stringify({ fields: {} }) }),
    }).then((res) => res.status);
  assert.equal(await call("users/o/customers/a"), 200);
  for (const path of [
    "users/o/whatsapp/main", "users/o/whatsapp/agreed", "users/o/whatsapp_messages/x",
    "whatsapp_due/o", "whatsapp_usage/2026-12-25", "whatsapp_blocked/919876543211",
  ]) {
    assert.equal(await call(path), 403, path);
    assert.equal(await call(path, "PATCH"), 403, path);
  }
  assert.equal(await call("app_config/whatsapp", "PATCH"), 403);
});
