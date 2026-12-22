import 'dart:io';

import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('options menu copy exists in English, Hindi, and Marathi', () {
    expect(EnglishLocalization.options, 'Options');
    expect(EnglishLocalization.expandAction, 'Expand');
    expect(EnglishLocalization.downloadAction, 'Download');
    expect(HindiLocalization.expandAction, isNotEmpty);
    expect(HindiLocalization.downloadAction, isNotEmpty);
    expect(MarathiLocalization.expandAction, isNotEmpty);
    expect(MarathiLocalization.downloadAction, isNotEmpty);
  });

  test('three-dot options open a drawer with the same actions', () {
    final menu = File('lib/common_widgets/action_menu.dart').readAsStringSync();
    expect(menu.contains('showAppFormSheet'), isTrue);
    expect(menu.contains('AppFormSheetScaffold'), isTrue);
    expect(menu.contains('onExpandTap'), isTrue);
    expect(menu.contains('onDownloadTap'), isTrue);
    expect(menu.contains('onSettingsTap'), isTrue);
    expect(menu.contains('onReportSettingsTap'), isTrue);
    expect(menu.contains('onLanguageTap'), isTrue);
    expect(menu.contains('PopupMenuButton'), isFalse);
    expect(menu.contains('CustomerTransactionOfflineController'), isFalse);

    final dashboard = File(
      'lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart',
    ).readAsStringSync();
    expect(dashboard.contains('ActionMenu('), isTrue);
    expect(dashboard.contains('PurchaseScreenActions.download()'), isTrue);
    expect(dashboard.contains('const PurchaseSettingsPage()'), isTrue);
    expect(dashboard.contains('const PurchaseReportSettingsPage()'), isTrue);
    expect(dashboard.contains('onLanguageTap: _showLanguageDialog'), isTrue);
  });
}
