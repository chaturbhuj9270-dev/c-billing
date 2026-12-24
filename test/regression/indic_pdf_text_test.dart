import 'dart:convert';

import 'package:c_billing/core/printing/indic_pdf_text.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/print_bill_labels.dart';
import 'package:c_billing/core/printing/services/customer_due_resolver.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/features/reports/data/services/unified_report_export_service.dart';
import 'package:c_billing/features/reports/domain/models/unified_report_kind.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('IndicPdfText', () {
    test('detects Devanagari from Gboard Marathi / Hindi', () {
      expect(IndicPdfText.needsImage('Rahul'), isFalse);
      expect(IndicPdfText.needsImage('राहुल'), isTrue);
      expect(IndicPdfText.needsImage('Shop युवराज'), isTrue);
      expect(IndicPdfText.needsImage('Rs 100'), isFalse);
    });

    test('unified PDF safe keeps Devanagari instead of stripping it', () {
      expect(IndicPdfText.needsImage('नाव'), isTrue);
    });

    test('displayHeightFor matches style fontSize × line height', () {
      expect(IndicPdfText.displayHeightFor(8), 8 * 1.25);
      expect(IndicPdfText.displayHeightFor(8, height: 1.2), 8 * 1.2);
      expect(IndicPdfText.displayHeightFor(11), closeTo(13.75, 0.001));
    });

    test('cacheKey differs by fontSize and weight', () {
      final a = IndicPdfText.cacheKey('राहुल', 8, FontWeight.w400);
      final b = IndicPdfText.cacheKey('राहुल', 11, FontWeight.w400);
      final c = IndicPdfText.cacheKey('राहुल', 8, FontWeight.w700);
      expect(a, isNot(equals(b)));
      expect(a, isNot(equals(c)));
    });
  });

  group('IndicPdfTextCache sizing', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    tearDown(() {
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    test('text() caps image height to style.fontSize line height', () async {
      final cache = IndicPdfTextCache();
      await cache.warm(const ['महेश शिंदे'], fontSize: 8);

      cache.text(
        'महेश शिंदे',
        style: const pw.TextStyle(fontSize: 8),
      );

      expect(IndicPdfTextCache.debugImageHits, 1);
      expect(
        IndicPdfTextCache.debugLastDisplayHeight,
        IndicPdfText.displayHeightFor(8),
      );
    });

    test('warm at multiple sizes keeps distinct keys', () async {
      final cache = IndicPdfTextCache();
      await cache.warm(
        const ['राहुल'],
        fontSizes: const [8, 11],
        fontWeights: const [FontWeight.w400],
      );

      cache.text('राहुल', style: const pw.TextStyle(fontSize: 8));
      expect(
        IndicPdfTextCache.debugLastDisplayHeight,
        IndicPdfText.displayHeightFor(8),
      );

      cache.text('राहुल', style: const pw.TextStyle(fontSize: 11));
      expect(
        IndicPdfTextCache.debugLastDisplayHeight,
        IndicPdfText.displayHeightFor(11),
      );
    });
  });

  group('PrintBillLabels', () {
    test('English labels match prior hard-coded PDF copy', () {
      final en = PrintBillLabels.forLanguage('English');
      expect(en.customerColon, 'Customer:');
      expect(en.mobileColon, 'Mobile:');
      expect(en.dateColon, 'Date:');
      expect(en.item, 'ITEM');
      expect(en.qty, 'QTY');
      expect(en.rate, 'RATE');
      expect(en.amt, 'AMT');
      expect(en.subtotal, 'Subtotal');
      expect(en.grandTotal, 'GRAND TOTAL');
      expect(en.paid, 'PAID');
      expect(en.bankDetails, 'Bank Details');
      expect(en.termsAndConditions, 'Terms & Conditions:');
      expect(en.thankYou, '*** THANK YOU ***');
      expect(en.pleaseVisitAgain, 'Please Visit Again!');
      expect(en.scanToPay, 'Scan to Pay');
      expect(en.propPrefix, 'Prop: ');
      expect(en.gstinColon, 'GSTIN: ');
    });

    test('Marathi labels differ from English for key chrome', () {
      final en = PrintBillLabels.forLanguage('English');
      final mr = PrintBillLabels.forLanguage('Marathi');
      expect(mr.customerColon, isNot(equals(en.customerColon)));
      expect(mr.mobileColon, isNot(equals(en.mobileColon)));
      expect(mr.grandTotal, isNot(equals(en.grandTotal)));
      expect(mr.thankYou, isNot(equals(en.thankYou)));
      expect(IndicPdfText.needsImage(mr.customerColon), isTrue);
      expect(IndicPdfText.needsImage(mr.grandTotal), isTrue);
    });

    test('current() follows LanguageService', () async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.instance.setLanguage('Marathi');
      expect(
        PrintBillLabels.current().customerColon,
        PrintBillLabels.forLanguage('Marathi').customerColon,
      );
      await LanguageService.instance.setLanguage('English');
      expect(
        PrintBillLabels.current().customerColon,
        'Customer:',
      );
    });
  });

  group('UnifiedReportExportService Marathi', () {
    test('CSV keeps Marathi characters with UTF-8 BOM', () async {
      final result = await UnifiedReportExportService.instance.export(
        table: UnifiedReportTable(
          title: 'Sales',
          filterDescription: 'Test',
          headers: const ['Customer', 'Amount'],
          rows: const [
            ['राहुल पाटील', '100'],
          ],
          summaryLine: 'Total 100',
        ),
        format: UnifiedExportFormat.excel,
      );
      final text = utf8.decode(result.bytes);
      expect(text.contains('राहुल पाटील'), isTrue);
      expect(result.fileName.endsWith('.csv'), isTrue);
    });

    test('PDF builds when Marathi customer names are present', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final result = await UnifiedReportExportService.instance.export(
        table: UnifiedReportTable(
          title: 'Sales',
          filterDescription: 'Test',
          headers: const ['Customer', 'Amount'],
          rows: const [
            ['राहुल पाटील', '100'],
            ['Walk-in', '50'],
          ],
        ),
        format: UnifiedExportFormat.pdf,
      );
      expect(result.bytes.length, greaterThan(100));
      expect(String.fromCharCodes(result.bytes.take(4)), '%PDF');
    });
  });

  group('PdfBillService Marathi (deferred save)', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'bill_type': 'pos',
        'bill_show_customer_details': true,
        'bill_generate_via_contact': false,
      });
      CustomerDueResolver.debugLookup = (_) async => null;
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    tearDown(() {
      CustomerDueResolver.debugLookup = null;
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    test('POS bill PDF embeds PNG for Gboard Marathi customer name', () async {
      const marathiName = 'राहुल पाटील';
      final shop = Shop(
        id: 't',
        shopName: 'Test Shop',
        address: 'Nagar',
        phone: '9999999999',
      );
      final bill = PrintBillData(
        billNumber: 'BILL-MR-1',
        dateTime: DateTime(2026, 12, 11, 11, 1),
        customerName: marathiName,
        items: const [
          PrintBillItem(
            name: 'rediator',
            quantity: 1,
            rate: 5000,
            amount: 5000,
          ),
        ],
        subtotal: 5000,
        grandTotal: 5000,
        formatOverride: 'pos',
      );

      final doc = await PdfBillService().generateBillPdf(
        billData: bill,
        shopDetails: shop,
      );
      // Page build runs here — cache must still be wired (not cleared in finally).
      final bytes = await doc.save();

      expect(bytes.length, greaterThan(100));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(
        IndicPdfTextCache.debugImageHits,
        greaterThan(0),
        reason: 'Marathi customer must render via Indic PNG at save()-time build',
      );
      // Customer row uses the receipt body size (8.6) × 1.25.
      expect(
        IndicPdfTextCache.debugLastDisplayHeight,
        IndicPdfText.displayHeightFor(8.6),
        reason: 'POS customer Indic PNG must be height-capped to its text line',
      );
    });

    test('Normal A4 Marathi bill with bank A/C name saves (no Flex overflow)',
        () async {
      SharedPreferences.setMockInitialValues({
        'bill_type': 'normal',
        'bill_show_customer_details': true,
      });
      await LanguageService.instance.setLanguage('Marathi');

      final shop = Shop(
        id: 't',
        shopName: 'युवराज हार्डवेयर',
        address: 'नगर',
        phone: '9999999999',
        accountHolderName: 'श्री शुभम टिळेकर',
        bankName: 'Bank of Maharashtra',
        accountNumber: '25008673995',
        ifscCode: 'MHB0014670',
      );
      final bill = PrintBillData(
        billNumber: 'BILL-MR-NORMAL',
        dateTime: DateTime(2026, 12, 11),
        customerName: 'महेश शिंदे',
        items: const [
          PrintBillItem(
            name: 'rediator',
            quantity: 1,
            rate: 5000,
            amount: 5000,
          ),
        ],
        subtotal: 5000,
        grandTotal: 5000,
        formatOverride: 'normal',
      );

      final bytes = await (await PdfBillService().generateNormalBillPdf(
        billData: bill,
        shopDetails: shop,
      ))
          .save();

      expect(bytes.length, greaterThan(100));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
