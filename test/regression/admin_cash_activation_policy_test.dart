import 'package:c_billing/core/services/firestore_subscription_access_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 6, 15);

  test('cash activation fields grant the same paid window as Play Billing', () {
    expect(
      FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
        now: now,
        subscriptionStatus: 'active',
        subscriptionDate: now,
        subscriptionExpiresAt: now.add(const Duration(days: 365)),
      ),
      isTrue,
    );
  });

  test('admin cash activation cannot leave inactive status in place', () {
    expect(
      FirestoreSubscriptionAccessPolicy.hasActiveSubscriptionData(
        now: now,
        subscriptionStatus: 'inactive',
        subscriptionExpiresAt: now.add(const Duration(days: 365)),
      ),
      isFalse,
    );
  });
}
