# Subscription (SUB)

Coverage: partial. Only the paid access check during sign-in is described here. The subscription and payment screens, Play Store purchases, pricing, the check on app start and the admin functions are not written yet.

### US-SUB-001: Confirm paid access during sign-in
Status: Implemented

As the system, I want to confirm that the shop has paid access during sign-in, so that only paying shops open the app and a slow network does not lock them out.

Acceptance criteria:
- Success: Given the shop's paid period has not ended, when a user signs in, then the app shell opens.
- Validation: Given the server answers that access is not allowed, when a user signs in, then the subscription screen opens and the paid period remembered on this device is deleted.
- Errors: Given the server function does not answer, when a user signs in, then the shop owner's account record decides; if that cannot confirm access, the paid period remembered on this device decides.
- Errors: Given the check takes longer than 14 seconds, when a user signs in, then the last known paid period decides.
- Empty states: Given a new account without a subscription, when the user signs in, then the subscription screen opens.
- Permissions: Given an employee signs in, then the shop owner's subscription decides.

Business rules:
- The server is asked once per sign-in, right after the login token is refreshed, and that answer is used when the app is about to open. An older remembered answer is never used here.
- With two-step verification on, this request is not made before the login code page.
- The server function has 8 seconds to answer. The account record is read with 6 seconds for the server and then 2 seconds for the copy on the device.
- Status "inactive" (in any letter case) always means no access, even if an end date is still stored.
- Otherwise the stored end date decides. With status "active" and no end date, access lasts 365 days from the subscription date.
- Trial dates never give access.

Source: `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._submit`, `_enterApp`), `lib/core/services/subscription_service.dart` (`SubscriptionService.fetchAccessFromApi`, `isValidFromPendingAccess`, `isWithinLastKnownWindow`), `functions/index.js` (`getSubscriptionAccess`, `resolveSubscriptionAccess`)

Inventory IDs: INV-SUB-001, INV-SUB-002, INV-SUB-003, INV-SUB-004
