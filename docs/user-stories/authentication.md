# Authentication (AUTH)

Coverage: partial. Only email and password sign-in is described here. Google sign-in, sign-up, password change, email verification, entering the login code, "Remember me", automatic sign-in, biometric unlock and logout are not written yet.

### US-AUTH-001: Sign in with email and password
Status: Implemented

As a shop owner or employee, I want to sign in with my email and password, so that I can open my shop's data.

Acceptance criteria:
- Success: Given a verified account without two-step verification, a free device slot and paid access, when I tap Sign In, then the message "Login successful" with "Welcome Back, <name>" appears and the app shell opens in place of the login page.
- Success (progress): Given sign-in is running, when I look at the Sign In button, then it is disabled and shows a spinner until the next screen opens. It stops only for an error, or while the device limit sheet is shown.
- Validation: Given the email or the password is empty, when I tap Sign In, then the warning "Enter email/phone and password" appears and no request is sent.
- Validation: Given my email is not verified, when I sign in, then "Please verify your email before continuing." appears and the email verification page opens.
- Errors: Given the email or password is wrong, or the network fails during the password check, when I sign in, then the message from Firebase is shown and I stay on the login page.
- Errors: Given my account or the clean-up of the previous account's data cannot be completed, when I sign in, then an error is shown and the app does not open.
- Empty states: None in code.
- Permissions: Given I am an employee whose account is deactivated, when I sign in, then "Account access denied. Contact your shop admin." appears and I am logged out.

Business rules:
- Spaces around the email are removed. The password is used exactly as typed.
- The profile is read again from the server only when the email is still marked as unverified.
- Steps before the app opens, in this order: refresh the login token, check the device limit, load the account (owner or employee), remove another account's offline data, then confirm paid access and load shop settings, then start sync.
- The name in the welcome message is the display name; if it is empty, the email; then the phone number; then "user".
- Error messages show the first line only, up to 160 characters.
- A 2-hour session timer starts after the account is loaded (see Q-001).

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`, `_refreshIdToken`, `_enterApp`), `lib/core/access/access_control_service.dart` (`AccessControlService.loadForCurrentUser`), `lib/core/services/local_user_data_guard.dart` (`LocalUserDataGuard.ensureBoundToCurrentUser`), `lib/core/services/session_manager.dart` (`SessionManager`), `lib/core/ui/glassy_toast_style.dart` (`GlassyToastStyle.userFacingMessage`)

Inventory IDs: INV-AUTH-001, INV-AUTH-002, INV-AUTH-003, INV-AUTH-004, INV-AUTH-005, INV-AUTH-006, INV-AUTH-007, INV-AUTH-008, INV-AUTH-009

### US-AUTH-002: Limit an account to two devices at sign-in
Status: Implemented

As a shop owner or employee, I want my account to be active on at most two devices, so that I stay in control of where it is used.

Acceptance criteria:
- Success: Given fewer than two other devices are signed in, or this device already has a slot, when I sign in, then this device takes or refreshes its slot and sign-in continues.
- Validation: Given two other devices are signed in, when I sign in, then a sheet titled "You're signed in on two devices" lists both, and I can continue only after choosing the one to sign out.
- Success (replace): Given that sheet is open, when I choose a device and confirm, then this device takes its place and sign-in continues.
- Errors: Given that sheet is open, when I cancel, then I am signed out and stay on the login page.
- Errors: Given the device list cannot be read from the server, when I sign in, then sign-in continues only if this device had a slot for this account before; otherwise "Unable to verify device session. Check your internet connection and try again." appears and I am signed out.
- Errors: Given this device had a slot and it was given to another device, when I sign in, then "This device was signed out because the account is already active on two other devices." appears and I am signed out.
- Empty states: Given no device is registered yet, when I sign in, then this device takes the first slot.
- Permissions: Given I am signed in, then I can read and change only my own account's device list.

Business rules:
- The limit is 2 devices per login account; owners and employees each have their own list.
- With two-step verification on, a slot is taken only after a login code was accepted within the last 15 minutes.
- The device list and the two-step check are read at the same time. No slot is taken until both have answered.
- The device list must come from the server and has 10 seconds to answer.
- A slot is taken in one database transaction, so two devices cannot both take the last slot.

Source: `lib/core/services/active_session_service.dart` (`ActiveSessionService.gateLogin`, `claimReplacingOtherDevice`), `lib/core/services/active_session_policy.dart` (`ActiveSessionPolicy`), `lib/core/services/login_verified_policy.dart` (`LoginVerifiedPolicy`), `lib/core/ui/active_session_prompts.dart` (`ActiveSessionPrompts.handleGateFailure`), `firestore.rules` (`/users/{userId}/session`)

Inventory IDs: INV-AUTH-010, INV-AUTH-011, INV-AUTH-012, INV-AUTH-013, INV-AUTH-014

### US-AUTH-003: Ask for a login code when two-step verification is on
Status: Implemented

As a shop owner or employee with two-step verification, I want a login code to be required after my password, so that a stolen password is not enough to get in.

Acceptance criteria:
- Success: Given two-step verification is on and the device limit check passes, when my password is accepted, then a code is sent to my email and the login code page opens.
- Validation: None in code (the code itself is checked on the login code page, which is not described yet).
- Errors: Given the code cannot be sent, when I sign in, then the server's message is shown and I stay on the login page.
- Empty states: None in code.
- Permissions: Given two-step verification is on, when only my password was accepted, then no device slot is taken, paid access is not requested, and no shop data is loaded.

Business rules:
- Sending the code has 15 seconds to succeed.
- Reading the two-step setting has 3 seconds. If it fails, sign-in treats two-step verification as off (see Q-002).

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`), `lib/core/services/two_step_verification_service.dart` (`TwoStepVerificationService.isEnabledForUid`, `sendLoginOtp`), `functions/index.js` (`sendLoginOtp`)

Inventory IDs: INV-AUTH-015, INV-AUTH-016

### US-AUTH-004: Load shop settings during sign-in
Status: Implemented

As a shop owner or employee, I want my shop's settings to be ready when the app opens, so that my first bill or purchase uses the right units and tax defaults.

Acceptance criteria:
- Success: Given sign-in was accepted, when the app opens, then product columns, units and GST defaults have been loaded from the server.
- Success (reports): Given sign-in was accepted, when the app opens, then purchase, bill and stock report column settings may still be loading, and finish in the background.
- Validation: None in code.
- Errors: Given these settings are not loaded within 6 seconds, or loading fails, when sign-in continues, then the app opens anyway and unfinished loading continues in the background.
- Empty states: Given the shop has no saved GST settings on the server, then the settings saved on this device are used; if there are none, the built-in defaults are used.
- Permissions: Given I am an employee, then the shop owner's settings are loaded.

Business rules:
- Settings load at the same time as the paid access check, so they do not add their own waiting time.
- Report columns load after product columns, because reports include the shop's custom product columns.
- Data sync starts after these settings and does not delay opening the app.

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._hydrateOwnerSettings`, `_enterApp`), `lib/core/services/product_settings_service.dart`, `lib/core/services/unit_catalog_service.dart`, `lib/core/services/gst_settings_service.dart` (`reload` in each), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.startAfterLogin`)

Inventory IDs: INV-AUTH-017, INV-AUTH-018, INV-AUTH-019, INV-AUTH-020
