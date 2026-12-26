const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("crypto");
const r = require("./whatsapp_rules");

const ist = (text) => Date.parse(`${text}+05:30`);
const PHONE = "919876543210";
const customer = { mobile: "98765 43210", currentPendingAmount: 500 };

test("phone numbers become 91 + 10 digits, anything else is refused", () => {
  for (const raw of ["9876543210", "+91 98765-43210", "09876543210", "00919876543210"]) {
    assert.equal(r.normalizePhone(raw), PHONE);
  }
  for (const raw of ["", null, "12345", "1234567890", "+14155550100"]) {
    assert.equal(r.normalizePhone(raw), "");
  }
});

test("amounts are written like in the app", () => {
  assert.equal(r.formatAmount(500), "500");
  assert.equal(r.formatAmount(125000), "1,25,000");
  assert.equal(r.formatAmount(2500.5), "2,500.50");
  assert.equal(r.formatAmount(0.1 + 0.2), "0.30");
});

test("sending hours are 9 AM to 8 PM in India", () => {
  assert.equal(r.withinSendingHours(ist("2026-12-25T08:59")), false);
  assert.equal(r.withinSendingHours(ist("2026-12-25T09:00")), true);
  assert.equal(r.withinSendingHours(ist("2026-12-25T19:59")), true);
  assert.equal(r.withinSendingHours(ist("2026-12-25T20:00")), false);
});

test("day and month follow the clock in India", () => {
  const justAfterMidnight = ist("2027-01-01T00:10");
  assert.equal(r.dayKey(justAfterMidnight), "2027-01-01");
  assert.equal(r.monthKey(justAfterMidnight), "2027-01");
  assert.equal(r.formatDate(justAfterMidnight), "01 Jan 2027");
});

test("next run of a weekly and a monthly schedule", () => {
  const friday = ist("2026-12-25T10:05"); // a Friday
  const next = (s, from = friday) => r.nextRunAt(s, from);
  const weekly = { frequency: "weekly", hour: 10 };
  assert.equal(next({ ...weekly, day: 1 }), ist("2026-12-28T10:00"));
  assert.equal(next({ ...weekly, day: 5 }), ist("2027-01-01T10:00"));
  assert.equal(next({ ...weekly, day: 5, hour: 11 }), ist("2026-12-25T11:00"));
  const monthly = { frequency: "monthly", hour: 9 };
  assert.equal(next({ ...monthly, day: 28 }), ist("2026-12-28T09:00"));
  assert.equal(next({ ...monthly, day: 5 }), ist("2027-01-05T09:00"));
});

test("a schedule with a wrong value is refused", () => {
  const good = {
    enabled: true, frequency: "weekly", day: 1, hour: 10, minAmount: 100, language: "mr",
  };
  assert.deepEqual(r.parseSchedule(good), good);
  for (const bad of [
    { day: 8 }, { day: 0 }, { day: 1.5 }, { hour: 8 }, { hour: 20 },
    { minAmount: -1 }, { language: "fr" }, { frequency: "daily" },
  ]) {
    assert.equal(r.parseSchedule({ ...good, ...bad }), null, JSON.stringify(bad));
  }
  assert.equal(r.parseSchedule(null), null);
});

test("order dues leave out cancelled and billed orders", () => {
  const order = (status, remainingAmount, more = {}) => ({
    customerId: "c1", status, remainingAmount, ...more,
  });
  const { due, unclear } = r.orderDues([
    order(0, 100), order(3, 50), order(4, 1000), order(5, 1000),
    order(1, 1000, { isDeleted: true }),
    order(1, 70, { customerId: "local_4", customerContact: "9876543210" }),
  ]);
  assert.deepEqual([...due], [["c1", 150]]);
  assert.deepEqual([...unclear], [PHONE]);
});

test("the amount is the balance plus open orders", () => {
  const plan = r.planReminder({
    customer, orderDue: 250.5, agreedPhone: PHONE, expected: 750.5,
  });
  assert.deepEqual(plan, { phone: PHONE, amount: 750.5 });
});

test("reasons why a customer gets no reminder", () => {
  const base = { customer, agreedPhone: PHONE };
  const reason = (change) => r.planReminder({ ...base, ...change }).skip;
  assert.equal(reason({ customer: undefined }), "not_synced");
  assert.equal(reason({ customer: { ...customer, isDeleted: true } }), "not_synced");
  assert.equal(reason({ customer: { ...customer, mobile: "123" } }), "no_phone");
  // The app saves a changed number in "contact"; an old "mobile" must not win.
  assert.equal(
    reason({ customer: { ...customer, mobile: "9000000009", contact: "98765 43210" } }),
    undefined
  );
  assert.equal(
    reason({ customer: { ...customer, contact: "9000000009" } }),
    "no_agreement"
  );
  assert.equal(reason({ agreedPhone: undefined }), "no_agreement");
  assert.equal(reason({ agreedPhone: "919999999999" }), "no_agreement");
  assert.equal(reason({ expected: 400 }), "not_synced");
  assert.equal(reason({ unclear: new Set([PHONE]) }), "not_synced");
  assert.equal(reason({ orderDue: -500 }), "nothing_due");
  assert.equal(reason({ minAmount: 501 }), "below_minimum");
});

test("message values are safe for WhatsApp", () => {
  const m = r.templateMessage({
    to: PHONE, language: "xx", name: "Asha\n\tPatil     Jr", shop: "S",
    amount: 1000, date: "25 Dec 2026", shopPhone: "1", ref: "o|m",
  });
  assert.equal(m.template.language.code, "en");
  assert.deepEqual(
    m.template.components[0].parameters.map((p) => p.text),
    ["Asha Patil Jr", "S", "1,000", "25 Dec 2026", "1"]
  );
});

test("only calls signed by Meta are accepted", () => {
  const body = Buffer.from('{"a":1}');
  const sign = (secret) =>
    `sha256=${crypto.createHmac("sha256", secret).update(body).digest("hex")}`;
  assert.equal(r.validSignature(body, sign("s"), "s"), true);
  assert.equal(r.validSignature(body, sign("other"), "s"), false);
  assert.equal(r.validSignature(body, undefined, "s"), false);
  assert.equal(r.validSignature(body, sign(""), ""), false);
});

test("STOP is understood in three languages, other answers are not", () => {
  for (const t of ["STOP", " stop. ", "बंद करा", "रोकें"]) assert.equal(r.isStop(t), true, t);
  for (const t of ["I will stop by tomorrow", "ok", "", undefined]) assert.equal(r.isStop(t), false);
});

test("a later status is never undone", () => {
  assert.equal(r.nextStatus("accepted", "delivered"), "delivered");
  assert.equal(r.nextStatus("read", "sent"), null);
  assert.equal(r.nextStatus("accepted", "failed"), "failed");
  assert.equal(r.nextStatus("delivered", "failed"), null);
  assert.equal(r.nextStatus("failed", "failed"), null);
  assert.equal(r.nextStatus("accepted", "played"), null);
});

test("webhook: price category and template changes to marketing are seen", () => {
  const call = (field, value) => r.parseWebhook({ entry: [{ changes: [{ field, value }] }] });
  const status = (category) =>
    call("messages", {
      statuses: [{ status: "sent", biz_opaque_callback_data: "o|m", pricing: { category } }],
    }).marketing;
  assert.equal(status("marketing"), true);
  assert.equal(status("utility"), false);
  const update = (value) => call("template_category_update", value).marketing;
  const name = { message_template_name: "pending_reminder" };
  assert.equal(update({ ...name, new_category: "UTILITY", correct_category: "MARKETING" }), true);
  assert.equal(update({ ...name, previous_category: "MARKETING", new_category: "UTILITY" }), false);
  assert.equal(update({ message_template_name: "x", new_category: "MARKETING" }), false);
  assert.deepEqual(r.parseWebhook(undefined), { statuses: [], stops: [], marketing: false });
});
