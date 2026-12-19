import 'dart:io';

import 'package:c_billing/core/config/app_store_config.dart';
import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('user-facing app name is C-BILLINGS in every language', () {
    expect(AppStoreConfig.appName, 'C-BILLINGS');
    expect(EnglishLocalization.appName, 'C-BILLINGS');
    expect(HindiLocalization.appName, 'C-BILLINGS');
    expect(MarathiLocalization.appName, 'C-BILLINGS');
  });

  test('package id and support contacts stay unchanged after the rename', () {
    expect(AppStoreConfig.androidApplicationId, 'com.cbilling.app');
    expect(AppStoreConfig.supportEmail, 'supports.cbilling@gmail.com');
    expect(AppStoreConfig.supportPhone, '9096105796');
    expect(AppStoreConfig.webSiteBaseUrl, 'https://cbilling.web.app');
  });

  test('Android launcher label is C-BILLINGS', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:label="C-BILLINGS"'));
    expect(manifest, isNot(contains('android:label="C-Billing"')));
    expect(manifest, contains('billing_fileprovider'));
  });
}
