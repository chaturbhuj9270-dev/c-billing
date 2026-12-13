import 'package:c_billing/core/printing/indic_pdf_table.dart';
import 'package:c_billing/core/printing/indic_pdf_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  group('IndicPdfTable.pdfSafe', () {
    test('keeps Devanagari and replaces rupee', () {
      expect(IndicPdfTable.pdfSafe('₹100'), 'Rs 100');
      expect(IndicPdfTable.pdfSafe('राहुल'), 'राहुल');
      expect(IndicPdfTable.pdfSafe('Shop युवराज'), 'Shop युवराज');
      expect(IndicPdfText.needsImage(IndicPdfTable.pdfSafe('नाव')), isTrue);
    });

    test('strips non-Latin non-Devanagari symbols for Helvetica', () {
      final safe = IndicPdfTable.pdfSafe('Hello • world');
      expect(safe.contains('•'), isFalse);
      expect(safe.contains('Hello'), isTrue);
    });
  });

  group('IndicPdfTable.warm + fromTextArray', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    tearDown(() {
      IndicPdfTextCache.debugImageHits = 0;
      IndicPdfTextCache.debugLastDisplayHeight = null;
    });

    test('table cell with Marathi customer uses Indic PNG', () async {
      const marathi = 'राहुल पाटील';
      final cache = await IndicPdfTable.warm(
        [
          ['Customer', 'Amount'],
          [marathi, '100'],
          ['Walk-in', '50'],
        ],
        headerFontSize: 8,
        cellFontSize: 7,
      );

      final table = IndicPdfTable.fromTextArray(
        cache: cache,
        data: [
          ['Customer', 'Amount'],
          [marathi, '100'],
          ['Walk-in', '50'],
        ],
        headerStyle: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
        ),
        cellStyle: const pw.TextStyle(fontSize: 7),
      );

      final doc = pw.Document();
      doc.addPage(pw.Page(build: (_) => table));
      final bytes = await doc.save();

      expect(bytes.length, greaterThan(100));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(
        IndicPdfTextCache.debugImageHits,
        greaterThan(0),
        reason: 'Marathi customer cell must render via Indic PNG',
      );
      expect(
        IndicPdfTextCache.debugLastDisplayHeight,
        IndicPdfText.displayHeightFor(7),
      );
    });

    test('English-only table still saves without Indic images', () async {
      final cache = await IndicPdfTable.warm(
        [
          ['Customer', 'Amount'],
          ['Rahul', '100'],
        ],
        headerFontSize: 8,
        cellFontSize: 7,
      );

      IndicPdfTextCache.debugImageHits = 0;
      final table = IndicPdfTable.fromTextArray(
        cache: cache,
        headers: const ['Customer', 'Amount'],
        data: const [
          ['Rahul', '100'],
        ],
      );
      final doc = pw.Document();
      doc.addPage(pw.Page(build: (_) => table));
      final bytes = await doc.save();

      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(IndicPdfTextCache.debugImageHits, 0);
    });
  });
}
