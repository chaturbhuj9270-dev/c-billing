/**
 * Rules of the WhatsApp pending-amount reminders. No Firebase or network here,
 * so every rule can be tested on its own.
 */
const crypto = require("crypto");

const TEMPLATE_NAME = "pending_reminder";
const LANGUAGES = ["en", "hi", "mr"];
const MAX_PER_SEND = 200;
const FIRST_HOUR = 9;
const LAST_HOUR = 20; // Sending stops at 8 PM.
const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;
const MONTHS = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun",
  "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
];

/** Order status index in the app: 4 cancelled, 5 converted to a bill. */
const OPEN_ORDER_STATUSES = [0, 1, 2, 3];

/** India mobile number as 91XXXXXXXXXX, or "" when it is not one. */
function normalizePhone(raw) {
  let digits = String(raw ?? "").replace(/\D/g, "");
  if (digits.startsWith("00")) digits = digits.slice(2);
  if (digits.length === 11 && digits.startsWith("0")) digits = digits.slice(1);
  if (digits.length === 10) digits = `91${digits}`;
  return /^91[6-9]\d{9}$/.test(digits) ? digits : "";
}

/** Date parts on the clock in India. */
function istParts(ms) {
  const d = new Date(ms + IST_OFFSET_MS);
  return {
    year: d.getUTCFullYear(),
    month: d.getUTCMonth(),
    date: d.getUTCDate(),
    weekday: d.getUTCDay() || 7, // Monday 1 … Sunday 7
    hour: d.getUTCHours(),
  };
}

const two = (n) => String(n).padStart(2, "0");
const monthKey = (ms) => {
  const p = istParts(ms);
  return `${p.year}-${two(p.month + 1)}`;
};
const dayKey = (ms) => `${monthKey(ms)}-${two(istParts(ms).date)}`;

function formatDate(ms) {
  const p = istParts(ms);
  return `${two(p.date)} ${MONTHS[p.month]} ${p.year}`;
}

function withinSendingHours(ms) {
  const { hour } = istParts(ms);
  return hour >= FIRST_HOUR && hour < LAST_HOUR;
}

const roundMoney = (n) => Math.round((Number(n) || 0) * 100) / 100;

/** 125000 -> 1,25,000 and 2500.5 -> 2,500.50, like the app. */
function formatAmount(amount) {
  const value = roundMoney(amount);
  return value.toLocaleString("en-IN", {
    minimumFractionDigits: Number.isInteger(value) ? 0 : 2,
    maximumFractionDigits: 2,
  });
}

/** Message values may not hold line breaks, tabs or long runs of spaces. */
const cleanText = (value, max = 60) =>
  String(value ?? "").replace(/\s+/g, " ").trim().slice(0, max);

function customerName(customer) {
  const full = [customer.firstName, customer.middleName, customer.lastName]
    .map((part) => cleanText(part))
    .filter(Boolean)
    .join(" ");
  return cleanText(customer.name) || full || "Customer";
}

/** Validated schedule, or null when a value is not allowed. */
function parseSchedule(raw) {
  const s = raw && typeof raw === "object" ? raw : {};
  const schedule = {
    enabled: s.enabled === true,
    frequency: s.frequency,
    day: Number(s.day),
    hour: Number(s.hour),
    minAmount: roundMoney(s.minAmount),
    language: s.language,
  };
  const lastDay = schedule.frequency === "weekly" ? 7 : 28;
  const ok =
    ["weekly", "monthly"].includes(schedule.frequency) &&
    Number.isInteger(schedule.day) &&
    schedule.day >= 1 &&
    schedule.day <= lastDay &&
    Number.isInteger(schedule.hour) &&
    schedule.hour >= FIRST_HOUR &&
    schedule.hour < LAST_HOUR &&
    schedule.minAmount >= 0 &&
    LANGUAGES.includes(schedule.language);
  return ok ? schedule : null;
}

/** First moment of [schedule] after [afterMs]. */
function nextRunAt(schedule, afterMs) {
  const p = istParts(afterMs);
  const at = (month, date) =>
    Date.UTC(p.year, month, date, schedule.hour) - IST_OFFSET_MS;
  if (schedule.frequency === "weekly") {
    const run = at(p.month, p.date + ((schedule.day - p.weekday + 7) % 7));
    return run > afterMs ? run : run + 7 * DAY_MS;
  }
  const run = at(p.month, schedule.day);
  return run > afterMs ? run : at(p.month + 1, schedule.day);
}

/**
 * What customers owe for open orders, as on the Customers page.
 * An order can still point to a customer number of one phone ("local_12").
 * That amount cannot be assigned, so its phone number is returned in
 * [unclear] and the customer is not messaged with an amount that is too low.
 */
function orderDues(orders) {
  const due = new Map();
  const unclear = new Set();
  for (const order of orders) {
    const id = String(order.customerId || "");
    if (!id || order.isDeleted === true) continue;
    if (!OPEN_ORDER_STATUSES.includes(Number(order.status ?? 0))) continue;
    const amount = Number(order.remainingAmount) || 0;
    if (id.startsWith("local_") || /^\d+$/.test(id)) {
      const phone = normalizePhone(order.customerContact);
      if (phone && amount > 0.009) unclear.add(phone);
      continue;
    }
    due.set(id, (due.get(id) || 0) + amount);
  }
  return { due, unclear };
}

/** Decides for one customer: { phone, amount } or { skip: reason }. */
function planReminder({
  customer,
  orderDue = 0,
  unclear = new Set(),
  agreedPhone,
  expected,
  minAmount = 0,
}) {
  if (!customer || customer.isDeleted === true) return { skip: "not_synced" };
  const phone = normalizePhone(customer.contact || customer.mobile);
  if (!phone) return { skip: "no_phone" };
  // The agreement belongs to the number that was agreed for.
  if (agreedPhone !== phone) return { skip: "no_agreement" };
  if (unclear.has(phone)) return { skip: "not_synced" };
  const amount = roundMoney(
    (Number(customer.currentPendingAmount) || 0) + orderDue
  );
  if (
    expected !== undefined &&
    Math.abs(amount - roundMoney(expected)) > 0.009
  ) {
    return { skip: "not_synced" };
  }
  if (amount <= 0.009) return { skip: "nothing_due" };
  if (amount < minAmount) return { skip: "below_minimum" };
  return { phone, amount };
}

function templateMessage({ to, language, name, shop, amount, date, shopPhone, ref }) {
  return {
    messaging_product: "whatsapp",
    recipient_type: "individual",
    to,
    type: "template",
    template: {
      name: TEMPLATE_NAME,
      language: { code: LANGUAGES.includes(language) ? language : "en" },
      components: [
        {
          type: "body",
          parameters: [name, shop, formatAmount(amount), date, shopPhone].map(
            (text) => ({ type: "text", text: cleanText(text) })
          ),
        },
      ],
    },
    // Comes back with every delivery status.
    biz_opaque_callback_data: ref,
  };
}

/** Meta signs each call with the app secret. */
function validSignature(rawBody, header, appSecret) {
  if (!rawBody || !appSecret || typeof header !== "string") return false;
  const expected = Buffer.from(
    `sha256=${crypto.createHmac("sha256", appSecret).update(rawBody).digest("hex")}`
  );
  const given = Buffer.from(header);
  return (
    given.length === expected.length && crypto.timingSafeEqual(given, expected)
  );
}

const STOP_WORDS = new Set([
  "stop", "unsubscribe", "cancel", "बंद", "बंद करो", "बंद करा", "रोकें", "रोको",
  "थांबवा", "थांबा", "स्टॉप",
]);

const isStop = (text) =>
  STOP_WORDS.has(
    String(text ?? "")
      .toLowerCase()
      .replace(/[.!,।"']/g, " ")
      .replace(/\s+/g, " ")
      .trim()
  );

/** Statuses can arrive in any order; a later step is never undone. */
const STATUS_RANK = { sending: 0, unknown: 0, accepted: 1, sent: 2, delivered: 3, read: 4 };
function nextStatus(current, incoming) {
  if (incoming === "failed") {
    return STATUS_RANK[current] >= 3 || current === "failed" ? null : "failed";
  }
  if (!(incoming in STATUS_RANK) || current === "failed") return null;
  return STATUS_RANK[incoming] > (STATUS_RANK[current] ?? 0) ? incoming : null;
}

/** Reads what matters from a webhook call. */
function parseWebhook(body) {
  const statuses = [];
  const stops = [];
  let marketing = false;
  for (const entry of body?.entry || []) {
    for (const { field, value } of entry.changes || []) {
      if (field === "template_category_update") {
        if (
          value?.message_template_name === TEMPLATE_NAME &&
          [value.new_category, value.correct_category].some(
            (c) => String(c).toUpperCase() === "MARKETING"
          )
        ) {
          marketing = true;
        }
        continue;
      }
      if (field !== "messages") continue;
      for (const s of value?.statuses || []) {
        const [owner, id] = String(s.biz_opaque_callback_data || "").split("|");
        if (!owner || !id) continue; // Not one of our reminders.
        if (String(s.pricing?.category || "").startsWith("marketing")) {
          marketing = true;
        }
        const code = s.errors?.[0]?.code;
        statuses.push({ owner, id, status: s.status, code: code ?? null });
      }
      for (const m of value?.messages || []) {
        const text = m.text?.body ?? m.button?.text;
        const phone = normalizePhone(m.from);
        if (phone && isStop(text)) stops.push(phone);
      }
    }
  }
  return { statuses, stops, marketing };
}

module.exports = {
  LANGUAGES,
  MAX_PER_SEND,
  OPEN_ORDER_STATUSES,
  customerName,
  cleanText,
  dayKey,
  formatAmount,
  formatDate,
  isStop,
  monthKey,
  nextRunAt,
  nextStatus,
  normalizePhone,
  orderDues,
  parseSchedule,
  parseWebhook,
  planReminder,
  templateMessage,
  validSignature,
  withinSendingHours,
};
