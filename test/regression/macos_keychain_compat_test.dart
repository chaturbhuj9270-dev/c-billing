import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('macOS keychain hook covers the C-BILLINGS app, not only c_billing', () {
    final source = File('macos/Runner/KeychainCompat.c').readAsStringSync();
    expect(source.contains('C-BILLINGS.app/'), isTrue);
    expect(source.contains('DYLD_INTERPOSE(cbilling_SecItemAdd, SecItemAdd)'), isTrue);
    expect(source.contains('kSecUseDataProtectionKeychain'), isTrue);
    expect(
      source.contains('strstr(name, "c_billing") == NULL'),
      isFalse,
      reason: 'The release binary is C-BILLINGS, so a c_billing-only filter skips the keychain hook.',
    );
  });
}
