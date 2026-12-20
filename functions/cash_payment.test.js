const test = require("node:test");
const assert = require("node:assert/strict");
const { normalizeCashTransaction } = require("./cash_payment");

const now = Date.parse("2026-12-20T06:00:00.000Z");

test("legacy amount-only cash activation still validates", () => {
  const result = normalizeCashTransaction(
    { amount: 7999, note: "counter cash" },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(result.error, undefined);
  assert.equal(result.value.amount, 7999);
  assert.equal(result.value.paymentMethod, "cash");
  assert.equal(result.value.receiptNumber, null);
  assert.equal(result.value.detailed, false);
});

test("detailed cash receipt requires receipt, payer, collector, and date", () => {
  const missing = normalizeCashTransaction(
    { amount: 7999, paymentMethod: "cash" },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(missing.error, "Receipt number is required.");

  const ok = normalizeCashTransaction(
    {
      amount: 7999,
      paymentMethod: "cash",
      receiptNumber: "RCPT-120",
      paymentReceivedAt: "2026-12-20",
      payerName: "Rahul Hajare",
      collectedBy: "Admin Desk",
    },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(ok.error, undefined);
  assert.equal(ok.value.receiptNumber, "RCPT-120");
  assert.equal(ok.value.detailed, true);
});

test("non-cash methods require a reference number", () => {
  const result = normalizeCashTransaction(
    {
      amount: 7999,
      paymentMethod: "upi",
      receiptNumber: "RCPT-121",
      paymentReceivedAt: "2026-12-20",
      payerName: "Rahul Hajare",
      collectedBy: "Admin Desk",
    },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(result.error, "Reference number is required for non-cash payments.");
});

test("amount different from plan price needs an adjustment reason", () => {
  const result = normalizeCashTransaction(
    {
      amount: 7000,
      paymentMethod: "cash",
      receiptNumber: "RCPT-122",
      paymentReceivedAt: "2026-12-20",
      payerName: "Rahul Hajare",
      collectedBy: "Admin Desk",
    },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(result.error, "Explain why the amount differs from the plan price.");
});

test("future payment dates are rejected", () => {
  const result = normalizeCashTransaction(
    {
      amount: 7999,
      paymentMethod: "cash",
      receiptNumber: "RCPT-123",
      paymentReceivedAt: "2026-12-25",
      payerName: "Rahul Hajare",
      collectedBy: "Admin Desk",
    },
    { payableAmount: 7999, nowMs: now }
  );
  assert.equal(result.error, "Payment date cannot be in the future.");
});
