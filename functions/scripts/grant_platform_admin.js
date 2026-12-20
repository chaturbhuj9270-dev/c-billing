/**
 * One-time: grant or revoke the C-Billing admin panel custom claim.
 *
 *   cd functions
 *   node scripts/grant_platform_admin.js admin@example.com
 *   node scripts/grant_platform_admin.js admin@example.com --revoke
 *
 * Uses Application Default Credentials, or GOOGLE_APPLICATION_CREDENTIALS.
 * The admin must sign out and back in (or refresh the ID token) after this.
 */

const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");

const email = process.argv[2];
const revoke = process.argv.includes("--revoke");

if (!email || !email.includes("@")) {
  console.error("Usage: node scripts/grant_platform_admin.js <email> [--revoke]");
  process.exit(1);
}

initializeApp({
  credential: applicationDefault(),
  projectId: "c-billing-4744a",
});

async function main() {
  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  const claims = { ...(user.customClaims || {}) };
  if (revoke) {
    delete claims.platformAdmin;
  } else {
    claims.platformAdmin = true;
  }
  await auth.setCustomUserClaims(user.uid, claims);
  console.log(
    `${revoke ? "Revoked" : "Granted"} platformAdmin for ${email} (${user.uid}).`
  );
  console.log("Ask that user to sign out and sign in again.");
}

main().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
