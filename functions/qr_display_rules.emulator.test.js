/** QR agent channel in firestore.rules: npm run test:qr */
const test = require("node:test");
const assert = require("node:assert/strict");
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Needs the Firestore emulator: npm run test:qr");
}
const PROJECT = "demo-cbilling";
const DOCS = `projects/${PROJECT}/databases/(default)/documents`;
const API = `http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/`;
const ID = "2f0d6c1e-6b5f-4a53-9b38-0c9a7f1f6a11";

const part = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
const headers = (uid) => ({
  "Content-Type": "application/json",
  ...(uid && {
    Authorization: `Bearer ${part({ alg: "none", typ: "JWT" })}.${part({
      sub: uid, user_id: uid, iat: 1, exp: 9999999999,
      iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT,
    })}.`,
  }),
});
const http = async (path, options) => (await fetch(API + path, options)).status;
const get = (uid, path = `qr_displays/${ID}`) =>
  http(`${DOCS}/${path}`, { headers: headers(uid) });
const remove = (uid) =>
  http(`${DOCS}/qr_displays/${ID}`, { method: "DELETE", headers: headers(uid) });
/** Like set() in the app, with the server time. */
const write = (uid, { id = ID, owner = uid, payload = "{}", extra = {}, time = true } = {}) =>
  http(`${DOCS}:commit`, {
    method: "POST",
    headers: headers(uid),
    body: JSON.stringify({
      writes: [{
        update: {
          name: `${DOCS}/qr_displays/${id}`,
          fields: {
            owner: { stringValue: owner || "" },
            payload: { stringValue: payload },
            ...extra,
          },
        },
        updateTransforms: time
          ? [{ fieldPath: "at", setToServerValue: "REQUEST_TIME" }] : [],
      }],
    }),
  });

test("the cashier writes, an agent without account reads by id", async () => {
  assert.equal(await write("shop"), 200);
  assert.equal(await write("shop", { payload: "{\"type\":\"clear\"}" }), 200);
  assert.equal(await get(null), 200);
});

test("nobody can list channels", async () => {
  assert.equal(await get(null, "qr_displays"), 403);
  assert.equal(await get("shop", "qr_displays"), 403);
});

test("nobody else can change or remove the QR", async () => {
  assert.equal(await write(null, { owner: "shop" }), 403);
  assert.equal(await write("other"), 403);
  assert.equal(await write("other", { owner: "shop" }), 403);
  assert.equal(await remove("other"), 403);
  assert.equal(await remove(null), 403);
});

test("only a small message of the expected form", async () => {
  assert.equal(await write("shop", { payload: "x".repeat(5000) }), 403);
  assert.equal(await write("shop", { extra: { more: { stringValue: "x" } } }), 403);
  assert.equal(await write("shop", { time: false }), 403);
  assert.equal(await write("shop", { id: "short" }), 403);
});

test("the cashier can remove its channel", async () => {
  assert.equal(await remove("shop"), 200);
  assert.equal(await get(null), 404);
  assert.equal(await remove("shop"), 200);
});
