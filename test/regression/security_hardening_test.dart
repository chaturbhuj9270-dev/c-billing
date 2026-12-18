import 'dart:io';

import 'package:c_billing/core/database/encrypted_database_plan.dart';
import 'package:c_billing/core/services/app_check_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OTP / Firestore rules hardening', () {
    test('loginOtp is not client-readable in firestore.rules', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains("docId == 'loginVerified'"));
      expect(rules, isNot(contains("docId == 'loginOtp'")));
      expect(rules, contains('never client-readable'));
    });

    test('employee module helpers gate expenses and eventOrders', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('canAccessShopModule'));
      expect(rules, contains("canAccessShopModule(userId, 'expenses')"));
      expect(rules, contains("canAccessShopModule(userId, 'events')"));
    });
  });

  group('Cloud Functions OTP crypto', () {
    test('uses HMAC + crypto.randomInt (not Math.random / unsalted SHA-256)', () {
      final src = File('functions/index.js').readAsStringSync();
      expect(src, contains('OTP_HMAC_SECRET'));
      expect(src, contains('createHmac'));
      expect(src, contains('crypto.randomInt'));
      expect(src, isNot(contains('Math.random()')));
      expect(
        src,
        isNot(contains('createHash("sha256").update(String(otp))')),
      );
    });
  });

  group('Credentials never store password', () {
    test('CredentialsManager source does not write password key', () {
      final src =
          File('lib/core/services/credentials_manager.dart').readAsStringSync();
      expect(src, contains('_purgeStoredPassword'));
      expect(src, contains('password never stored'));
      // Must not persist password on remember-me.
      expect(src, isNot(contains("write(key: _passwordKey, value: password)")));
      expect(src, contains('getRememberedIdentity'));
    });
  });

  group('Release obfuscation docs + script', () {
    test('Play release docs require --obfuscate and split-debug-info', () {
      final doc = File('PLAY_STORE_RELEASE.md').readAsStringSync();
      expect(doc, contains('--obfuscate'));
      expect(doc, contains('--split-debug-info'));
      expect(File('scripts/build_release_aab.sh').existsSync(), isTrue);
      final script = File('scripts/build_release_aab.sh').readAsStringSync();
      expect(script, contains('--obfuscate'));
      expect(script, contains('split-debug-info'));
    });
  });

  group('App Check + encrypted DB plan markers', () {
    test('AppCheckService exists as activatable helper', () {
      expect(AppCheckService.activate, isA<Function>());
    });

    test('encrypted DB plan constants are stable', () {
      expect(
        EncryptedDatabasePlan.legacyFileName,
        'c_billing_db.sqlite',
      );
      expect(
        EncryptedDatabasePlan.encryptedFileName,
        contains('encrypted'),
      );
      expect(
        EncryptedDatabasePlan.secureStorageKeyId,
        startsWith('c_billing_db_encryption'),
      );
      expect(File('docs/SECURITY_HARDENING.md').existsSync(), isTrue);
      final doc = File('docs/SECURITY_HARDENING.md').readAsStringSync();
      expect(doc, contains('Encrypted local database migration plan'));
      expect(doc, contains('App Check'));
      expect(doc, contains('OTP_HMAC_SECRET'));
    });
  });
}
