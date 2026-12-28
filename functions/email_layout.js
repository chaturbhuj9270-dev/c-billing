/**
 * The look of C-Billing emails. Only tables and inline styles, because Gmail
 * and Outlook drop most other CSS.
 *
 * firebaseResetTemplate() is the text for Firebase Console > Authentication >
 * Templates > Password reset. After a change here run `node email_layout.js`,
 * then paste email_templates/firebase_password_reset.html there again.
 */
const fs = require("fs");
const path = require("path");

const TEMPLATE_FILE = path.join(
  __dirname,
  "email_templates",
  "firebase_password_reset.html"
);
const LOGO_FILE = path.join(__dirname, "email_templates", "logo.png");
/** Firebase cannot attach files, so its email loads the logo from hosting. */
const LOGO_URL = "https://cbilling.web.app/images/email-logo.png";
const LOGO_CID = "c-billing-logo";

const FONT = "font-family:Helvetica,Arial,sans-serif;";
const DARK = "#22302c";
const BODY = "#4a5f58";

function layout({
  lang = "en",
  logo,
  preview,
  title,
  intro,
  card,
  note,
  helpTitle,
  help,
  extra = "",
  footer,
}) {
  return `<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<title>${title}</title>
</head>
<body style="margin:0;padding:0;background-color:#e7efec;">
<div style="display:none;max-height:0;overflow:hidden;">${preview}</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#e7efec">
<tr><td align="center" style="padding:28px 12px;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="max-width:520px;">
<tr><td bgcolor="#ffffff" style="background-color:#ffffff;border-radius:24px;padding:28px 16px 30px;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
<tr><td style="padding:0 8px 28px;">
<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr>
<td width="52"><img src="${logo}" width="52" height="52" alt="" style="display:block;border:0;border-radius:12px;"></td>
<td style="${FONT}padding-left:14px;font-size:20px;font-weight:700;color:${DARK};">C-Billing</td>
</tr></table>
</td></tr>
<tr><td style="${FONT}padding:0 8px 10px;font-size:28px;line-height:36px;font-weight:700;color:${DARK};">${title}</td></tr>
<tr><td style="${FONT}padding:0 8px 24px;font-size:16px;line-height:25px;color:${BODY};">${intro}</td></tr>
<tr><td align="center" bgcolor="#4d6860" style="background-color:#4d6860;background-image:linear-gradient(135deg,#577a70,#435a53);border-radius:20px;padding:28px 20px 20px;">
${card}
</td></tr>
<tr><td align="center" style="${FONT}padding:14px 8px 26px;font-size:14px;line-height:20px;color:${BODY};">${note}</td></tr>
<tr><td style="padding:0 8px;"><div style="border-top:1px solid #d5e2dd;font-size:0;line-height:0;">&nbsp;</div></td></tr>
<tr><td style="${FONT}padding:24px 8px 4px;font-size:15px;line-height:22px;font-weight:700;color:${DARK};">${helpTitle}</td></tr>
<tr><td style="${FONT}padding:0 8px;font-size:15px;line-height:23px;color:${BODY};">${help}</td></tr>${extra}
</table>
</td></tr>
<tr><td align="center" style="${FONT}padding:18px 16px 4px;font-size:13px;line-height:20px;color:${BODY};">${footer}</td></tr>
</table>
</td></tr>
</table>
</body>
</html>
`;
}

/** [inner] is a white, full-width box below the small [label]. */
const card = (label, inner) =>
  `<div style="${FONT}font-size:14px;line-height:20px;color:#ffffff;">${label}</div>
${inner}`;

const LINK_TEXTS = {
  lang: "en",
  linkPreview: "Choose a new password for your C-Billing account.",
  title: "Reset your password",
  linkLead:
    "We got a request to reset the password for your C-Billing account. " +
    "Choose a new one to get back to your bills.",
  accountLabel: "Account",
  linkButton: "Choose a new password",
  linkNote: "This link works once and expires soon.",
  ignoreTitle: "Didn’t ask for this?",
  linkIgnore:
    "You can ignore this email. Your password stays the same. " +
    "Don’t share or forward the link to anyone.",
  linkCopy: "Button not working? Copy this link into your browser:",
  footer: "Automated message from C-Billing. Please don’t reply.",
};

function linkLayout({ logo, email, link, t }) {
  return layout({
    lang: t.lang,
    logo,
    preview: t.linkPreview,
    title: t.title,
    intro: t.linkLead,
    card: card(
      t.accountLabel,
      `<div style="${FONT}padding:4px 0 24px;font-size:18px;line-height:26px;font-weight:700;color:#ffffff;word-break:break-word;"><span style="color:#ffffff;text-decoration:none;">${email}</span></div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"><tr><td align="center" bgcolor="#ffffff" style="background-color:#ffffff;border-radius:14px;"><a href="${link}" style="${FONT}display:block;padding:16px 12px;font-size:17px;line-height:22px;font-weight:700;color:#26423a;text-decoration:none;">${t.linkButton}</a></td></tr></table>`
    ),
    note: t.linkNote,
    helpTitle: t.ignoreTitle,
    help: t.linkIgnore,
    extra: `
<tr><td style="${FONT}padding:24px 8px 0;font-size:13px;line-height:22px;color:${BODY};">${t.linkCopy}<br><a href="${link}" style="color:#2f6b57;text-decoration:underline;word-break:break-all;">${link}</a></td></tr>`,
    footer: t.footer,
  });
}

const firebaseResetTemplate = () =>
  linkLayout({ logo: LOGO_URL, email: "%EMAIL%", link: "%LINK%", t: LINK_TEXTS });

const escapeHtml = (text) =>
  text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

/** Inside the email, so it shows without loading pictures from the internet. */
const logoAttachments = () => [
  {
    filename: "logo.png",
    path: LOGO_FILE,
    cid: LOGO_CID,
    contentDisposition: "inline",
  },
];

/** The email with a reset [link], same look as the Firebase template. */
function linkEmail(email, link, t) {
  return {
    html: linkLayout({
      logo: `cid:${LOGO_CID}`,
      email: escapeHtml(email),
      link: escapeHtml(link),
      t,
    }),
    attachments: logoAttachments(),
  };
}

/** The email with a 6-digit [code]. [t] holds the texts in one language. */
function codeEmail(code, t) {
  return {
    html: layout({
      lang: t.lang,
      logo: `cid:${LOGO_CID}`,
      preview: t.note,
      title: t.title,
      intro: t.lead,
      card: card(
        t.codeLabel,
        `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="margin-top:14px;"><tr><td align="center" bgcolor="#ffffff" style="${FONT}background-color:#ffffff;border-radius:14px;padding:16px 8px 16px 16px;font-size:34px;line-height:40px;font-weight:700;letter-spacing:8px;color:#26423a;">${code}</td></tr></table>`
      ),
      note: t.note,
      helpTitle: t.ignoreTitle,
      help: t.ignore,
      footer: t.footer,
    }),
    attachments: logoAttachments(),
  };
}

if (require.main === module) {
  fs.writeFileSync(TEMPLATE_FILE, firebaseResetTemplate());
}

module.exports = {
  codeEmail,
  firebaseResetTemplate,
  LINK_TEXTS,
  linkEmail,
  LOGO_CID,
  LOGO_FILE,
  LOGO_URL,
  TEMPLATE_FILE,
};
