import 'package:c_billing/core/services/subscription_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 6, 1);
  DateTime? expiry(Map<String, dynamic> data, {DateTime? authCreatedAt}) =>
      SubscriptionService.accessExpiryFromUserData(
        data,
        authCreatedAt: authCreatedAt,
        now: start,
      );

  test('a stored paid expiry wins over leftover trial fields', () {
    final paid = DateTime(2027, 6, 1);
    expect(
      expiry({
        'subscriptionExpiresAt': paid,
        'subscriptionStatus': 'trial',
        'trialExpiresAt': DateTime(2026, 7, 1),
      }),
      paid,
    );
  });

  test('active with a subscriptionDate gets a full paid year', () {
    expect(
      expiry({'subscriptionStatus': 'active', 'subscriptionDate': start}),
      start.add(SubscriptionService.subscriptionDuration),
    );
  });

  test('active set from the console without a date still gets a year', () {
    expect(
      expiry({'subscriptionStatus': 'active', 'createdAt': start}),
      start.add(SubscriptionService.subscriptionDuration),
    );
    expect(
      expiry({'subscriptionStatus': 'active'}),
      start.add(SubscriptionService.subscriptionDuration),
    );
  });

  test('a trial subscriptionDate is not a paid year and grants no access', () {
    expect(
      expiry({'subscriptionStatus': 'trial', 'subscriptionDate': start}),
      isNull,
    );
  });

  test('trial timestamps no longer grant an access expiry', () {
    final trialEnd = DateTime(2026, 6, 20);
    expect(
      expiry({'trialExpiresAt': trialEnd, 'trialStartedAt': start}),
      isNull,
    );
    expect(expiry({'trialStartedAt': start}), isNull);
    expect(expiry({'createdAt': start.toIso8601String()}), isNull);
    expect(
      expiry({
        'subscriptionStatus': 'inactive',
        'subscriptionDate': null,
      }),
      isNull,
    );
  });

  test('Auth account age no longer grants a trial expiry', () {
    expect(expiry({}, authCreatedAt: start), isNull);
    expect(expiry({}), isNull);
  });

  test('Inactive status is a hard deny and beats leftover expiry fields', () {
    expect(
      expiry({
        'subscriptionStatus': 'Inactive',
        'subscriptionDate': null,
        'trialStartedAt': DateTime(2026, 11, 1),
        'subscriptionExpiresAt': DateTime(2027, 6, 1),
      }),
      isNull,
    );
    expect(
      expiry({
        'subscriptionStatus': 'inactive',
        'trialExpiresAt': DateTime(2027, 1, 1),
      }),
      isNull,
    );
    expect(
      SubscriptionService.isInactiveUserData({
        'subscriptionStatus': 'Inactive',
      }),
      isTrue,
    );
  });
}
