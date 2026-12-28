const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("fs");
const nodemailer = require("nodemailer");
const {
  firebaseResetTemplate,
  LOGO_CID,
  LOGO_FILE,
  LOGO_URL,
  TEMPLATE_FILE,
} = require("./email_layout");
const { buildEmail, buildLinkEmail } = require("./password_reset");

test("the file to paste into Firebase is up to date", () => {
  const html = fs.readFileSync(TEMPLATE_FILE, "utf8");
  assert.equal(html, firebaseResetTemplate());
  assert.ok(html.includes('href="%LINK%"'));
  assert.ok(html.includes("%EMAIL%"));
  assert.ok(html.includes(LOGO_URL));
});

test("the logo for Firebase is in the hosting folder", () => {
  const hosted = `${__dirname}/../hosting/public${new URL(LOGO_URL).pathname}`;
  assert.deepEqual(fs.readFileSync(hosted), fs.readFileSync(LOGO_FILE));
});

for (const language of ["English", "Hindi", "Marathi", "Other"]) {
  test(`the code email in ${language} is complete and carries the logo`, async () => {
    const mail = buildEmail("482913", language);
    assert.ok(mail.html.includes(">482913<"));
    assert.ok(!mail.html.includes("undefined"));
    assert.equal(mail.text.match(/\d{6}/)[0], "482913");
    const sent = await nodemailer
      .createTransport({ streamTransport: true, buffer: true })
      .sendMail({ from: "a@example.com", to: "b@example.com", ...mail });
    const raw = sent.message.toString();
    assert.ok(raw.includes(`Content-Id: <${LOGO_CID}>`) || raw.includes(`Content-ID: <${LOGO_CID}>`));
    // Gmail cuts emails above 102 KB.
    assert.ok(Buffer.byteLength(mail.html) < 20000);
  });

  test(`the link email in ${language} has the Firebase look and a safe link`, () => {
    const link = "https://example.com/reset?mode=a&oobCode=b";
    const mail = buildLinkEmail("o'neil@example.com", link, language);
    assert.ok(!mail.html.includes("undefined"));
    assert.equal(mail.html.split('href="https://example.com/reset?mode=a&#38;oobCode=b"').length, 3);
    assert.ok(mail.html.includes("o&#39;neil@example.com"));
    assert.ok(mail.html.includes(`cid:${LOGO_CID}`));
    assert.ok(mail.text.includes(link));
    if (language === "English") {
      assert.equal(
        mail.html,
        firebaseResetTemplate()
          .replace(LOGO_URL, `cid:${LOGO_CID}`)
          .replaceAll("%LINK%", link.replace("&", "&#38;"))
          .replace("%EMAIL%", "o&#39;neil@example.com")
      );
    }
  });
}
