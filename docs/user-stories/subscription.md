# Subscription (SUB)

Coverage: partial. Only the paid access check during sign-in and at app start is described here. The subscription and payment screens, Play Store purchases, pricing and the admin functions are not written yet.

### US-SUB-001: Confirm paid access during sign-in
Status: Implemented

As the system, I want to confirm that the shop has paid access during sign-in, so that only paying shops open the app and a slow network does not lock them out.

Acceptance criteria:
- Success: Given the shop's paid period has not ended, when a user signs in, then the app shell opens as soon as the server function or the shop owner's account record first says that access is paid.
- Validation: Given the server function denies access before the app is open, when a user signs in, then the subscription screen opens, also when the account record says it is paid. The paid period remembered on this device is deleted.
- Validation (late): Given the app was opened by the account record, when the check still ends in a denial, then all pages are closed and the subscription screen opens.
- Errors: Given the server function does not answer, when a user signs in, then the shop owner's account record decides; if that cannot confirm access, the paid period remembered on this device decides.
- Errors: Given the check takes longer than 14 seconds, when a user signs in, then the last known paid period decides.
- Empty states: Given a new account without a subscription, when the user signs in, then the subscription screen opens.
- Permissions: Given an employee signs in, then the shop owner's subscription decides.

Business rules:
- The server function is asked once per sign-in, right after the password is accepted, together with the other questions (US-AUTH-001). An older remembered answer is never used here.
- The account record of a shop owner is read at the same moment. For an employee the record of the shop owner is read, after the employee's account is loaded.
- With two-step verification on, the function is also asked, but its answer is not used to open the app before the login code.
- The server function has 8 seconds to answer. The account record is read with 6 seconds for the server and then 2 seconds for the copy on the device.
- Status "inactive" (in any letter case) always means no access, even if an end date is still stored.
- Otherwise the stored end date decides. With status "active" and no end date, access lasts 365 days from the subscription date.
- Trial dates never give access.

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`, `_enterApp`, `_showSubscriptionLate`), `lib/core/services/subscription_service.dart` (`SubscriptionService.fetchAccessFromApi`, `readAccessDoc`, `isValidFromPendingAccess`, `isWithinLastKnownWindow`), `lib/core/services/startup_answer.dart` (`warmAccessAnswer`), `functions/index.js` (`getSubscriptionAccess`, `resolveSubscriptionAccess`)

Inventory IDs: INV-SUB-001, INV-SUB-002, INV-SUB-003, INV-SUB-004, INV-SUB-007

### US-SUB-002: Confirm paid access when the app starts
Status: Implemented

As the system, I want to confirm paid access for a user who is already signed in, so that a paying shop opens fast and a stopped shop is still locked.

Acceptance criteria:
- Success: Given this device remembers a paid period that has not ended, when the server function or the shop owner's account record first says that access is paid, then the app opens.
- Success (slow server): Given the same, when neither has answered at the end of the shared wait of 2 seconds (US-AUTH-005), then the app opens if the last known paid period has not ended.
- Validation: Given the server function denies access before the app is open, then the subscription screen opens, also when the account record says it is paid.
- Validation (late): Given the app is already open, when the check still ends in a denial, then all pages are closed and the subscription screen opens.
- Errors: Given the server function does not answer, then the account record decides, then the paid period remembered on this device, as in US-SUB-001.
- Empty states: Given this device remembers no paid period, when the app starts, then it waits up to 5 seconds for the check and then uses the last known paid period. Without one the subscription screen opens.
- Permissions: Given an employee, then the shop owner's subscription decides.

Business rules:
- The server function is asked once per app start, at the same time as the other checks.
- An account record with status "inactive" never opens the app.
- When the function denies access, or it does not answer and the record is "inactive", the paid period remembered on this device is deleted.

Source: `lib/core/services/subscription_service.dart` (`SubscriptionService.isSubscriptionValidQuick`, `_decideAccess`, `_accessFromUserDoc`, `isWithinLastKnownWindow`), `lib/core/services/startup_answer.dart` (`warmAccessAnswer`), `lib/core/ui/splash_page.dart` (`_SplashPageState._navigateToDashboard`)

Inventory IDs: INV-SUB-005, INV-SUB-006
