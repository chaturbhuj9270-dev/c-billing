/**
 * Validation for admin cash / offline subscription receipts.
 * Paid access fields stay the same; these helpers only sanitize the cash book.
 */

const PAYMENT_METHODS = new Set(["cash", "upi", "bank", "cheque", "other"]);
const RECEIPT_PATTERN = /^[A-Za-z0-9][A-Za-z0-9/_-]{1,39}$/;

function clip(value, max) {
  if (typeof value !== "string") return "";
  return value.trim().slice(0, max);
}

function isDetailedCashRequest(data = {}) {
  return (
    data.paymentMethod != null ||
    data.receiptNumber != null ||
    data.paymentReceivedAt != null ||
    data.collectedBy != null ||
    data.payerName != null
  );
}

function parsePaymentReceivedAt(value, nowMs = Date.now()) {
  if (value == null || value === "") return { date: null };
  const ms = Date.parse(String(value));
  if (!Number.isFinite(ms)) {
    return { error: "Payment date is invalid." };
  }
  if (ms > nowMs + 24 * 60 * 60 * 1000) {
    return { error: "Payment date cannot be in the future." };
  }
  return { date: new Date(ms) };
}

function normalizeCashTransaction(data = {}, { payableAmount, nowMs = Date.now() } = {}) {
  const amount = Number(data.amount);
  if (!Number.isFinite(amount) || amount <= 0) {
    return { error: "Cash amount must be greater than 0." };
  }

  const detailed = isDetailedCashRequest(data);
  const paymentMethod = (clip(data.paymentMethod, 20) || "cash").toLowerCase();
  if (!PAYMENT_METHODS.has(paymentMethod)) {
    return { error: "Payment method must be cash, upi, bank, cheque, or other." };
  }

  const receiptNumber = clip(data.receiptNumber, 40);
  if (detailed && !receiptNumber) {
    return { error: "Receipt number is required." };
  }
  if (receiptNumber && !RECEIPT_PATTERN.test(receiptNumber)) {
    return {
      error:
        "Receipt number must be 2-40 letters, numbers, slash, dash, or underscore.",
    };
  }

  const referenceNumber = clip(data.referenceNumber, 80);
  if (detailed && paymentMethod !== "cash" && !referenceNumber) {
    return { error: "Reference number is required for non-cash payments." };
  }

  const received = parsePaymentReceivedAt(data.paymentReceivedAt, nowMs);
  if (received.error) return received;
  if (detailed && !received.date) {
    return { error: "Payment date is required." };
  }

  const payerName = clip(data.payerName, 120);
  const payerPhone = clip(data.payerPhone, 20);
  const collectedBy = clip(data.collectedBy, 120);
  const collectionPlace = clip(data.collectionPlace, 120);
  const adjustmentReason = clip(data.adjustmentReason, 200);
  const note = clip(data.note, 500);

  if (detailed && !collectedBy) {
    return { error: "Collected by is required." };
  }
  if (detailed && !payerName) {
    return { error: "Payer name is required." };
  }

  const listPrice = Number(payableAmount);
  if (
    detailed &&
    Number.isFinite(listPrice) &&
    Math.abs(amount - listPrice) >= 1 &&
    !adjustmentReason
  ) {
    return { error: "Explain why the amount differs from the plan price." };
  }

  return {
    value: {
      amount,
      paymentMethod,
      receiptNumber: receiptNumber || null,
      referenceNumber: referenceNumber || null,
      paymentReceivedAt: received.date,
      payerName: payerName || null,
      payerPhone: payerPhone || null,
      collectedBy: collectedBy || null,
      collectionPlace: collectionPlace || null,
      listPrice: Number.isFinite(listPrice) ? listPrice : null,
      adjustmentReason: adjustmentReason || null,
      note: note || null,
      detailed,
    },
  };
}

module.exports = {
  PAYMENT_METHODS,
  isDetailedCashRequest,
  parsePaymentReceivedAt,
  normalizeCashTransaction,
};
