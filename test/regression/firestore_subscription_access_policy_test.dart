import 'package:c_billing/core/services/firestore_subscription_access_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 6, 15);

  group('allowsOwnerProfileCreate (signup / setInitialSubscription)', () {
    test('inactive with null subscriptionDate is allowed', () {
      expect(
        FirestoreSubscriptionAccessPolicy.allowsOwnerProfileCreate(
          hasSubscriptionDateKey: true,
          subscriptionDate: null,
          subscriptionStatus: 'inactive',
        ),
        isTrue,
      );
    });

    test('trial with null subscriptionDate is allowed', () {
      expect(
        FirestoreSubscriptionAccessPolicy.allowsOwnerProfileCreate(
          hasSubscriptionDateKey: true,
          subscriptionDate: null,
          subscriptionStatus: 'trial',
        ),
        isTrue,
      );
    });

    test('trial with no subscriptionDate key is allowed', () {
      expect(
        FirestoreSubscriptionAccessPolicy.allowsOwnerProfileCreate(
          hasSubscriptionDateKey: false,
          subscriptionStatus: 'trial',
        ),
        isTrue,
      );
    });

    test('client-written paid subscriptionDate is denied (the first-time bug)', () {
      expect(
        FirestoreSubscriptionAccessPolicy.allowsOwnerProfileCreate(
          hasSubscriptionDateKey: true,
          subscriptionDate: now,
          subscriptionStatus: 'trial',
        ),
        isFalse,
      );
    });

    test('client-written trialExpiresAt is denied', () {
      expect(
        FirestoreSubscriptionAccessPolicy.allowsOwnerProfileCreate(
          hasSubscriptionDateKey: false,
          subscriptionStatus: 'trial',
          hasTrialExpiresAt: true,
        ),
        isFalse,
      );
    });
  });

  group('hasActiveSubscriptionData', () {
    test('missing-equivalent empty doc without paid fields is denied', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(now: now),
        isFalse,
      );
    });

    test('trialStartedAt within 30 days does not allow writes', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'trial',
          trialStartedAt: DateTime(2026, 6, 1),
        ),
        isFalse,
      );
    });

    test('legacy trial subscriptionDate does not grant a paid year or trial', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'trial',
          subscriptionDate: DateTime(2026, 6, 1),
        ),
        isFalse,
      );
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'trial',
          subscriptionDate: DateTime(2026, 1, 1),
        ),
        isFalse,
      );
    });

    test('trialExpiresAt in the future does not allow writes', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'trial',
          trialExpiresAt: DateTime(2026, 7, 1),
        ),
        isFalse,
      );
    });

    test('active status opens the window', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'active',
        ),
        isTrue,
      );
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'Active',
        ),
        isTrue,
      );
    });

    test('paid expiry in the future allows writes', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionExpiresAt: DateTime(2027, 1, 1),
        ),
        isTrue,
      );
    });

    test('status trial with no timestamps denies (blocks delete+recreate bypass)', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'trial',
        ),
        isFalse,
      );
    });

    test('Inactive hard-denies even with leftover paid expiry', () {
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'Inactive',
          subscriptionExpiresAt: DateTime(2027, 1, 1),
          trialStartedAt: DateTime(2026, 6, 1),
        ),
        isFalse,
      );
      expect(
        FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
          now: now,
          subscriptionStatus: 'inactive',
          subscriptionDate: null,
          trialStartedAt: DateTime(2026, 11, 1),
        ),
        isFalse,
      );
    });

    test('isInactiveStatus is case-insensitive', () {
      expect(FirestoreSubscriptionAccessPolicy.isInactiveStatus('Inactive'), isTrue);
      expect(FirestoreSubscriptionAccessPolicy.isInactiveStatus('INACTIVE'), isTrue);
      expect(FirestoreSubscriptionAccessPolicy.isInactiveStatus('inactive'), isTrue);
      expect(FirestoreSubscriptionAccessPolicy.isInactiveStatus('trial'), isFalse);
    });
  });
}
