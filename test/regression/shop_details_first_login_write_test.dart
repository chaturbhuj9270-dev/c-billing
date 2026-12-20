import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first shop save repairs auth, tenant, and paid access before writing', () {
    final shop = File(
      'lib/features/shop/presentation/pages/shop_details_page.dart',
    ).readAsStringSync();
    final saveStart = shop.indexOf('Future<void> _saveShopDetails()');
    final saveEnd = shop.indexOf('Future<void> _pickAndUploadQrCode()');
    final saveBody = shop.substring(saveStart, saveEnd);

    expect(saveBody.contains('prepareOwnerWrites()'), isTrue);
    expect(saveBody.contains('isPermissionDenied'), isTrue);
    expect(saveBody.contains("'shopName':"), isTrue);
    expect(saveBody.contains("'shopLogoBase64':"), isFalse);
  });

  test('signup and login refresh the ID token before Firestore writes', () {
    final signup = File(
      'lib/features/authentication/presentation/pages/signup.dart',
    ).readAsStringSync();
    final login = File(
      'lib/features/authentication/presentation/pages/login.dart',
    ).readAsStringSync();
    final verify = File(
      'lib/features/authentication/presentation/pages/email_verification_page.dart',
    ).readAsStringSync();

    expect(signup.contains('getIdToken(true)'), isTrue);
    expect(signup.contains('AccessControlService.instance.clear()'), isTrue);
    expect(login.contains('getIdToken(true)'), isTrue);
    expect(login.contains('isSubscriptionValid(force: true)'), isTrue);
    expect(verify.contains('isSubscriptionValid(force: true)'), isTrue);
    expect(
      login.indexOf('loadForCurrentUser()') <
          login.indexOf('ProductSettingsService.instance.reload()'),
      isTrue,
    );
    expect(verify.contains('getIdToken(true)'), isTrue);

    final otp = File(
      'lib/features/authentication/presentation/pages/login_otp_page.dart',
    ).readAsStringSync();
    expect(otp.contains('getIdToken(true)'), isTrue);
    expect(otp.contains('isSubscriptionValid('), isTrue);
    expect(otp.contains('force: true'), isTrue);
  });

  test('subscription access cache is tied to the signed-in uid', () {
    final source = File(
      'lib/core/services/subscription_service.dart',
    ).readAsStringSync();
    expect(source.contains('_cachedAccessUid == uid'), isTrue);
    expect(source.contains('prepareOwnerWrites()'), isTrue);
    expect(source.contains('Source.server'), isTrue);
    expect(
      source.contains("await ref.set({\n          'subscriptionDate': null,"),
      isTrue,
    );
  });

  test('logout drops the in-memory subscription access cache', () {
    final source = File(
      'lib/core/services/logout_service.dart',
    ).readAsStringSync();
    expect(source.contains('clearAccessCache()'), isTrue);
  });
}
