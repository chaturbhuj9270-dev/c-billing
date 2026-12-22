import 'dart:io';

import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('typed text and placeholders use distinct theme colors', () {
    expect(AppTheme.darkTextPrimary, isNot(AppTheme.darkTextSecondary));
    expect(AppTheme.darkTextPrimary, isNot(AppTheme.darkTextMuted));
    expect(AppTheme.lightText, isNot(AppTheme.grey600));
    expect(AppTheme.darkAction, isNot(AppTheme.darkTextPrimary));
  });

  test('shop and profile placeholders exist in all three languages', () {
    expect(EnglishLocalization.enterBankName, isNotEmpty);
    expect(EnglishLocalization.enterAccountNumber, isNotEmpty);
    expect(EnglishLocalization.enterIfscCode, isNotEmpty);
    expect(EnglishLocalization.enterAccountHolderName, isNotEmpty);
    expect(EnglishLocalization.enterFullName, isNotEmpty);
    expect(HindiLocalization.enterBankName, isNotEmpty);
    expect(HindiLocalization.enterAccountHolderName, isNotEmpty);
    expect(MarathiLocalization.enterBankName, isNotEmpty);
    expect(MarathiLocalization.enterAccountHolderName, isNotEmpty);
    expect(HindiLocalization.enterInvoiceTerms, isNotEmpty);
    expect(MarathiLocalization.enterInvoiceTerms, isNotEmpty);
  });

  test('profile and shop fields keep contrast-safe styles', () {
    final profile = File(
      'lib/features/dashboard/presentation/pages/profile_page.dart',
    ).readAsStringSync();
    final shop = File(
      'lib/features/shop/presentation/pages/shop_details_page.dart',
    ).readAsStringSync();
    final filter = File(
      'lib/features/inventory_management/presentation/widgets/product_filter_widget.dart',
    ).readAsStringSync();
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();

    expect(profile.contains('AppColors.fieldText(context)'), isTrue);
    expect(profile.contains('AppColors.fieldHint(context)'), isTrue);
    expect(profile.contains('color: AppTheme.grey900'), isFalse);
    expect(shop.contains('hint: _localizations.enterBankName'), isTrue);
    expect(shop.contains('AppColors.fieldText(context)'), isTrue);
    expect(filter.contains('color: AppColors.action(context)'), isTrue);
    expect(theme.contains('static Color fieldHint(BuildContext context)'), isTrue);
    expect(theme.contains('static ColorScheme pickerScheme(BuildContext context)'), isTrue);
  });

  test('report column labels stay readable on the dark theme', () {
    for (final path in [
      'lib/features/inventory_management/presentation/pages/stock_report_settings_page.dart',
      'lib/features/inventory_management/presentation/pages/purchase_report_settings_page.dart',
      'lib/features/billing/presentation/pages/bill_report_settings_page.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source.contains('AppTheme.black87'), isFalse, reason: path);
      expect(source.contains('AppColors.primaryText(context)'), isTrue, reason: path);
      expect(source.contains('AppColors.secondaryText(context)'), isTrue, reason: path);
    }
  });
}
