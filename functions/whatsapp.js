/**
 * WhatsApp reminders for pending amounts, sent from the C-Billing number
 * through Meta's Cloud API.
 *
 * Off until `app_config/whatsapp` has { enabled: true, phoneNumberId }.
 * Optional there: monthlyLimit (per shop), dailyLimit (all shops),
 * apiVersion, allowMarketing.
 *
 * Secrets:
 *   firebase functions:secrets:set WHATSAPP_ACCESS_TOKEN
 *   firebase functions:secrets:set WHATSAPP_APP_SECRET
 *   firebase functions:secrets:set WHATSAPP_VERIFY_TOKEN
 *
 * Only reads customers and orders. It never writes a bill, payment or balance.
 *
 * Data (server only, clients are denied by firestore.rules):
 *   users/{owner}/whatsapp/main       schedule, month counter, last run
 *   users/{owner}/whatsapp/agreed     { phones: { customerId: phone } }
 *   users/{owner}/whatsapp_messages   one document per customer and day
 *   whatsapp_due/{owner}              next scheduled run
 *   whatsapp_usage/{day}              reminders of all shops on one day
 *   whatsapp_blocked/{phone}          people who answered STOP
 */
const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const rules = require("./whatsapp_rules");

const ACCESS_TOKEN = "WHATSAPP_ACCESS_TOKEN";
const APP_SECRET = "WHATSAPP_APP_SECRET";
const VERIFY_TOKEN = "WHATSAPP_VERIFY_TOKEN";
const REGION = "asia-south1";
const DEFAULT_MONTHLY_LIMIT = 500;
const DEFAULT_DAILY_LIMIT = 250; // Meta's limit for a new account.
const DAY_MS = 24 * 60 * 60 * 1000;
const PARALLEL = 5;
const SCHEDULE_BUDGET_MS = 7 * 60 * 1000;

/** Errors that hit every message: token, payment or message text. */
const STOP_RUN_CODES = new Set([
  10, 190, 131031, 131042, 132000, 132001, 132007, 132012, 132015, 132016,
]);

/** Sends one message. Throws an error without `rejected` when unsure. */
async function sendToMeta(config, message) {
  const response = await fetch(
    `https://graph.facebook.com/${config.apiVersion}/${config.phoneNumberId}/messages`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${process.env[ACCESS_TOKEN]}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(message),
      signal: AbortSignal.timeout(20000),
    }
  );
  const body = await response.json().catch(() => ({}));
  if (response.ok) return body.messages?.[0]?.id || null;
  const error = new Error(body.error?.message || `HTTP ${response.status}`);
  error.code = body.error?.code ?? response.status;
  // Meta answered "no", so nothing was sent. A server error proves nothing.
  error.rejected = response.status < 500;
  throw error;
}

function createService({ db, resolveSubscriptionAccess, send = sendToMeta }) {
  const configRef = db.doc("app_config/whatsapp");
  const userRef = (owner) => db.collection("users").doc(owner);
  const mainRef = (owner) => userRef(owner).collection("whatsapp").doc("main");
  const agreedRef = (owner) =>
    userRef(owner).collection("whatsapp").doc("agreed");
  const messageRef = (owner, id) =>
    userRef(owner).collection("whatsapp_messages").doc(id);
  const dueRef = (owner) => db.collection("whatsapp_due").doc(owner);

  async function loadConfig() {
    const data = (await configRef.get()).data() || {};
    const limit = (value, fallback) =>
      Number.isInteger(value) && value >= 0 ? value : fallback;
    return {
      ready: data.enabled === true && Boolean(data.phoneNumberId),
      paused: Boolean(data.pausedReason),
      phoneNumberId: String(data.phoneNumberId || ""),
      apiVersion: String(data.apiVersion || "v24.0"),
      allowMarketing: data.allowMarketing === true,
      monthlyLimit: limit(data.monthlyLimit, DEFAULT_MONTHLY_LIMIT),
      dailyLimit: limit(data.dailyLimit, DEFAULT_DAILY_LIMIT),
    };
  }

  /** Shop and rights of the caller, read fresh from the user document. */
  async function authorize(auth) {
    if (!auth?.uid) throw new HttpsError("unauthenticated", "Sign in required");
    const profile = (await userRef(auth.uid).get()).data() || {};
    const isOwner = profile.role !== "employee";
    if (!isOwner) {
      const allowed =
        profile.active !== false &&
        profile.tenantOwnerId &&
        Array.isArray(profile.allowedModules) &&
        profile.allowedModules.includes("customers");
      if (!allowed) throw new HttpsError("permission-denied", "No access");
    }
    const owner = isOwner ? auth.uid : profile.tenantOwnerId;
    if (!(await hasAccess(owner))) {
      throw new HttpsError("permission-denied", "Subscription required");
    }
    return { owner, isOwner, uid: auth.uid };
  }

  async function hasAccess(owner) {
    const snap = await userRef(owner).get();
    if (!snap.exists) return false;
    const access = await resolveSubscriptionAccess(owner, snap.ref, snap.data());
    return access.allowed === true;
  }

  /** Takes up to [wanted] messages from the shop's month and today's total. */
  async function reserve(owner, wanted, config, now) {
    const usageRef = db.collection("whatsapp_usage").doc(rules.dayKey(now));
    const month = rules.monthKey(now);
    return db.runTransaction(async (tx) => {
      const [main, usage] = await tx.getAll(mainRef(owner), usageRef);
      const used = main.data()?.month === month ? main.data().monthCount || 0 : 0;
      const today = usage.data()?.count || 0;
      const monthLeft = Math.max(0, config.monthlyLimit - used);
      const dayLeft = Math.max(0, config.dailyLimit - today);
      const granted = Math.min(wanted, monthLeft, dayLeft);
      if (granted > 0) {
        tx.set(mainRef(owner), { month, monthCount: used + granted }, { merge: true });
        tx.set(usageRef, { count: today + granted }, { merge: true });
      }
      return { granted, reason: monthLeft <= dayLeft ? "month_limit" : "day_limit" };
    });
  }

  async function giveBack(owner, count, now, { today = true } = {}) {
    if (count <= 0) return;
    const month = rules.monthKey(now);
    const usageRef = db.collection("whatsapp_usage").doc(rules.dayKey(now));
    await db.runTransaction(async (tx) => {
      const main = await tx.get(mainRef(owner));
      if (main.data()?.month === month) {
        tx.update(mainRef(owner), { monthCount: FieldValue.increment(-count) });
      }
      if (today) {
        tx.set(usageRef, { count: FieldValue.increment(-count) }, { merge: true });
      }
    });
  }

  /** False when this customer already has a reminder today. */
  function claim(owner, id, data) {
    const ref = messageRef(owner, id);
    return db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (snap.exists && snap.data().status !== "failed") return false;
      tx.set(ref, data);
      return true;
    });
  }

  /**
   * Sends reminders of one shop.
   * [items]: [{ id, amount }] chosen in the app, with the amount on its screen.
   * Without it: every customer who agreed (schedule). [since] then leaves out
   * customers who already got one in this round.
   */
  async function sendForShop({ owner, items, by, language, minAmount, since, now }) {
    const config = await loadConfig();
    if (!config.ready) {
      throw new HttpsError("failed-precondition", "not_ready");
    }
    if (!rules.withinSendingHours(now)) {
      throw new HttpsError("failed-precondition", "outside_hours");
    }
    const [shopSnap, agreedSnap] = await db.getAll(
      userRef(owner).collection("shop_details").doc("main"),
      agreedRef(owner)
    );
    const shop = shopSnap.data() || {};
    const shopName = rules.cleanText(shop.shopName);
    const shopPhone = rules.cleanText(shop.phone, 20);
    if (!shopName || !shopPhone) {
      throw new HttpsError("failed-precondition", "shop_details");
    }
    const phones = agreedSnap.data()?.phones || {};
    const expected = items && new Map(items.map((i) => [i.id, i.amount]));
    const ids = items ? [...expected.keys()] : Object.keys(phones);
    const result = { sent: 0, failed: 0, skipped: {}, details: {} };
    const skip = (id, reason) => {
      result.skipped[reason] = (result.skipped[reason] || 0) + 1;
      result.details[id] = reason;
    };
    if (ids.length === 0) return result;

    const [customers, orders] = await Promise.all([
      db.getAll(...ids.map((id) => userRef(owner).collection("customers").doc(id))),
      userRef(owner)
        .collection("eventOrders")
        .where("status", "in", rules.OPEN_ORDER_STATUSES)
        .select("customerId", "customerContact", "remainingAmount", "status", "isDeleted")
        .get(),
    ]);
    const { due, unclear } = rules.orderDues(orders.docs.map((d) => d.data()));

    let ready = [];
    for (const snap of customers) {
      const plan = rules.planReminder({
        customer: snap.data(),
        orderDue: due.get(snap.id),
        unclear,
        agreedPhone: phones[snap.id],
        expected: expected?.get(snap.id),
        minAmount,
      });
      if (plan.skip) skip(snap.id, plan.skip);
      else ready.push({ ...plan, id: snap.id, name: rules.customerName(snap.data()) });
    }

    const today = rules.dayKey(now);
    if (ready.length > 0) {
      const count = ready.length;
      const snaps = await db.getAll(
        ...ready.map((r) => db.collection("whatsapp_blocked").doc(r.phone)),
        ...ready.map((r) => messageRef(owner, `${today}_${r.id}`))
      );
      const earlier = since ? await remindedSince(owner, since) : new Set();
      ready = ready.filter((r, i) => {
        const message = snaps[count + i];
        if (snaps[i].exists) skip(r.id, "stopped");
        else if (message.exists && message.data().status !== "failed") {
          skip(r.id, "already_today");
        } else if (earlier.has(r.id)) skip(r.id, "already_today");
        else return true;
        return false;
      });
    }

    const { granted, reason } = await reserve(owner, ready.length, config, now);
    for (const r of ready.splice(granted)) skip(r.id, reason);

    let stopCode = null;
    const sendOne = async (r) => {
      if (stopCode !== null) return skip(r.id, "service");
      const id = `${today}_${r.id}`;
      const claimed = await claim(owner, id, {
        customerId: r.id,
        name: r.name,
        amount: r.amount,
        status: "sending",
        by,
        createdAt: Timestamp.fromMillis(now),
      });
      if (!claimed) return skip(r.id, "already_today");
      let waId;
      try {
        waId = await send(
          config,
          rules.templateMessage({
            to: r.phone,
            language,
            name: r.name,
            shop: shopName,
            amount: r.amount,
            date: rules.formatDate(now),
            shopPhone,
            ref: `${owner}|${id}`,
          })
        );
      } catch (error) {
        if (error.rejected) {
          if (STOP_RUN_CODES.has(error.code)) stopCode = error.code;
          result.failed += 1;
          result.details[r.id] = "failed";
          await messageRef(owner, id).update({
            status: "failed",
            code: error.code ?? null,
          });
        } else {
          // It may have been sent. Not tried again today.
          result.sent += 1;
          console.warn("WhatsApp answer unclear", id, error.message);
          await messageRef(owner, id)
            .update({ status: "unknown" })
            .catch(() => {});
        }
        return;
      }
      result.sent += 1;
      try {
        await db.runTransaction(async (tx) => {
          // A delivery status can be faster than this line.
          const snap = await tx.get(messageRef(owner, id));
          const status = rules.nextStatus(snap.data()?.status, "accepted");
          tx.update(messageRef(owner, id), { waId, ...(status && { status }) });
        });
      } catch (error) {
        console.warn("WhatsApp status not saved", id, error.message);
      }
    };
    const queue = [...ready];
    try {
      await Promise.all(
        Array.from({ length: PARALLEL }, async () => {
          while (queue.length > 0) await sendOne(queue.shift());
        })
      );
    } finally {
      await giveBack(owner, granted - result.sent, now);
    }
    if (stopCode !== null) {
      console.error("WhatsApp refused all messages, code", stopCode);
    }
    await mainRef(owner).set(
      {
        lastRun: {
          at: Timestamp.fromMillis(now),
          by,
          sent: result.sent,
          failed: result.failed,
          skipped: result.skipped,
        },
      },
      { mergeFields: ["lastRun"] }
    );
    return result;
  }

  async function remindedSince(owner, since) {
    const snap = await userRef(owner)
      .collection("whatsapp_messages")
      .where("createdAt", ">=", Timestamp.fromMillis(since))
      .select("customerId", "status")
      .get();
    return new Set(
      snap.docs
        .map((d) => d.data())
        .filter((d) => d.status !== "failed")
        .map((d) => d.customerId)
    );
  }

  async function sendNow(request, now = Date.now()) {
    const { owner, uid } = await authorize(request.auth);
    const raw = request.data?.items;
    if (!Array.isArray(raw) || raw.length < 1 || raw.length > rules.MAX_PER_SEND) {
      throw new HttpsError("invalid-argument", "items");
    }
    const items = raw.map((i) => ({ id: i?.id, amount: Number(i?.amount) }));
    if (!items.every((i) => isId(i.id) && Number.isFinite(i.amount))) {
      throw new HttpsError("invalid-argument", "items");
    }
    const schedule = (await mainRef(owner).get()).data()?.schedule;
    return sendForShop({
      owner,
      items,
      by: uid,
      language: rules.LANGUAGES.includes(request.data?.language)
        ? request.data.language
        : schedule?.language,
      minAmount: 0,
      now,
    });
  }

  async function status(request, now = Date.now()) {
    const { owner, isOwner } = await authorize(request.auth);
    const [config, [main, agreed], history] = await Promise.all([
      loadConfig(),
      db.getAll(mainRef(owner), agreedRef(owner)),
      userRef(owner)
        .collection("whatsapp_messages")
        .orderBy("createdAt", "desc")
        .limit(100)
        .get(),
    ]);
    const data = main.data() || {};
    const lastRun = data.lastRun;
    return {
      ready: config.ready,
      paused: config.paused,
      isOwner,
      monthlyLimit: config.monthlyLimit,
      monthCount: data.month === rules.monthKey(now) ? data.monthCount || 0 : 0,
      schedule: data.schedule || null,
      agreed: agreed.data()?.phones || {},
      lastRun: lastRun ? { ...lastRun, at: lastRun.at.toMillis() } : null,
      history: history.docs.map((doc) => {
        const m = doc.data();
        return {
          customerId: m.customerId,
          name: m.name,
          amount: m.amount,
          status: m.status,
          at: m.createdAt.toMillis(),
        };
      }),
    };
  }

  async function saveSettings(request, now = Date.now()) {
    const { owner, isOwner } = await authorize(request.auth);
    const { schedule, agree = [], disagree = [] } = request.data || {};
    const lists = [agree, disagree];
    if (!lists.every((l) => Array.isArray(l) && l.length <= 500 && l.every(isId))) {
      throw new HttpsError("invalid-argument", "customers");
    }

    if (schedule !== undefined) {
      if (!isOwner) throw new HttpsError("permission-denied", "Owner only");
      const parsed = rules.parseSchedule(schedule);
      if (!parsed) throw new HttpsError("invalid-argument", "schedule");
      const batch = db.batch();
      batch.set(mainRef(owner), { schedule: parsed }, { mergeFields: ["schedule"] });
      if (parsed.enabled) {
        batch.set(dueRef(owner), {
          at: Timestamp.fromMillis(rules.nextRunAt(parsed, now)),
        });
      } else {
        batch.delete(dueRef(owner));
      }
      await batch.commit();
    }

    if (agree.length + disagree.length > 0) {
      const phones = {};
      for (const id of disagree) phones[id] = FieldValue.delete();
      if (agree.length > 0) {
        const snaps = await db.getAll(
          ...agree.map((id) => userRef(owner).collection("customers").doc(id))
        );
        for (const snap of snaps) {
          const c = snap.data() || {};
          const phone = rules.normalizePhone(c.contact || c.mobile);
          if (phone) phones[snap.id] = phone;
        }
      }
      await agreedRef(owner).set({ phones }, { merge: true });
    }
    return { agreed: (await agreedRef(owner).get()).data()?.phones || {} };
  }

  /** Sends for the shops whose time has come. */
  async function runSchedules(now = Date.now(), clock = Date.now) {
    const config = await loadConfig();
    if (!config.ready) return 0;
    const started = clock();
    const dueShops = await db
      .collection("whatsapp_due")
      .where("at", "<=", Timestamp.fromMillis(now))
      .orderBy("at")
      .limit(200)
      .get();
    let done = 0;
    for (const doc of dueShops.docs) {
      // The rest stays due for the next hour.
      if (clock() - started > SCHEDULE_BUDGET_MS) break;
      const owner = doc.id;
      try {
        const schedule = (await mainRef(owner).get()).data()?.schedule;
        const user = await userRef(owner).get();
        if (!schedule?.enabled || !user.exists) {
          await doc.ref.delete();
          continue;
        }
        const at = doc.data().at.toMillis();
        const since = doc.data().since?.toMillis() ?? at;
        // Missed by more than a day, for example while sending was paused.
        const missed = now - at > DAY_MS;
        const next = rules.nextRunAt(schedule, now);
        let after = { at: Timestamp.fromMillis(next), since: FieldValue.delete() };
        if (!missed && rules.withinSendingHours(now) && (await hasAccess(owner))) {
          const result = await sendForShop({
            owner,
            by: "schedule",
            language: schedule.language,
            minAmount: schedule.minAmount,
            since,
            now,
          });
          // Today's total of all shops was used up: go on tomorrow.
          const tomorrow = now + DAY_MS - 30 * 60 * 1000;
          if (result.skipped.day_limit && tomorrow < next) {
            after = {
              at: Timestamp.fromMillis(tomorrow),
              since: Timestamp.fromMillis(since),
            };
          }
          done += 1;
        }
        // Only if the owner did not change the schedule meanwhile.
        await doc.ref
          .update(after, { lastUpdateTime: doc.updateTime })
          .catch((e) => console.warn("WhatsApp next run kept", owner, e.message));
      } catch (error) {
        if (error.message === "shop_details") {
          const schedule = (await mainRef(owner).get()).data().schedule;
          await doc.ref.set({
            at: Timestamp.fromMillis(rules.nextRunAt(schedule, now)),
          });
        }
        console.error("WhatsApp schedule failed", owner, error);
      }
    }
    return done;
  }

  async function handleWebhook(body) {
    const { statuses, stops, marketing } = rules.parseWebhook(body);
    for (const phone of stops) {
      await db
        .collection("whatsapp_blocked")
        .doc(phone)
        .set({ at: FieldValue.serverTimestamp() });
    }
    for (const s of statuses) {
      const ref = messageRef(s.owner, s.id);
      const failedAt = await db.runTransaction(async (tx) => {
        const snap = await tx.get(ref);
        if (!snap.exists) return null;
        const next = rules.nextStatus(snap.data().status, s.status);
        if (!next) return null;
        tx.update(ref, { status: next, ...(s.code && { code: s.code }) });
        return next === "failed" ? snap.data().createdAt.toMillis() : null;
      });
      // Meta does not charge it, so the shop gets it back.
      if (failedAt) await giveBack(s.owner, 1, failedAt, { today: false });
    }
    if (marketing && !(await loadConfig()).allowMarketing) {
      console.error("WhatsApp reminders paused: Meta charges them as marketing");
      await configRef.set(
        { enabled: false, pausedReason: "marketing" },
        { merge: true }
      );
    }
  }

  return { handleWebhook, runSchedules, saveSettings, sendNow, status };
}

const isId = (id) =>
  typeof id === "string" && /^[^/]{1,128}$/.test(id) && !/^\.{1,2}$/.test(id);

function createFunctions(deps) {
  const service = createService(deps);
  return {
    getReminderStatus: onCall({ region: REGION }, (r) => service.status(r)),
    saveReminderSettings: onCall({ region: REGION }, (r) => service.saveSettings(r)),
    sendPendingReminders: onCall(
      { region: REGION, secrets: [ACCESS_TOKEN], timeoutSeconds: 300 },
      (r) => service.sendNow(r)
    ),
    runReminderSchedules: onSchedule(
      {
        region: REGION,
        schedule: "5 9-19 * * *",
        timeZone: "Asia/Kolkata",
        secrets: [ACCESS_TOKEN],
        timeoutSeconds: 540,
        maxInstances: 1,
      },
      async () => {
        await service.runSchedules();
      }
    ),
    whatsappWebhook: onRequest(
      { region: REGION, secrets: [APP_SECRET, VERIFY_TOKEN] },
      async (req, res) => {
        if (req.method === "GET") {
          const token = process.env[VERIFY_TOKEN];
          const ok = token && req.query["hub.verify_token"] === token;
          res
            .status(ok ? 200 : 403)
            .type("text/plain")
            .send(ok ? String(req.query["hub.challenge"]) : "");
          return;
        }
        const signature = req.get("x-hub-signature-256");
        if (!rules.validSignature(req.rawBody, signature, process.env[APP_SECRET])) {
          res.status(401).send("");
          return;
        }
        await service.handleWebhook(req.body);
        res.status(200).send("");
      }
    ),
  };
}

module.exports = { createFunctions, createService };
