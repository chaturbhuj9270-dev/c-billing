import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const locFiles = [
    'lib/core/localization/english.dart',
    'lib/core/localization/hindi.dart',
    'lib/core/localization/marathi.dart',
  ];

  const keys = [
    'gstCustom',
    'gstSales',
    'gstPurchases',
    'gstProfitTitle',
    'gstPurchaseCost',
    'gstExpenseCost',
    'gstSalaryCost',
    'gstNetProfit',
    'gstExplainOweNothing',
    'gstExplainCovered',
    'gstExplainPayCash',
    'gstChecksReadyHint',
    'gstCentralGst',
    'gstNoB2b',
    'gstOpenShopDetails',
    'gstIssuesToReview',
    'gstExportPdfTitle',
    'gstExportPdfSubtitle',
    'gstLoadFailed',
    'gstExportFailed',
  ];

  test('GST UI copy keys exist in english, hindi and marathi', () {
    for (final path in locFiles) {
      final src = File(path).readAsStringSync();
      for (final key in keys) {
        expect(src.contains(key), isTrue, reason: '$path missing $key');
      }
    }
    final getters = File(
      'lib/core/localization/app_localizations.dart',
    ).readAsStringSync();
    for (final key in keys) {
      expect(
        getters.contains('String get $key'),
        isTrue,
        reason: 'getter $key',
      );
    }
  });

  test('GST home, tax details, fix-issues and export keep UI anchors', () {
    final home = File(
      'lib/features/gst/presentation/pages/gst_module_page.dart',
    ).readAsStringSync();
    expect(
      home.contains('GstHomeFigures.resolve(report, _tallyReport)'),
      isTrue,
    );
    expect(home.contains('_canExport'), isTrue);
    expect(home.contains('_loadSeq'), isTrue);
    expect(home.contains('LiveRefreshMixin'), isTrue);
    expect(home.contains('loc.gstCustom'), isTrue);
    expect(home.contains('loc.gstProfitTitle'), isTrue);
    expect(home.contains('_profitTile('), isTrue);
    expect(
      home.contains('formatInrFromPaise(tally.purchaseCostPaise)'),
      isTrue,
    );
    expect(home.contains('formatInrFromPaise(tally.netProfitPaise)'), isTrue);
    expect(home.contains('GstPeriodPreset.lastMonth'), isTrue);
    expect(home.contains('CustomerTransactionOfflineController'), isFalse);
    expect(home.contains('Color(0xFF8B5E3C)'), isFalse);

    final tax = File(
      'lib/features/gst/presentation/pages/gst_tax_details_page.dart',
    ).readAsStringSync();
    expect(tax.contains("badge: r.isTaxInclusive ? 'INCL' : 'EXCL'"), isTrue);
    expect(tax.contains('loc.gstNoB2b'), isTrue);
    expect(tax.contains('loc.gstYouCollected'), isTrue);
    expect(tax.contains('AppHorizontalChipStrip'), isTrue);
    expect(tax.contains('report.outputTotals.cgst'), isTrue);
    expect(tax.contains('report.netPayable.totalPayable'), isTrue);

    final fix = File(
      'lib/features/gst/presentation/pages/gst_fix_issues_page.dart',
    ).readAsStringSync();
    expect(fix.contains('loc.gstOpenShopDetails'), isTrue);
    expect(fix.contains('loc.gstIssuesToReview'), isTrue);
    expect(fix.contains('0 of \$total done'), isFalse);
    expect(fix.contains('WebShell.shop'), isTrue);
    expect(fix.contains('ShopDetailsPage()'), isTrue);

    final export = File(
      'lib/features/gst/presentation/gst_export_actions.dart',
    ).readAsStringSync();
    expect(export.contains('loc.gstExportPdfTitle'), isTrue);
    expect(
      export.contains('GstExportService.buildTallyShopSummaryPdf('),
      isTrue,
    );
    expect(export.contains('ReportGenerationProgress.show'), isTrue);
    expect(export.contains('GstExportFormat.tallyXml'), isTrue);
    expect(export.contains('GstExportFormat.gstr1Json'), isTrue);
  });
}
