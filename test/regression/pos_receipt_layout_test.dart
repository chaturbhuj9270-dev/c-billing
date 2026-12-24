// POS receipt layout (PDF + Bluetooth). Print only: every amount comes from the
// stored bill. Features: print-formats, nested-pack-hierarchy.
import 'dart:convert';
import 'dart:io';

import 'package:c_billing/core/printing/formatters/esc_pos_bill_formatter.dart';
import 'package:c_billing/core/printing/indic_pdf_text.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/models/printer_models.dart';
import 'package:c_billing/core/printing/receipt_font.dart';
import 'package:c_billing/core/printing/receipt_item_details.dart';
import 'package:c_billing/core/printing/receipt_text_layout.dart';
import 'package:c_billing/core/printing/services/customer_due_resolver.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _shop = Shop(
  id: 't',
  shopName: 'Shreedatta Medical',
  ownerName: 'Test Owner',
  address: 'Nagar–Sambhajinagar Road, Newasa Phata',
  phone: '9999999999',
  gstNumber: '27ABCDE1234F1Z5',
  drugLicenceNo: 'MH-123',
  isPharmacy: true,
  upiId: 'shop@upi',
  bankName: 'Bank of Maharashtra',
  accountHolderName: 'Test Holder',
  accountNumber: '1234567890',
  ifscCode: 'MAHB0000001',
  termsAndConditions: '1. औषधे 8 दिवसांच्या आत परत 2. No refund on opened packs',
);

final _tossex = PrintBillItem(
  name: 'TOSSEX DMR',
  companyName: 'Maker',
  hsnCode: '3004',
  quantity: 1,
  rate: 210,
  amount: 210,
  unit: 'Bottle',
  sellUnit: 'Bottle',
  cgstPercent: 2.5,
  sgstPercent: 2.5,
  batchNumber: 'B12',
  expiryDate: DateTime(2028, 3),
  mrp: 220,
);

PrintBillData _bill({
  List<PrintBillItem>? items,
  double paid = 150,
  double pending = 60,
  double? totalDue = 60,
}) => PrintBillData(
  billNumber: 'BILL-20261224-8',
  dateTime: DateTime(2026, 12, 24, 7, 19),
  customerName: 'Test Customer',
  customerPhone: '8888888888',
  items: items ?? [_tossex],
  subtotal: 210,
  grandTotal: 210,
  paidAmount: paid,
  pendingAmount: pending,
  totalDueAmount: totalDue,
  isGstApplied: true,
  isTaxInclusive: true,
  cgstPercent: 2.5,
  sgstPercent: 2.5,
  cgstAmount: 5,
  sgstAmount: 5,
  totalTaxAmount: 10,
  formatOverride: 'pos',
);

/// Printed text lines of an ESC/POS job (control commands removed).
List<String> _printed(List<int> bytes) {
  final out = <int>[];
  var i = 0;
  while (i < bytes.length) {
    final c = bytes[i];
    if (c == 0x1B) {
      i += bytes[i + 1] == 0x40 || bytes[i + 1] == 0x32 ? 2 : 3;
    } else if (c == 0x1D && bytes[i + 1] == 0x28) {
      i += 5 + bytes[i + 3] + bytes[i + 4] * 256; // QR block
    } else if (c == 0x1D) {
      i += 3;
    } else {
      out.add(c);
      i++;
    }
  }
  return latin1.decode(out).split('\n');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CustomerDueResolver.debugLookup = (_) async => null;
  });
  tearDown(() => CustomerDueResolver.debugLookup = null);

  Future<List<String>> thermal(PrintBillData bill, PosPaperSize paper) async =>
      _printed(
        await EscPosBillFormatter(
          paperSize: paper,
        ).generateBillBytes(billData: bill, shopDetails: _shop),
      );

  test('80 mm Bluetooth receipt follows the receipt layout', () async {
    final lines = await thermal(_bill(), PosPaperSize.mm80);
    final text = lines.map((l) => l.trimRight()).toList();
    String amount(String label, String value) =>
        label + value.padLeft(48 - label.length);

    final expected = [
      'SHREEDATTA MEDICAL',
      'Nagar-Sambhajinagar Road, Newasa Phata',
      'Prop: Test Owner | Ph: 9999999999',
      'GSTIN: 27ABCDE1234F1Z5 | D.L. No: MH-123',
      '                  TAX INVOICE',
      amount('Bill: BILL-20261224-8', '24/12/2026 7:19 AM'),
      amount('Test Customer', '8888888888'),
      amount('TOSSEX DMR', '1    210.00     210.00'),
      'Bottle | Batch: B12 | Exp: 03/28 | GST 5%',
      amount('Items: 1 | Qty: 1', 'Subtotal 210.00'),
      amount('TOTAL', 'Rs.210.00'),
      'Two hundred ten rupees only',
      amount('Paid', '150.00'),
      amount('Balance due (this bill)', '60.00'),
      amount('Total due till date', '60.00'),
      'Taxable 200.00 | CGST 2.5% 5.00 | SGST 2.5% 5.00',
      'Prices include GST',
      'Scan to pay Rs.60',
      'Bank of Maharashtra',
      'A/c: Test Holder',
      'No: 1234567890',
      'IFSC: MAHB0000001',
      '2. No refund on opened packs',
      '*** THANK YOU ***',
      'Please visit again',
      'www.cbillings.com',
    ];
    var at = -1;
    for (final line in expected) {
      final next = text.indexOf(line, at + 1);
      expect(next, greaterThan(at), reason: '"$line" in\n${text.join('\n')}');
      at = next;
    }
  });

  test('no line is wider than the paper and no item name is cut', () async {
    const long = 'Paracetamol 650mg Extended Release Tablets Mint';
    final bill = _bill(
      items: [
        _tossex,
        const PrintBillItem(
          name: long,
          quantity: 40,
          rate: 12500,
          amount: 500000,
          unit: 'Tablet',
          sellUnit: 'Strip',
          unitsPerPack: 10,
        ),
      ],
      totalDue: 1234567,
    );
    for (final paper in PosPaperSize.values) {
      final lines = await thermal(bill, paper);
      for (final line in lines) {
        expect(line.length, lessThanOrEqualTo(paper.charsPerLine), reason: line);
      }
      final text = lines.join(' ').replaceAll(RegExp(r'\s+'), ' ');
      for (final word in long.split(' ')) {
        expect(text, contains(word));
      }
      // Pack line: 4 strips at the strip price.
      expect(text, contains('4 125000.00 500000.00'));
    }
  });

  test('a fully paid bill prints no balance and a QR without an amount', () async {
    final lines = await thermal(
      _bill(paid: 210, pending: 0, totalDue: null),
      PosPaperSize.mm80,
    );
    final text = lines.join('\n');
    expect(text, contains('Paid'));
    expect(text, isNot(contains('Balance due')));
    expect(text, isNot(contains('Total due')));
    expect(lines.map((l) => l.trim()), contains('Scan to pay'));
    expect(text, isNot(contains('Scan to pay Rs')));
  });

  test('drug licence prints for a medical shop only', () async {
    Future<String> print(Shop shop) async => _printed(
      await EscPosBillFormatter(
        paperSize: PosPaperSize.mm80,
      ).generateBillBytes(billData: _bill(), shopDetails: shop),
    ).join('\n');
    expect(await print(_shop), contains('D.L. No: MH-123'));
    final other = _shop.copyWith(isPharmacy: false, shopType: 'other');
    expect(await print(other), isNot(contains('D.L. No')));
    // Saved in Shop Details and read back for printing.
    final loaded = Shop.fromJson({
      'shopName': 'S',
      'shopType': 'medical',
      'drugLicenceNo': ' 20B-1, 21B-2 ',
    });
    expect(loaded.hasDrugLicence, isTrue);
  });

  group('title', () {
    PrintBillData doc({
      bool quotation = false,
      bool returned = false,
      String? title,
    }) => PrintBillData(
      billNumber: '1',
      dateTime: DateTime(2026),
      items: const [],
      subtotal: 0,
      grandTotal: 0,
      isQuotation: quotation,
      isReturnBill: returned,
      documentTitle: title,
    );
    test('says TAX INVOICE only when GST was charged', () {
      expect(_bill().receiptTitle, 'TAX INVOICE');
      expect(doc().receiptTitle, 'INVOICE');
      expect(doc(quotation: true).receiptTitle, 'QUOTATION');
      expect(doc(returned: true).receiptTitle, 'RETURN BILL');
      expect(doc(title: 'EVENT INVOICE').receiptTitle, 'EVENT INVOICE');
    });
  });

  group('taxable value', () {
    PrintBillData mixed({required bool inclusive, double discount = 0}) =>
        PrintBillData(
          billNumber: '1',
          dateTime: DateTime(2026),
          items: const [
            PrintBillItem(
              name: 'A',
              quantity: 1,
              rate: 112,
              amount: 112,
              cgstPercent: 6,
              sgstPercent: 6,
            ),
            PrintBillItem(
              name: 'B',
              quantity: 1,
              rate: 118,
              amount: 118,
              cgstPercent: 9,
              sgstPercent: 9,
            ),
            PrintBillItem(name: 'Free', quantity: 1, rate: 70, amount: 70),
          ],
          subtotal: 300,
          discountAmount: discount,
          grandTotal: 300 - discount,
          isGstApplied: true,
          isTaxInclusive: inclusive,
          cgstAmount: 15,
          sgstAmount: 15,
          totalTaxAmount: 30,
        );
    test('comes from the stored tax for one rate', () {
      expect(_bill().taxableAmount, closeTo(200, 0.001));
    });
    test('adds up the taxed lines for several rates', () {
      expect(mixed(inclusive: true).taxableAmount, closeTo(200, 0.001));
      expect(mixed(inclusive: false).taxableAmount, closeTo(230, 0.001));
      expect(
        mixed(inclusive: true, discount: 30).taxableAmount,
        closeTo(180, 0.001),
      );
    });
  });

  test('item line skips what the bill does not have', () {
    const plain = PrintBillItem(name: 'X', quantity: 2, rate: 5, amount: 10);
    expect(receiptItemDetails(plain, _bill(), isPharmacy: true), '');
    // Batch and expiry stay off for a general shop.
    expect(
      receiptItemDetails(_tossex, _bill(), isPharmacy: false),
      'Bottle · GST 5%',
    );
    expect(formatReceiptPercent(10), '10');
    expect(formatReceiptPercent(2.5), '2.5');
  });

  test('amount in words and terms', () {
    expect(receiptAmountInWords(210), 'Two hundred ten rupees only');
    expect(amountInWords(210), 'Two Hundred Ten Rupees Only');
    expect(receiptTermsLines('1. One 2. Two\r\n3. Three'), [
      '1. One',
      '2. Two',
      '3. Three',
    ]);
  });

  test('receipt fonts are bundled', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final family in [ReceiptFont.family, ...ReceiptFont.indicFallback]) {
      expect(pubspec, contains('- family: $family'));
      for (final weight in ['Medium', 'Bold']) {
        final asset = 'assets/fonts/receipt/$family-$weight.ttf';
        expect(pubspec, contains(asset));
        expect(File(asset).existsSync(), isTrue);
      }
    }
  });

  group('POS PDF', () {
    tearDown(() => LanguageService.instance.setLanguage('English'));

    test('uses the receipt font', () async {
      expect(await ReceiptFont.theme(), isNotNull);
    });

    test('builds on roll and A4 paper, in every language', () async {
      final bill = _bill(
        items: [
          _tossex,
          const PrintBillItem(
            name: 'आयुर्वेदिक केश तेल मोठी बाटली',
            quantity: 0.25,
            rate: 480,
            amount: 120,
            returnedQuantity: 0.1,
            unit: 'kg',
            sellUnit: 'gm',
          ),
        ],
      );
      for (final language in ['English', 'Hindi', 'Marathi']) {
        await LanguageService.instance.setLanguage(language);
        for (final format in [PdfPageFormat.roll80, PdfPageFormat.a4]) {
          final pdf = await PdfBillService().generateBillPdf(
            billData: bill,
            shopDetails: _shop,
            pageFormat: format,
          );
          expect(ascii.decode((await pdf.save()).sublist(0, 4)), '%PDF');
        }
      }
    });

    test('an empty shop and quotation with extra charges build', () async {
      final pdf = await PdfBillService().generateBillPdf(
        billData: PrintBillData(
          billNumber: 'Q1',
          dateTime: DateTime(2026),
          items: const [],
          extraCharges: const [
            BillExtraCharge(id: 'd', label: 'Delivery', amount: 30),
          ],
          subtotal: 30,
          grandTotal: 30,
          isQuotation: true,
        ),
        shopDetails: Shop.empty,
      );
      expect(await pdf.save(), isNotEmpty);
    });

    test('long Marathi text wraps instead of shrinking', () {
      const text = 'औषधे घेताना डॉक्टरांचे prescription अनिवार्य आहे';
      final lines = IndicPdfText.wrap(text, maxWidth: 80, fontSize: 8);
      expect(lines.length, greaterThan(1));
      expect(lines.join(' '), text);
    });
  });

  test('Reset uses the price of the unit on the line', () {
    // Box = 10 Pack = 100 Ampoule; Pack has its own price.
    final product = Product(
      id: 'p',
      indexNo: 0,
      name: 'Amp',
      companyName: '',
      category: '',
      purchasePrice: 2,
      salesPrice: 5,
      packSalesPrice: 350,
      unit: 'Ampoule',
      packUnit: 'Box',
      unitsPerPack: 100,
      innerUnit: 'Pack',
      innerUnitsPerPack: 10,
      baseQtyPerInner: 10,
      uomConversionsJson:
          '[{"unit":"Pack","factorToStock":10,"level":true,"salesPrice":40}]',
      currentStock: 100,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    BillItem line(String unit, int size) => BillItem.create(
      productId: 'p',
      productName: 'Amp',
      companyName: '',
      sellingPrice: 1,
      purchasePrice: 1,
      quantity: size.toDouble(),
      unit: 'Ampoule',
      sellUnit: unit,
      unitsPerPack: size,
    );
    expect(product.salePackFor('Pack').packSalesPrice, 40);
    expect(catalogUnitSellPrice(line('Pack', 10), product), 40);
    expect(catalogUnitSellPrice(line('Box', 100), product), 350);
    expect(catalogUnitSellPrice(line('Ampoule', 1), product), 5);
  });
}
