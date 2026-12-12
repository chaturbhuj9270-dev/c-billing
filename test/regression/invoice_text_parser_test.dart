import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/invoice_ocr/invoice_text_parser.dart';
import 'package:c_billing/core/services/invoice_ocr/invoice_custom_fields.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

void main() {
  group('InvoiceTextParser', () {
    test('parses header and table line items from sample invoice text', () {
      const sample = '''
ABC Pharma Distributors
Invoice No: INV-2024-089
Date: 15/03/2024
Supplier: MedSupply Pvt Ltd
Phone: 9876543210
Rack Location: Shelf-B2

Particulars | HSN | Qty | Rate | Amount
Paracetamol 500mg | 300490 | 10 | 12.50 | 125.00
Amoxicillin 250mg | 300410 | 5 | 40.00 | 200.00

Grand Total: 325.00
''';

      final parsed = InvoiceTextParser.parseWithMeta(sample);
      expect(parsed.tableFound, isTrue);
      final data = parsed.data;

      expect(data.invoiceNumber, 'INV-2024-089');
      expect(data.invoiceDate, DateTime(2024, 3, 15));
      expect(data.supplierName, 'MedSupply Pvt Ltd');
      expect(data.supplierContact, '9876543210');
      expect(data.totalAmount, 325.0);
      expect(data.items.length, greaterThanOrEqualTo(2));

      final first = data.items.first;
      expect(first.productName.toLowerCase(), contains('paracetamol'));
      expect(first.quantity, 10);
      expect(first.purchasePrice, 12.5);
      expect(first.hsnCode, '300490');

      expect(data.extraFields.keys.map((k) => k.toLowerCase()),
          contains('rack location'));
    });

    test('table header + space columns extracts qty and rate', () {
      const sample = '''
Invoice No: B-11
Date: 01-04-2025

Particulars  Qty  Rate  Amount
Vitamin C Chewable  20  8.00  160.00
''';
      final parsed = InvoiceTextParser.parseWithMeta(sample);
      expect(parsed.tableFound, isTrue);
      expect(parsed.data.items, isNotEmpty);
      final item = parsed.data.items.first;
      expect(item.productName.toLowerCase(), contains('vitamin'));
      expect(item.quantity, 20);
      expect(item.purchasePrice, 8.0);
    });

    test('without a product table returns empty items and tableFound=false', () {
      const sample = '''
Thank you for your business.
Please pay via UPI.
Contact: 9999999999
''';
      final parsed = InvoiceTextParser.parseWithMeta(sample);
      expect(parsed.tableFound, isFalse);
      expect(parsed.data.items, isEmpty);
    });

    test('electrical GST invoice dense rows (List Price / HSN / unit)', () {
      const sample = '''
Business Name
Invoice Number 0009/26-27
Invoice Date 16-10-2026
Bill To
Plot No 43, ADR-Centric, Near Green Park, Delhi

S. No. Item Description HSN Qty Unit MRP List Price Disc % Tax % Amount (₹)
1 FR PVC Copper Wire 1.5 sq mm (90 m), Red 854449 10.00 Coil 1850.00 1450.00 5.00 18.00 16254.50
2 MCB 32A Single Pole 853620 6.00 Pcs. 320.00 240.00 0.00 18.00 1699.20
3 LED Bulb 9W, Cool Day Light 853952 40.00 Pcs. 120.00 85.00 0.00 5.00 3570.00
4 Ceiling Fan 1200 mm (Sr. No. CF2610A1, A2) 841451 2.00 Pcs. 3999.00 3200.00 0.00 18.00 7552.00
5
6
7
Total 29,076.00
Amount in words: Rupees Twenty Nine Thousand Seventy Six Only
Tax Summary (HSN wise)
HSN/SAC Tax % Taxable Amount IGST Total
854449 18.00 13775.00 2479.50 2479.50
''';

      final parsed = InvoiceTextParser.parseWithMeta(sample);
      expect(parsed.tableFound, isTrue);
      final data = parsed.data;
      expect(data.invoiceNumber, '0009/26-27');
      expect(data.items.length, 4);

      final wire = data.items[0];
      expect(wire.productName.toLowerCase(), contains('fr pvc'));
      expect(wire.productName.toLowerCase(), contains('1.5'));
      expect(wire.hsnCode, '854449');
      expect(wire.quantity, 10);
      expect(wire.unit?.toLowerCase(), 'coil');
      expect(wire.purchasePrice, 1450.0); // List Price, not MRP
      expect(wire.salesPrice, 1850.0); // MRP
      expect(wire.cgstPercent, 9.0);
      expect(wire.sgstPercent, 9.0);

      expect(data.items[1].productName.toLowerCase(), contains('mcb'));
      expect(data.items[2].quantity, 40);
      expect(data.items[3].hsnCode, '841451');

      // Tax summary rows must not become products
      expect(
        data.items.any((i) => i.productName.toLowerCase().contains('taxable')),
        isFalse,
      );
      expect(data.totalAmount, 29076.0);
    });

    test('stops before tax summary and ignores empty serial rows', () {
      const sample = '''
Particulars HSN Qty Rate Amount
Widget A 123456 2 10 20
5
6
Tax Summary (HSN wise)
123456 18.00 20.00 3.60 3.60
''';
      final data = InvoiceTextParser.parse(sample);
      expect(data.items.length, 1);
      expect(data.items.first.productName.toLowerCase(), contains('widget'));
    });

    test('mergePages concatenates items and keeps first header', () {
      final page1 = InvoiceTextParser.parse('''
Invoice No: M-1
Date: 10/10/2024
Particulars  Qty  Rate  Amount
Alpha Tab  2  10  20
''');
      final page2 = InvoiceTextParser.parse('''
Particulars  Qty  Rate  Amount
Beta Syrup  3  15  45
''');
      final merged = InvoiceTextParser.mergePages([page1, page2]);
      expect(merged.invoiceNumber, 'M-1');
      expect(merged.items.length, greaterThanOrEqualTo(2));
      expect(
        merged.items.map((e) => e.productName.toLowerCase()).join(' '),
        contains('alpha'),
      );
      expect(
        merged.items.map((e) => e.productName.toLowerCase()).join(' '),
        contains('beta'),
      );
    });

    test('slugifyFieldKey produces stable custom field ids', () {
      expect(InvoiceTextParser.slugifyFieldKey('Rack Location'), 'rack_location');
      expect(InvoiceTextParser.slugifyFieldKey('  Colour! '), 'colour');
      expect(InvoiceTextParser.slugifyFieldKey('12 Size'), 'f_12_size');
    });
  });

  group('InvoiceCustomFields mapping', () {
    test('encodeCustomFieldsJson uses column id keys (report scheme)', () {
      final json = InvoiceCustomFields.encodeCustomFieldsJson({
        'rack_location': 'Shelf-B2',
        'colour': 'Blue',
      });
      expect(json, contains('rack_location'));
      expect(json, contains('Shelf-B2'));
      expect(
        BillReportCustomFields.columnIdFor('rack_location'),
        'custom_rack_location',
      );
      expect(BillReportCustomFields.isCustomColumnId('custom_rack_location'),
          isTrue);
    });
  });
}
