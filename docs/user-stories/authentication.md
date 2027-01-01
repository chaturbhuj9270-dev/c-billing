# Authentication (AUTH)

Coverage: partial. Only email and password sign-in, the server checks when a signed-in user starts the app, signing in with a contact number, sign-up, resetting a forgotten password, and turning two-step verification on and off are described here. Google sign-in, password change, email verification, entering the login code, "Remember me", signing in with a stored password, biometric unlock and logout are not written yet.

### US-AUTH-001: Sign in with email and password
Status: Implemented

As a shop owner or employee, I want to sign in with my email and password, so that I can open my shop's data.

Acceptance criteria:
- Success: Given a verified account without two-step verification, a free device slot and paid access, when I tap Sign In, then the message "Login successful" with "Welcome Back, <name>" appears and the app shell opens in place of the login page.
- Success (progress): Given I tapped Sign In and both fields are filled in correctly, then the shape of the first screen with "Opening your shop…" covers the login page at once, until the next screen opens. It shows no shop data, and nothing on it can be tapped.
- Success (progress ends): Given an error, or the device limit sheet, then the login page is shown again with everything I typed.
- Validation: Given the email or the password is empty, when I tap Sign In, then the warning "Enter email/phone and password" appears and no request is sent.
- Validation: Given a text without "@" that is not a contact number either, when I tap Sign In, then the warning "Enter a valid email address or 10-digit contact number" appears and no request is sent.
- Validation: Given my email is not verified, when I sign in, then "Please verify your email before continuing." appears and the email verification page opens.
- Errors: Given the email or password is wrong, or the network fails during the password check, when I sign in, then the message from Firebase is shown and I stay on the login page.
- Errors: Given my account or the clean-up of the previous account's data cannot be completed, when I sign in, then an error is shown and the app does not open.
- Empty states: None in code.
- Permissions: Given I am an employee whose account is deactivated, when I sign in, then "Account access denied. Contact your shop admin." appears and I am logged out.

Business rules:
- The field is called "Email or contact number". Signing in with a number is described in US-AUTH-010.
- Spaces around the email are removed. The password is used exactly as typed.
- The profile is read again from the server only when the email is still marked as unverified.
- After the password is accepted, the app asks the server for the two-step setting, the device list, the account (owner or employee), the paid access and the user's account record at the same time.
- The answers are used in this order before the app opens: two-step setting, device limit, account, removing another account's offline data, paid access. If the device limit refuses or a login code is needed, the loaded account is cleared again.
- The login page opens the connections to the server while the user is still typing. No answer of this step is used.
- "Remember me" is saved in the background.
- The app opens without waiting for the shop settings (US-AUTH-004), for the sync, or for taking a free device slot (US-AUTH-002).
- The login token is refreshed only when the email was marked as unverified at first.
- Signing in through the login code page or the email verification page does not use these faster steps.
- The name in the welcome message is chosen as in the side menu (US-DASH-006); if there is none, the email; then the phone number; then "user".
- Error messages show the first line only, up to 160 characters.
- A 2-hour session timer starts after the account is loaded (see Q-001).

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`, `_refreshIdToken`, `_enterApp`), `lib/core/access/access_control_service.dart` (`AccessControlService.loadForCurrentUser`, `accountName`), `lib/core/services/local_user_data_guard.dart` (`LocalUserDataGuard.ensureBoundToCurrentUser`), `lib/core/services/session_manager.dart` (`SessionManager`), `lib/core/ui/glassy_toast_style.dart` (`GlassyToastStyle.userFacingMessage`), `lib/features/authentication/presentation/widgets/landing_preview.dart` (`LandingPreview`)

Inventory IDs: INV-AUTH-001, INV-AUTH-002, INV-AUTH-003, INV-AUTH-004, INV-AUTH-005, INV-AUTH-006, INV-AUTH-007, INV-AUTH-008, INV-AUTH-009, INV-AUTH-053, INV-AUTH-054

### US-AUTH-002: Limit an account to two devices at sign-in
Status: Implemented

As a shop owner or employee, I want my account to be active on at most two devices, so that I stay in control of where it is used.

Acceptance criteria:
- Success: Given fewer than two other devices are signed in, or this device already has a slot, when I sign in, then sign-in continues at once. The slot is taken or refreshed in the background.
- Errors (late): Given another device took the last free slot in that moment, when the background step finds out, then this device is logged out, also when the app is already open. No reason is shown.
- Errors (no connection, late): Given the free slot cannot be taken after 3 tries, for example without internet, then the app stays open. The next start or sign-in checks the limit again.
- Validation: Given two other devices are signed in, when I sign in, then a sheet titled "You're signed in on two devices" lists both, and I can continue only after choosing the one to sign out.
- Success (replace): Given that sheet is open, when I choose a device and confirm, then this device takes its place and sign-in continues.
- Errors: Given that sheet is open, when I cancel, then I am signed out and stay on the login page.
- Errors: Given the device list cannot be read from the server, when I sign in, then sign-in continues only if this device had a slot for this account before; otherwise "Unable to verify device session. Check your internet connection and try again." appears and I am signed out.
- Errors: Given this device had a slot and it was given to another device, when I sign in, then "This device was signed out because the account is already active on two other devices." appears and I am signed out.
- Empty states: Given no device is registered yet, when I sign in, then this device takes the first slot, in the background.
- Permissions: Given I am signed in, then I can read and change only my own account's device list.

Business rules:
- The limit is 2 devices per login account; owners and employees each have their own list.
- With two-step verification on, a slot is taken only after a login code was accepted within the last 15 minutes.
- The device list and the two-step check are read at the same time. No slot is taken until both have answered. If the two-step setting gave no answer, it is read once more before the slot is taken.
- The device list must come from the server and has 10 seconds to answer.
- A slot is taken in one database transaction, so two devices cannot both take the last slot.
- When this device already has a slot, only its sign-in time is updated. This happens in the background, does not delay the user, and never takes back a slot that was lost in the meantime.
- Logging out waits up to 5 seconds for a slot that is still being taken, so that it is given back.
- Only sign-in with a password takes a free slot in the background. The start of the app waits for it.

Source: `lib/core/services/active_session_service.dart` (`ActiveSessionService.gateLogin`, `readSlots`, `_claimFreeSlot`, `_refreshOwnSlot`, `claimReplacingOtherDevice`, `clearIfOwned`), `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._signOutLate`), `lib/core/services/active_session_policy.dart` (`ActiveSessionPolicy`), `lib/core/services/login_verified_policy.dart` (`LoginVerifiedPolicy`), `lib/core/ui/active_session_prompts.dart` (`ActiveSessionPrompts.handleGateFailure`), `firestore.rules` (`/users/{userId}/session`)

Inventory IDs: INV-AUTH-010, INV-AUTH-011, INV-AUTH-012, INV-AUTH-013, INV-AUTH-014, INV-AUTH-051

### US-AUTH-003: Ask for a login code when two-step verification is on
Status: Implemented

As a shop owner or employee with two-step verification, I want a login code to be required after my password, so that a stolen password is not enough to get in.

Acceptance criteria:
- Success: Given two-step verification is on and the device limit check passes, when my password is accepted, then a code is sent to my email and the login code page opens.
- Validation: None in code (the code itself is checked on the login code page, which is not described yet).
- Errors: Given the code cannot be sent, when I sign in, then the server's message is shown and I stay on the login page.
- Empty states: None in code.
- Permissions: Given two-step verification is on, when only my password was accepted, then no device slot is taken and no shop data is loaded. The account and the paid access are already asked for, but the account is cleared again before the login code page opens.

Business rules:
- Sending the code has 15 seconds to succeed.
- This also applies while turning on two-step verification is hidden (US-AUTH-013).
- Reading the two-step setting has 3 seconds. If it fails, sign-in treats two-step verification as off (see Q-002).

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`), `lib/core/services/two_step_verification_service.dart` (`TwoStepVerificationService.readEnabled`, `isEnabledForUid`, `sendLoginOtp`), `functions/index.js` (`sendLoginOtp`)

Inventory IDs: INV-AUTH-015, INV-AUTH-016

### US-AUTH-004: Load shop settings during sign-in
Status: Implemented

As a shop owner or employee, I want my shop's settings to be loaded before I use a page that needs them, so that my first bill or purchase uses the right units and tax defaults.

Acceptance criteria:
- Success: Given sign-in was accepted, when the app opens, then the first screen is shown without waiting for product columns, units and GST defaults. For a user with the Billing module this is Billing.
- Success (Billing and Dashboard): Given these settings are still loading, when I open Billing or the Dashboard from the bar, then there is no loader. Billing loads its GST setting itself.
- Success (other pages): Given these settings are still loading, when I open any other page from the bottom bar, a page from Quick Actions, Business Reports or GST from the side menu, or any other section on web and desktop, then a loader is shown until they are loaded. After that pages open without this loader.
- Success (phone, other side menu pages): Given these settings are still loading, when I open My Profile, Shop Details, Expenses, Employees, the password or two-step page, Notifications, the QR display or a legal text from the side menu on a phone, then it opens at once. These pages do not use the settings.
- Success (reports): Given sign-in was accepted, when the app opens, then purchase, bill and stock report column settings may still be loading, and finish in the background.
- Validation: None in code.
- Errors: Given these settings are not loaded within 6 seconds, or loading fails, when I wait at the loader, then the page opens anyway and unfinished loading continues in the background.
- Empty states: Given the shop has no saved GST settings on the server, then the settings saved on this device are used; if there are none, the built-in defaults are used.
- Permissions: Given I am an employee, then the shop owner's settings are loaded.

Business rules:
- Loading starts after the account is loaded and another account's offline data is removed, at the same time as the paid access check.
- An employee without the Billing module starts on the first page they may use. If that is not the Dashboard, the loader can appear on it.
- The loader is also used for the full-page view of Billing, Stock and Purchase, for Bill Settings and Purchase Settings in the web and desktop header, and for the page opened from a notification.
- Report columns load after product columns, because reports include the shop's custom product columns.
- Data sync starts after the server function for paid access has answered or given up and after these settings, and does not delay opening the app.

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._hydrateOwnerSettings`, `_enterApp`), `lib/core/services/product_settings_service.dart`, `lib/core/services/unit_catalog_service.dart`, `lib/core/services/gst_settings_service.dart` (`reload` in each), `lib/core/ui/owner_settings_gate.dart` (`OwnerSettingsGate`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_OptimizedDashboardViewState`), `lib/common_widgets/quick_actions_overlay.dart` (`buildQuickActionItems`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._navigateToPage`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.startAfterLogin`)

Inventory IDs: INV-AUTH-017, INV-AUTH-018, INV-AUTH-019, INV-AUTH-020, INV-AUTH-052

### US-AUTH-005: Open the app quickly when I am already signed in
Status: Implemented

As a shop owner or employee who is still signed in, I want the app to open without a long wait on the start page, so that I can start billing at once.

Acceptance criteria:
- Success (first page): Given I start the app, when its services are not ready yet, then the start page is already shown, without an error.
- Success (company name): Given the start page is shown, when I look at the bottom, then "Powered by" is there in very small letters with "Chaturbhuj Solutions" below it, and there is no version number. On the web the loading page before the app shows the same.
- Success: Given I am remembered and signed in and the server answers fast, when I start the app, then it opens as soon as all checks have passed.
- Success (slow server): Given the server does not answer within 2 seconds, when this device has confirmed answers from before, then the app opens with those answers. The checks go on in the background (US-AUTH-006).
- Validation: Given my email is not verified, when I start the app, then the email verification page opens.
- Errors: Given a check has no confirmed answer from before, when the server is slow, then the start page waits for the server as long as that check allows.
- Errors: Given the server refuses in time, when I start the app, then the app does not open: a deactivated employee sees "Account access denied. Contact your shop admin." and the login page, a device without a slot is handled as in US-AUTH-002, and a shop without paid access gets the subscription screen (US-SUB-002).
- Errors: Given the start page has not finished after 18 seconds and is not waiting for the biometric unlock, then the login page opens.
- Empty states: Given "Remember me" is off, when I start the app, then I am signed out and the login page opens.
- Permissions: Given two-step verification is on, when I start the app, then the device limit check always waits for the server, and a login code is asked unless one was accepted recently.

Business rules:
- On the start page "Powered by" has font size 8 and "Chaturbhuj Solutions" font size 11. Both are the same in all languages. In the desktop layout they are not shown while the unlock button is there.
- Four checks: two-step setting, device limit, role with modules, and paid access. They share one wait of 2 seconds, which starts when the first one is sent. The start of the app itself and removing another account's offline data come on top.
- The role and the paid access are requested at the start, together with the two-step setting.
- Confirmed answers from before are: the two-step setting in the copy on this device, a device slot taken here and not signed out since, the role stored for this user, and a paid period that has not ended.
- A device limit check that passed is not repeated within 1 minute. After a longer biometric unlock it is asked again, with a new wait of 2 seconds.

Source: `lib/core/ui/splash_page.dart` (`_SplashPageState._initializeApp`, `_startServerChecks`, `_passActiveSessionGate`, `_prepareSession`, `_navigateToDashboard`, `_buildDesktopSplash`, `_buildMobileSplash`), `_buildPoweredBy` in the same file, `web/index.html`, `lib/core/services/startup_answer.dart` (`answerWithin`), `lib/core/services/active_session_service.dart` (`ActiveSessionService.wasClaimedHere`), `lib/core/services/two_step_verification_service.dart` (`TwoStepVerificationService.lastKnownEnabled`), `lib/core/access/access_control_service.dart` (`AccessControlService.restoreLastConfirmed`)

Inventory IDs: INV-AUTH-021, INV-AUTH-022, INV-AUTH-023

### US-AUTH-006: Act on a server answer that comes after the app has opened
Status: Implemented

As the system, I want to act on late server answers, so that opening the app quickly gives nobody access that was taken away.

Acceptance criteria:
- Success (other device): Given the app opened before the device limit check answered, when the server says this device lost its slot or two other devices are active, then the user is logged out.
- Success (deactivated): Given the app opened with the stored role, when the server says that the employee is deactivated, then the user is logged out, however late the answer is.
- Success (two-step): Given the app opened without a login code, when the server says two-step verification is on, then the start page runs again and asks for the code.
- Success (other shop): Given the app opened with the stored role, when the server says that the account belongs to another shop, then, however late the answer is, no new sync starts and the app waits until a running sync has ended. Only then it uses the new shop, removes the data of the old shop from the device, runs the start page again and downloads the data of the new shop. This does not wait for the fingerprint.
- Success (paid access): See US-SUB-002.
- Validation: None in code.
- Errors: Given the late answer is an error, such as no connection, then nothing happens and the app stays open.
- Empty states: None in code.
- Permissions: Given another user has signed in meanwhile, when a late answer for the first user comes, then it is ignored.

Business rules:
- The reason is not shown to the user, and all open pages are closed (see Q-067).
- Clearing the old data also stops downloaded records that are still being saved (US-SYNC-007).
- Waiting for a running sync has no time limit. Until it ends, the open app keeps working with the old shop and its modules.
- Changes for the old shop that are not sent when that sync has ended are removed with its data. This includes what is saved while the app waits.

Source: `lib/core/ui/splash_page.dart` (`_SplashPageState._endSession`, `_replaceAll`, `_prepareSession`, `_passActiveSessionGate`, `_loadTenant`, `_switchShop`, `_startWithNewShop`), `lib/core/access/access_control_service.dart` (`AccessControlService.loadForCurrentUser`, `shopChangePending`, `adoptNewShop`), `lib/core/services/startup_answer.dart` (`answerWithin`), `lib/core/services/local_user_data_guard.dart` (`LocalUserDataGuard.ensureBoundToCurrentUser`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.isSyncing`, `startAfterLogin`), `lib/core/services/logout_service.dart` (`LogoutService.logout`)

Inventory IDs: INV-AUTH-024

### US-AUTH-007: Keep the limits of an employee without a server answer
Status: Implemented

As a shop owner, I want an employee to keep the modules I allowed when there is no connection, so that nobody gets more access by going offline.

Acceptance criteria:
- Success: Given an employee whose role was confirmed on this device before, when the account cannot be loaded from the server, then the employee keeps that shop and those modules.
- Success (sign out): Given the user logs out, when the logout runs, then the stored role is removed from the device.
- Validation: None in code.
- Errors: Given the server says the employee is deactivated, when the account is loaded, then the stored role is removed and access is refused.
- Empty states: Given no role was stored on this device, when the account cannot be loaded and the role cannot be read, then the user is treated as a shop owner of their own account (see Q-005).
- Permissions: Given a stored role, when another user is signed in, then it is not used.

Business rules:
- Stored per user on the device: shop, owner or employee, allowed modules, name, token number and counter access. It is stored each time the account is loaded. If the app is already open with another shop, the new shop and modules are stored at once but used only after the change of shop (US-AUTH-006).
- If the employee record cannot be read, the modules in the login token are used and stored (see Q-065).

Source: `lib/core/access/access_control_service.dart` (`AccessControlService.loadForCurrentUser`, `restoreLastConfirmed`, `_useConfirmed`, `_rememberConfirmed`, `_forgetConfirmed`, `_applyEmployee`, `clear`)

Inventory IDs: INV-AUTH-025, INV-AUTH-026

### US-AUTH-008: Reset a forgotten password with a code from my email
Status: Implemented

As a shop owner or employee who forgot the password, I want to set a new one with a code from my email, so that I can sign in again without the old password.

Acceptance criteria:
- Success (open): Given the login page, when I tap "Forgot password?", then a page opens with the email I typed on the login page already filled in. A contact number is not taken over, because the reset is by email.
- Success (code): Given a valid email address, when I tap "Send code", then the step "Set a new password" opens and says that a 6-digit code was sent if this email has an account.
- Success (email): Given a code was sent, when I open the email, then I see the C-Billing logo, "Reset your password", a green card with "Your code" and the 6 digits, "It is valid for 10 minutes. Do not share it with anyone.", help below "Didn’t ask for this?" and a line asking not to reply.
- Success (reset): Given the right code and a new password that I typed twice, when I tap "Reset password", then "Password changed. Sign in with the new password." appears. The login page is shown with my email filled in and an empty password. I am not signed in yet.
- Success (send again): Given the code step, when 60 seconds have passed, then I can tap "Send again". Until then "Resend in <seconds> s" is shown.
- Success (wrong address): Given the code step, when I tap "Change" beside my email, then I can correct it and ask for a new code.
- Validation: Given a wrong email address, then "Enter a valid email address" appears. Given a code without 6 digits, then "Enter the 6-digit code" appears.
- Validation (password): Given a new password of less than 6 characters, then "Password must be at least 6 characters" appears. Given two different passwords, then "Passwords do not match" appears.
- Errors: Given a wrong, used or expired code, when I tap "Reset password", then "The code is wrong or has expired. Check it or ask for a new one." appears below the code.
- Errors (no answer): Given the server does not answer within 25 seconds, then "Could not reach the server. Check the internet and try again." appears, and no reset link is sent instead.
- Errors (no code possible): Given the server cannot send a code, then a reset link is sent instead (US-AUTH-009).
- Empty states: Given no email was typed on the login page, when the page opens, then the email field is empty and ready for typing.
- Permissions: Given I am not signed in, then I can use the page. Given a deactivated employee, then no code is sent and the page does not say so.

Business rules:
- The page and the server never tell whether an account exists. Without an account the same text is shown, but no email is sent.
- A code is valid for 10 minutes and works once. After 5 wrong tries it is refused, even when the right code is typed. A new code replaces the one before.
- The server sends emails for one account at least 45 seconds apart and at most 5 in an hour. Codes and links (US-AUTH-009) count together. Above that nothing is sent, and the page still says that it was sent (see Q-085).
- Asking for a link does not end a code that was sent before.
- The server keeps only a scrambled form of the code. No app user can read it.
- The new password can have at most 128 characters.
- After a reset the email counts as verified, and the server ends the sign-ins on all devices (see Q-084). If "Remember me" is on for this email on this device, the remembered password is replaced.
- The email with the code is in English, Hindi or Marathi, like the app. The logo is part of the email, so it is not loaded from the internet. A mail app that shows only plain text gets the code, the 10 minutes and the help without the design.
- The next sign-in is a normal one, with the device limit, two-step verification and paid access checks. Shop data, bills and ledger are not touched.
- There is no code by SMS.
- It works only after both server functions are published and email sending is set up on the server. Until then every user gets the link (US-AUTH-009).

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._openForgotPassword`), `lib/features/authentication/presentation/pages/forgot_password_page.dart` (`_ForgotPasswordPageState._send`, `_reset`, `_buildCodeStep`), `lib/core/services/password_reset_service.dart` (`PasswordResetService.request`, `confirm`, `updateRemembered`), `functions/password_reset.js` (`createService`: `request`, `confirm`), `functions/email_layout.js` (`codeEmail`, `layout`), `functions/email_templates/logo.png`, `functions/index.js`, `firestore.rules`

Inventory IDs: INV-AUTH-027, INV-AUTH-028, INV-AUTH-029, INV-AUTH-030, INV-AUTH-031, INV-AUTH-032, INV-AUTH-033, INV-AUTH-034, INV-AUTH-035, INV-AUTH-036, INV-AUTH-037, INV-AUTH-049

### US-AUTH-009: Reset a forgotten password with a link from my email
Status: Implemented

As a shop owner or employee who forgot the password, I want a reset link when a code cannot be sent or does not arrive, so that I can still set a new password.

Acceptance criteria:
- Success (automatic): Given the server cannot send a code, when I tap "Send code", then a reset link is sent and "Check your email" is shown with the steps: open the link, set a new password, come back and sign in.
- Success (own choice): Given the code step and 60 seconds have passed, when I tap "Code not received? Email me a reset link", then the link is sent and the same steps are shown.
- Success (send again): Given the link step, when 60 seconds have passed and I tap "Send again", then the link is sent again.
- Success (email from the server): Given I asked for the link with my own choice or with "Send again", when the server can send email, then the email has the C-Billing logo, "Reset your password", a green card with my email address and the button "Choose a new password", "This link works once and expires soon.", help below "Didn’t ask for this?" and the link to copy.
- Success (language): Given the app is in Hindi or Marathi, when this email is sent by the server, then its subject and text are in that language. Otherwise they are in English.
- Success (back): Given the link step, when I tap "Back to login", then the login page is shown with my email filled in.
- Validation: Given a wrong email address, then "Enter a valid email address" appears.
- Errors: Given Firebase sends the link and refuses because of too many requests, then "Too many attempts. Try again after some time." appears.
- Errors (server cannot send): Given the server cannot send the link, then Firebase sends its own email instead, and the same steps are shown.
- Errors (limit of the server): Given 5 codes and links were already sent in an hour, when I ask for a link, then no email is sent and the page still shows the steps (see Q-085).
- Errors (no connection): Given there is no connection or no answer within 25 seconds, then "Could not reach the server. Check the internet and try again." appears. When the server does not answer in time, no second email is sent by Firebase. For other errors "Could not reset the password. Try again." appears.
- Empty states: Given the email has no account, then the same steps are shown and nothing says that there is no account.
- Permissions: Given I am not signed in, then I can ask for the link. Given a deactivated employee, then the server sends no link and the page does not say so.

Business rules:
- The first step always asks for a code. The link is used when the server functions are not published, when email sending is not set up or fails, and on devices where the functions cannot be called, such as Windows.
- For "Email me a reset link" and "Send again" the server is asked first. When the server could not send a code after "Send code", the link comes from Firebase at once.
- The page behind the link always comes from Firebase, also when the server sends the email.
- The logo is part of the email from the server. A mail app that shows only plain text gets the link and the help without the design.
- The server part has to be published first (see Q-095).
- When Firebase sends the email, the app asks for English, Hindi or Marathi.
- For the email from Firebase the project has a ready text in the same design: the email address of the account, a button "Choose a new password", the link to copy, "This link works once and expires soon." and help. It is only in English (see Q-091). Its logo is loaded from the website.
- This text is not used by itself. It has to be pasted into the Firebase Console by hand, again after each change, and the logo has to be on the website. Until then the email from Firebase looks as set there.
- The app does not learn that the password was changed. A password kept by "Remember me" stays the old one until the next sign-in.

Source: `lib/core/services/password_reset_service.dart` (`PasswordResetService.request`, `sendLink`, `_sendPlainLink`, `sendFirebaseLink`), `lib/features/authentication/presentation/pages/forgot_password_page.dart` (`_ForgotPasswordPageState._sendLink`, `_buildLinkStep`), `functions/password_reset.js` (`createService`: `request`, `buildLinkEmail`), `functions/email_layout.js` (`linkEmail`, `linkLayout`, `firebaseResetTemplate`), `functions/email_templates/logo.png`, `functions/email_templates/firebase_password_reset.html`, `hosting/public/images/email-logo.png`

Inventory IDs: INV-AUTH-038, INV-AUTH-039, INV-AUTH-050, INV-AUTH-055

### US-AUTH-010: Sign in with my contact number
Status: Implemented

As a shop owner or employee, I want to sign in with my contact number instead of my email, so that I need not remember which email I used.

Acceptance criteria:
- Success: Given an account with my contact number, when I type the number and the right password and tap Sign In, then sign-in continues as with my email, with the same checks (US-AUTH-001, US-AUTH-002, US-AUTH-003).
- Success (writing): Given the number 9876543210, when I type it with +91, 91 or 0 in front, or with spaces, dashes, dots or brackets, then it is recognised.
- Success (shared number): Given two accounts with the same number but different passwords, when I sign in, then the password decides which account is opened.
- Validation: See US-AUTH-001. A number has 10 digits and starts with 6, 7, 8 or 9.
- Errors (wrong): Given a wrong password or a number that no account has, when I sign in, then "Wrong contact number or password" appears. The text is the same in both cases.
- Errors (use the email): Given two accounts with the same number and the same password, or more than 5 accounts with the number, when I sign in, then "Could not sign in with this contact number. Sign in with your email address." appears.
- Errors (not available): Given the server function is not published, or the app runs on Windows or Linux, when I sign in with a number, then the same text appears. Signing in with the email works.
- Errors (too many): Given too many tries, then "Too many attempts. Try again after some time." appears.
- Errors (no connection): Given the server cannot be reached or does not answer within 20 seconds, then "Could not reach the server. Check the internet and try again." appears.
- Empty states: None in code.
- Permissions: Given a deactivated login, when its number is used, then it is treated as a wrong number or password.

Business rules:
- The server compares the number with the contact number from sign-up, the phone in My Profile and the phone of an employee. It tells the app the email only when the password is right.
- Limits: 10 tries for one number and 60 tries from one internet address, each in 15 minutes. A right sign-in clears the count of the number, not that of the address.
- "Remember me" keeps the email, not the number.
- Contact numbers are not checked with a code and need not be unique (see Q-086).
- A phone saved in My Profile can be used too, but the number from sign-up keeps working next to it (see Q-087).
- It works only after the server function is published.

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`), `lib/core/services/phone_login_service.dart` (`PhoneLoginService.normalize`, `emailFor`), `functions/phone_login.js` (`createService`: `resolve`, `countTry`, `findEmails`), `functions/index.js`, `lib/features/dashboard/presentation/pages/profile_page.dart` (`_saveProfile`), `firestore.rules`

Inventory IDs: INV-AUTH-040, INV-AUTH-041, INV-AUTH-042, INV-AUTH-043

### US-AUTH-011: Create an account in two steps
Status: Implemented

As a new shop owner, I want to sign up in two short steps, so that I can start using the app.

Acceptance criteria:
- Success (step 1): Given "About you", when I enter my first name and contact number and tap Continue, then step 2 "Sign-in details" opens. The bar and "Step 2 of 2" show where I am.
- Success (create): Given an email, a password and the same password again, when I tap "Create Account", then the account is made, "Verification email sent" appears and the email verification page opens.
- Success (back): Given step 2, when I go back, then step 1 is shown and everything I typed is kept. Going back from step 1 leaves the page.
- Success (password hint): Given I type a password, then "Weak password", "Good password" or "Strong password" is shown. This is only advice.
- Validation (step 1): Given no first name, then "First name cannot be empty" appears at the field. Given a wrong contact number, then "Enter a valid 10-digit phone number" appears.
- Validation (step 2): Given a wrong email, then "Enter a valid email address" appears at the field. Given less than 6 characters, then "Password must be at least 6 characters" appears. Given two different passwords, then "Passwords do not match" appears.
- Errors (email in use): Given the email has an account, when I tap "Create Account", then "This email already has an account. Sign in instead." appears at the email field until I change it.
- Errors (no connection): Given there is no internet, then "Could not reach the server. Check the internet and try again." appears.
- Errors (details not saved): Given the login was made but saving my details failed, when I tap "Create Account" again, then only the details are saved again. Email and password cannot be changed any more.
- Empty states: Given the page opens, then all fields are empty.
- Permissions: None in code. Everybody can sign up.

Business rules:
- Middle name, last name and address are optional. Names and address get capital letters while typing (US-CORE-010).
- The contact number can be typed as in US-AUTH-010 and is saved as 10 digits. It is not checked if another account has it.
- While the account is being made, the button shows a spinner, and tapping again or going back does nothing.
- If saving the details takes more than 20 seconds, the page goes on to email verification, and the details are sent when the network is back.
- If the verification email cannot be sent, the page goes on without an error and still says "Verification email sent".
- A new account has no paid subscription and may have 1 employee login.
- "Good password" needs 8 characters of 2 kinds, "Strong password" 10 characters of 3 kinds. The kinds are small letters, capital letters, digits and other signs.
- On a screen that is 1000 points wide or more, a panel with the logo is shown beside the form.

Source: `lib/features/authentication/presentation/pages/signup.dart` (`_SignupPageState._continue`, `_submit`, `_createAccount`, `_buildPersonStep`, `_buildLoginStep`, `_buildStrength`), `lib/features/authentication/presentation/widgets/auth_form.dart` (`AuthTextField`, `AuthPrimaryButton`), `lib/core/services/phone_login_service.dart` (`PhoneLoginService.normalize`), `firestore.rules`

Inventory IDs: INV-AUTH-044, INV-AUTH-045, INV-AUTH-046, INV-AUTH-047, INV-AUTH-048

### US-AUTH-012: Turn off two-step verification
Status: Partial

As a shop owner or employee with two-step verification on, I want to turn it off, so that I can sign in without a code.

The menu line and the page are there, but the server refuses to turn it off, because the app sends no code (Q-113).

Acceptance criteria:
- Success (menu): Given two-step verification is on, when I open the side menu, then "2-step verification" is shown with "On", and tapping it opens its page with the switch on.
- Success (turn off): None in code that works. When I turn the switch off, the app asks the server without a code, and the server refuses.
- Validation: Given a request without a 6-digit code, then the server answers "Verify with the 6-digit email code first".
- Errors: Given the server refuses, then its message is shown and the switch stays on.
- Empty states: Given two-step verification is off, or its setting cannot be read, then the line is not in the menu.
- Permissions: Every signed-in user, for the own account only.

Business rules:
- The setting is read each time the side menu opens, so the line can appear a moment later than the other lines.

Source: `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._menuSections`, `_loadTwoStepStatus`), `lib/features/authentication/presentation/pages/two_step_verification_page.dart` (`_TwoStepVerificationPageState._onToggle`), `lib/core/services/two_step_verification_service.dart` (`TwoStepVerificationService.offered`, `isEnabledForCurrentUser`, `setEnabled`), `functions/index.js` (`setTwoStepVerification`)

Inventory IDs: INV-AUTH-056, INV-AUTH-057, INV-AUTH-058

### US-AUTH-013: Turn on two-step verification
Status: Partial

As a shop owner or employee, I want to turn on two-step verification, so that a stolen password is not enough to get in.

Temporarily hidden since 2026-12-30, not removed. The page and the server part are still in the code, but the app gives no way to open the page to someone who has it off.

Acceptance criteria:
- Success (now): Given two-step verification is off, when I open the side menu, then there is no line for it.
- Success (when offered again): Given the switch on the page, when I turn it on, enter the code from my email and tap "Confirm & enable", then "2-step verification enabled" is shown.
- Validation: Given a code that does not have 6 digits, then "Enter the 6-digit code" is shown.
- Errors: Given the code is wrong or older than 10 minutes, or cannot be sent, then the server's message is shown.
- Empty states: None in code.
- Permissions: Every signed-in user, for the own account only.

Business rules:
- One setting in the app code (`offered`, now false) hides it. It cannot be changed in the app.
- While it is hidden, the tour "Account & Settings" has no step about it.
- People who have it on are still asked for the code at sign-in (US-AUTH-003).

Source: `lib/core/services/two_step_verification_service.dart` (`TwoStepVerificationService.offered`, `sendLoginOtp`, `setEnabled`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._menuSections`), `lib/features/authentication/presentation/pages/two_step_verification_page.dart` (`_TwoStepVerificationPageState._onToggle`, `_confirmEnable`, `_resend`), `lib/features/app_tour/tour_catalog.dart` (`TourCatalog._account`), `functions/index.js` (`setTwoStepVerification`, `sendLoginOtp`)

Inventory IDs: INV-AUTH-059, INV-AUTH-060
