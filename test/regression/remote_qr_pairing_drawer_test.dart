import 'dart:io';

import 'package:c_billing/core/config/app_store_config.dart';
import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pairing help copy exists in English, Hindi, and Marathi', () {
    expect(
      EnglishLocalization.remoteQrHelpMessage,
      'Download CB-Agent from Play Store and scan this QR in the app.',
    );
    expect(HindiLocalization.remoteQrHelpMessage, isNotEmpty);
    expect(MarathiLocalization.remoteQrHelpMessage, isNotEmpty);
    expect(EnglishLocalization.remoteQrShowPairingQr, isNotEmpty);
    expect(HindiLocalization.remoteQrShowPairingQr, isNotEmpty);
    expect(MarathiLocalization.remoteQrShowPairingQr, isNotEmpty);
    expect(EnglishLocalization.remoteQrPairTitle, isNotEmpty);
  });

  test('CB-Agent Play Store identity stays the companion package', () {
    expect(AppStoreConfig.qrAgentAppName, 'CB-Agent');
    expect(AppStoreConfig.qrAgentAndroidApplicationId, 'com.cbilling.qrdisplay');
    expect(
      AppStoreConfig.qrAgentPlayStoreUrl,
      'https://play.google.com/store/apps/details?id=com.cbilling.qrdisplay',
    );
    expect(AppStoreConfig.androidApplicationId, 'com.cbilling.app');
  });

  test('enabling Remote QR opens the pairing drawer and help stays display-only', () {
    final settings = File(
      'lib/features/billing/presentation/pages/bill_settings_page.dart',
    ).readAsStringSync();
    expect(settings.contains('showRemoteQrPairingSheet'), isTrue);
    expect(settings.contains('_openPairingDrawer'), isTrue);
    expect(settings.contains('setRemoteQrEnabled'), isTrue);
    expect(settings.contains('BarcodeWidget'), isFalse);
    expect(settings.contains('Icons.help_outline_rounded'), isTrue);
    expect(settings.contains('CustomerTransactionOfflineController'), isFalse);

    final sheet = File(
      'lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart',
    ).readAsStringSync();
    expect(sheet.contains('showAppBottomSheet'), isTrue);
    expect(sheet.contains('BarcodeWidget'), isTrue);
    expect(sheet.contains('Icons.help_outline_rounded'), isTrue);
    expect(sheet.contains('remoteQrHelpMessage'), isTrue);
    expect(sheet.contains('qrAgentPlayStoreUrl'), isTrue);
    expect(sheet.contains('CustomerTransactionOfflineController'), isFalse);
    expect(sheet.contains('addPaymentTransaction'), isFalse);
    expect(sheet.contains('billAmountToPay'), isFalse);
  });
}
