# C-Billing security hardening

Defense-in-depth for a hostile client. Reading the APK must not grant shop data,
payment secrets, or MFA bypass. Full “unreadable app” is impossible; server
rules and secrets are the trust boundary.

## Deploy checklist (ops)

1. **Firestore rules** — `firebase deploy --only firestore:rules`  
   - `users/{uid}/security/loginOtp` is **not** client-readable.  
   - Employee `expenses` / `eventOrders` require `modules` custom claim (when present).

2. **OTP HMAC secret**  
   ```bash
   openssl rand -hex 32 | firebase functions:secrets:set OTP_HMAC_SECRET
   firebase deploy --only functions
   ```

3. **Firebase App Check** (Console)  
   - Register Android → Play Integrity; iOS → App Attest / DeviceCheck.  
   - Add debug tokens for local builds (logcat prints the token).  
   - Turn on enforcement for Cloud Functions / Firestore / Auth when metrics look healthy.  
   - Client activates via [`AppCheckService`](../lib/core/services/app_check_service.dart).

4. **API key restrictions** (Google Cloud Console → APIs & Services → Credentials)  
   - Android key: package `com.cbilling.app` + release SHA-1.  
   - iOS key: bundle id.  
   - Do **not** leave the browser key unrestricted if unused.

5. **Release AAB** — always obfuscate (see [`PLAY_STORE_RELEASE.md`](../PLAY_STORE_RELEASE.md) / `scripts/build_release_aab.sh`). Keep `build/symbols/` private.

## Auth / credentials

- Remember-me stores **email + uid only** ([`CredentialsManager`](../lib/core/services/credentials_manager.dart)).  
- Session restore = Firebase Auth persistence + optional biometric lock.  
- Passwords are never written to secure storage (legacy password keys purged on init).

## Employee ACL (server)

- UI gates via `AccessControlService`.  
- Custom claims `modules` (from `createEmployee` / `updateEmployee`) are enforced in rules for `expenses` and `eventOrders`.  
- Owner-only paths remain owner-only: `salary_slips`, shop/settings/profile writes, employee roster admin.  
- Missing `modules` claim = legacy token → allow (backward compatible); refresh token after employee update.

## Encrypted local database migration plan

**Status:** planned (not shipped). Current DB: plain SQLite  
[`c_billing_db.sqlite`](../lib/core/database/database_executor_native.dart) with `chmod 600` on POSIX.

### Goal

At-rest encryption of the offline shop DB so a copied app-data folder is not
readable without the device keystore / passphrase.

### Recommended approach

1. **Engine:** SQLCipher via `sqflite_sqlcipher` **or** Drift + `sqlcipher_flutter_libs` once the team validates Drift 2.x + SQLCipher on Android/iOS/desktop.  
2. **Key storage:** 256-bit key in `FlutterSecureStorage` (Android Keystore / iOS Keychain); never in SharedPreferences.  
3. **Migration steps (one release):**  
   a. On first launch after upgrade, open legacy plaintext DB read-only.  
   b. Create `c_billing_db.encrypted.sqlite` with SQLCipher key.  
   c. Copy all tables in a single transaction (or export/import via Drift companions).  
   d. Verify row counts; only then rename/delete plaintext file.  
   e. Fail closed: if migration aborts, keep plaintext path and retry next launch (log to Crashlytics).  
4. **Desktop:** Windows/macOS need a keystore story (same secure storage); document that file ACLs alone are not enough.  
5. **Tests:** pure-Dart migration dry-run with fixture DB; no Firebase.  
6. **Registry:** add `encrypted-local-db` feature with anchors once implementation lands.

### Non-goals for the first encrypted release

- Changing ledger math or sync cursors.  
- Requiring users to set a separate DB passphrase (device unlock / biometric is enough).  
- Encrypting PDF exports on disk (separate concern).

### Interim mitigations (already / easy)

- `android:allowBackup="false"`.  
- Biometric app lock on resume.  
- LocalUserDataGuard wipe on logout / account switch.
