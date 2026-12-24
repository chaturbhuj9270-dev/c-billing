// Every sale of the period is in the GST report, and the CA tables add up.
// Features: gst-module, gst-tally-report.
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/gst/data/services/gst_tally_csv_builder.dart';
import 'package:c_billing/features/gst/data/services/gst_tally_data_loader.dart';
import 'package:c_billing/features/gst/data/services/gst_tally_pdf_builder.dart';
import 'package:c_billing/features/gst/domain/gst_ca_workings.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';
import 'package:c_billing/features/gst/presentation/pages/gst_module_page.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _period = GstPeriod.fromPreset(
  GstPeriodPreset.custom,
  customStart: DateTime(2026, 12, 1),
  customEnd: DateTime(2026, 12, 31),
);

BillItem _item(String name, double amount, double rate, {String? hsn}) =>
    BillItem(
      id: name,
      billId: 'b',
      productId: name,
      productName: name,
      sellingPrice: amount,
      quantity: 1,
      subtotal: amount,
      cgstPercent: rate / 2,
      sgstPercent: rate / 2,
      hsnCode: hsn,
      unit: 'pcs',
    );

Bill _bill(
  String no,
  int day,
  List<BillItem> items, {
  bool gst = false,
  String? gstin,
  double charges = 0,
}) {
  final total = items.fold(0.0, (t, i) => t + i.subtotal);
  final half = gst
      ? items.fold(0.0, (t, i) => t + i.subtotal * i.cgstPercent / 100)
      : 0.0;
  final date = DateTime(2026, 12, day, 11);
  return Bill(
    id: no,
    customerName: 'Customer $no',
    items: items,
    totalQuantity: items.length.toDouble(),
    totalAmount: total,
    finalAmount: total + half * 2 + charges,
    billDate: date,
    createdAt: date,
    updatedAt: date,
    isGstApplied: gst,
    cgstPercent: gst ? half / total * 100 : 0,
    sgstPercent: gst ? half / total * 100 : 0,
    cgstAmount: half,
    sgstAmount: half,
    totalTaxAmount: half * 2,
    customerGstin: gstin,
  );
}

/// The reported shop: Rs. 11,450 of sales, none of them with GST.
final _withoutGst = [
  _bill('INV-1', 3, [_item('Soap', 5000, 18, hsn: '3401')]),
  _bill('INV-2', 9, [_item('Rice', 6450, 5)]),
];
final _withGst = [
  _bill(
    'INV-3',
    2,
    [_item('Soap', 10000, 18, hsn: '3401')],
    gst: true,
    gstin: '27AAPFU0939F1ZV',
  ),
  _bill(
    'INV-4',
    5,
    [_item('Soap', 1000, 18, hsn: '3401'), _item('Oil', 1000, 5)],
    gst: true,
    charges: 50,
  ),
];

GstTallyReport _report(
  List<Bill> bills, {
  List<GstTallyPurchaseLine> purchases = const [],
  bool composition = false,
}) {
  final lines = [for (final b in bills) GstTallyDataLoader.saleLine(b).line!];
  return GstTallyReportEngine.build(
    from: _period.start,
    to: _period.end,
    shopName: 'Shree Traders',
    shopGstin: '27AAPFU0939F1ZV',
    registrationType: composition
        ? GstRegistrationType.composition
        : GstRegistrationType.regular,
    sales: [
      for (final l in lines)
        if (l.gstCharged || composition) l,
    ],
    nonGstSales: [
      for (final l in lines)
        if (!l.gstCharged && !composition) l,
    ],
    purchases: purchases,
    expenses: const [],
    salaries: const [],
  );
}

GstSummaryReport _summary(List<Bill> bills) => GstSummaryEngine.build(
  period: _period,
  shopName: 'Shree Traders',
  shopGstin: '27AAPFU0939F1ZV',
  purchases: const [],
  sales: [
    for (final b in bills)
      GstSaleInput(
        id: b.id,
        invoiceNumber: b.billNumber,
        billDate: b.billDate,
        customerName: b.customerName!,
        customerGstin: b.customerGstin,
        isGstApplied: b.isGstApplied,
        isTaxInclusive: b.isTaxInclusive,
        isInterstate: b.isInterstate,
        totalAmount: b.totalAmount,
        finalAmount: b.finalAmount,
        cgstPercent: b.cgstPercent,
        sgstPercent: b.sgstPercent,
        cgstAmount: b.cgstAmount,
        sgstAmount: b.sgstAmount,
        totalTaxAmount: b.totalTaxAmount,
        items: const [],
      ),
  ],
);

GstReportTable _table(GstTallyReport r, String title) => GstCaWorkings.tables(
  r,
  rate: GstTallyPdfBuilder.formatRate,
).firstWhere((t) => t.title == title);

void main() {
  group('sales without GST', () {
    test('are listed and make up the period total', () {
      final r = _report(_withoutGst);
      expect(r.hasActivity, isTrue);
      expect(r.totalSalesPaise, 1145000);
      final csv = GstTallyCsvBuilder.build(r);
      final register = csv.substring(csv.indexOf('A. Sales register'));
      expect(csv.contains('No sales in this period.'), isFalse);
      expect(register.contains('Customer INV-1'), isTrue);
      expect(register.contains('Customer INV-2'), isTrue);
      expect(register.contains('No GST'), isTrue);
      expect(csv.contains('"11,450.00"'), isTrue);
    });

    test('never change the tax, and are pointed out before filing', () {
      final only = _report(_withGst);
      final both = _report([..._withGst, ..._withoutGst]);
      expect(both.outputTax.totalGstPaise, only.outputTax.totalGstPaise);
      expect(both.netPayable.totalGstPaise, only.netPayable.totalGstPaise);
      expect(both.netProfitPaise, only.netProfitPaise + 1145000);
      String points(GstTallyReport r) => GstCaWorkings.points(
        r,
        money: GstTallyPdfBuilder.formatPaise,
      ).join('\n');
      expect(points(both), contains('2 sale bill(s) worth 11,450.00'));
      expect(points(only), isNot(contains('without GST')));
      expect(
        _summary(_withoutGst).auditIssues.map((i) => i.code),
        contains('SALES_WITHOUT_GST'),
      );
    });

    test('PDF builds with and without GST bills', () async {
      for (final bills in [_withoutGst, _withGst]) {
        expect(await GstTallyPdfBuilder.build(_report(bills)), isNotEmpty);
      }
    });
  });

  group('CA workings', () {
    final r = _report([..._withGst, ..._withoutGst]);

    test('sales check ends on the total of the bills', () {
      final rows = _table(r, GstCaWorkings.checkTitle).rows;
      final billed = [
        ..._withGst,
        ..._withoutGst,
      ].fold(0.0, (t, b) => t + b.finalAmount);
      expect(rows.last.last, (billed * 100).round());
      expect(rows.last.last, r.totalSalesPaise);
    });

    test('a bill with two rates is split to the right rates', () {
      final rows = _table(r, GstCaWorkings.rateTitle).rows;
      expect(rows[0], ['5%', 100000, 2500, 2500, 0, 5000]);
      expect(rows[1], ['18%', 1100000, 99000, 99000, 0, 198000]);
      expect(rows.last[5], r.outputTax.totalGstPaise);
    });

    test('GSTR-1, HSN and GSTR-3B agree with the tax of the report', () {
      final b2b = _table(r, GstCaWorkings.gstr1Title).rows;
      expect(b2b.first.sublist(2), ['1', 1000000, 90000, 90000, 0]);
      expect(b2b[2].sublist(2), ['1', 200000, 11500, 11500, 0]);
      final hsn = _table(r, GstCaWorkings.hsnTitle).rows;
      expect(hsn.last.sublist(4), [1200000, 101500, 101500, 0]);
      final cash = _table(r, GstCaWorkings.gstr3bTitle).rows.last;
      expect(cash.sublist(3), [
        r.netPayable.cgstPaise,
        r.netPayable.sgstPaise,
        r.netPayable.igstPaise,
      ]);
    });

    test('composition dealer gets the CMP-08 tax', () {
      final c = _report(_withoutGst, composition: true);
      expect(c.outputTax.totalGstPaise, 0);
      expect(_table(c, GstCaWorkings.compositionTitle).rows.last.last, 11450);
    });
  });

  test('goods returned to a supplier give the credit back', () {
    final day = DateTime(2026, 12, 2);
    final p = PurchaseEntity(
      productId: 'soap',
      productName: 'Soap',
      supplierName: 'ABC',
      unit: 'pcs',
      quantity: 10,
      purchasePrice: 100,
      salesPrice: 150,
      totalAmount: 1180,
      createdAt: day,
      updatedAt: day,
      isGstApplied: true,
      taxableValue: 1000,
      cgstPercent: 9,
      sgstPercent: 9,
      cgstAmount: 90,
      sgstAmount: 90,
      totalTaxAmount: 180,
    );
    final back = GstTallyDataLoader.purchaseReturnLines(
      [p],
      [
        GstPurchaseReturnInput(
          id: 'R1',
          returnDate: DateTime(2026, 12, 8),
          productId: 'soap',
          productName: 'Soap',
          supplierName: 'ABC',
          quantity: 5,
          amount: 590,
        ),
      ],
    );
    expect(back.unmatched, 0);
    final r = _report(
      _withGst,
      purchases: [GstTallyDataLoader.purchaseLine(p), ...back.lines],
    );
    expect(r.totalItc.totalGstPaise, 9000);
  });

  test('filing dates', () {
    expect(_period.gstr1DueDate, DateTime(2027, 1, 11));
    expect(_period.gstr3bDueDate, DateTime(2027, 1, 20));
    expect(_period.cmp08DueDate, DateTime(2027, 1, 18));
  });

  group('My GST screen', () {
    Future<void> open(WidgetTester tester, List<Bill> bills) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightFor(BrandAccent.green),
          home: GstModulePage(
            loadReports: (_) async => (_summary(bills), _report(bills)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final language in ['English', 'Hindi', 'Marathi']) {
      testWidgets('explains bills without GST and opens them ($language)', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        await LanguageService.instance.setLanguage(language);
        addTearDown(() => LanguageService.instance.setLanguage('English'));
        await open(tester, _withoutGst);
        expect(find.textContaining('₹11,450'), findsWidgets);
        await tester.tap(
          find.byKey(const ValueKey('gst_see_bills_without_gst')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Customer INV-1'), findsOneWidget);
        expect(find.textContaining('Customer INV-2'), findsOneWidget);
      });
    }

    testWidgets('shows tax to pay by head, no note when all bills have GST', (
      tester,
    ) async {
      await open(tester, _withGst);
      expect(find.text('₹2,030'), findsWidgets);
      expect(find.text('₹1,015'), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('gst_see_bills_without_gst')),
        findsNothing,
      );
    });
  });
}
