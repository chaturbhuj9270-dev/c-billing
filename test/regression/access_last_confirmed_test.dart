// The role confirmed last opens the app when the server is slow.
// Feature: splash-speed.
import 'dart:convert';
import 'dart:io';

import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/access/app_module.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: depend_on_referenced_packages, implementation_imports
import 'package:firebase_auth_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUpAll(() async {
    for (final name in [
      'registerIdTokenListener',
      'registerAuthStateListener',
    ]) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_auth_platform_interface.'
        'FirebaseAuthHostApi.$name',
        (_) async =>
            const StandardMessageCodec().encodeMessage(<Object?>['auth_$name']),
      );
      messenger.setMockMethodCallHandler(
        MethodChannel('auth_$name'),
        (_) async => null,
      );
    }
    await Firebase.initializeApp();
    SharedPreferences.setMockInitialValues({
      'access_control_last_staff': jsonEncode({
        'ownerId': 'owner',
        'isOwner': false,
        'modules': ['billing', 'password'],
        'name': 'Staff',
        'token': 1,
        'counter': true,
      }),
    });
  });

  Future<void> signIn(String? uid) async {
    FirebaseAuth.instance.authStateChanges();
    await pumpEventQueue();
    await messenger.handlePlatformMessage(
      'auth_registerAuthStateListener',
      const StandardMethodCodec().encodeSuccessEnvelope({
        'user': uid == null
            ? null
            : [
                [
                  ...[uid, 's@x.in', null, null, null, false, true],
                  ...List.filled(5, null),
                ],
                <Object?>[],
              ],
      }),
      (_) {},
    );
    await pumpEventQueue();
    expect(FirebaseAuth.instance.currentUser?.uid, uid);
  }

  test('is never used for somebody who is not signed in', () async {
    final access = AccessControlService.instance;
    expect(await access.restoreLastConfirmed('staff'), isFalse);
    expect(access.isLoaded, isFalse);
  });

  test('without a connection staff keep their limits', () async {
    final access = AccessControlService.instance;
    await signIn('staff');
    // Firestore does not answer in this test, like a phone without internet.
    await access.loadForCurrentUser();
    expect(access.isOwner, isFalse);
    expect(access.dataOwnerId, 'owner');
    expect(access.canAccess(AppModule.billing), isTrue);
    expect(access.canAccess(AppModule.events), isFalse);
  });

  test('another shop is used only after running syncs are done', () async {
    final access = AccessControlService.instance;
    // The login token now names another shop.
    const api = 'dev.flutter.pigeon.firebase_auth_platform_interface.';
    const codec = FirebaseAuthUserHostApi.pigeonChannelCodec;
    messenger.setMockMessageHandler(
      '${api}FirebaseAuthUserHostApi.getIdToken',
      (_) async => codec.encodeMessage(<Object?>[
        PigeonIdTokenResult(
          token: 't',
          claims: {
            'role': 'employee',
            'tenantOwnerId': 'owner-2',
            'modules': ['products'],
          },
        ),
      ]),
    );
    expect(await access.restoreLastConfirmed('staff'), isTrue);
    await access.loadForCurrentUser(holdShopChange: () => true);
    expect(access.shopChangePending, isTrue);
    expect(access.dataOwnerId, 'owner', reason: 'the open app keeps its shop');
    expect(access.canAccess(AppModule.products), isFalse);

    expect(await access.adoptNewShop('staff'), isTrue);
    expect(access.shopChangePending, isFalse);
    expect(access.dataOwnerId, 'owner-2');
    expect(access.canAccess(AppModule.products), isTrue);

    // The same shop again is no change, and new modules count at once.
    await access.loadForCurrentUser(holdShopChange: () => true);
    expect(access.shopChangePending, isFalse);
  });

  test('a shop change waits for the sync, then clears, then restarts', () {
    final splash = File('lib/core/ui/splash_page.dart').readAsStringSync();
    final order =
        [
              'Future<bool> _switchShop(',
              'LiveSyncService.instance.stop();',
              'while (SyncBootstrap.isSyncing)',
              'access.adoptNewShop(uid)',
              'Future<void> _startWithNewShop(',
              'await LocalUserDataGuard.ensureBoundToCurrentUser();',
              '_replaceAll(const SplashPage());',
            ]
            .map(
              (part) => splash.indexOf(
                part,
                splash.indexOf('_switchShop(String') - 40,
              ),
            )
            .toList();
    expect(order, isNot(contains(-1)));
    expect(order, [...order]..sort());
  });

  test('signing out forgets it', () async {
    AccessControlService.instance.clear();
    await pumpEventQueue();
    expect(
      await AccessControlService.instance.restoreLastConfirmed('staff'),
      isFalse,
    );
  });
}
