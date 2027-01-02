// Normal (A4) bill: same totals as the POS receipt, GST summary, readable
// terms. Print only: every amount comes from the stored bill.
// Feature: print-formats.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';

import 'package:c_billing/core/printing/gst_rate_summary.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/services/customer_due_resolver.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('OUT');

const _terms =
    '1. औषधे खरेदी केल्यानंतर 8 दिवसांच्या आत बिलासह परत करावीत, त्यानंतर कोणतीही तक्रार स्वीकारली जाणार नाही '
    '2. No refund on opened packs 3. फ्रीजमधील औषधे परत घेतली जात नाहीत';

Shop _shop({
  String name = 'Shreedatta Medical and General Stores',
  String? terms,
}) => Shop(
  id: 't',
  shopName: name,
  ownerName: 'Test Owner',
  address: 'Nagar–Sambhajinagar Road, Newasa Phata, Dist. Ahilyanagar',
  phone: '9999999999',
  email: 'shop@example.com',
  gstNumber: '27ABCDE1234F1Z5',
  drugLicenceNo: 'MH-AHM-123456, MH-AHM-123457',
  isPharmacy: true,
  upiId: 'shop@upi',
  bankName: 'Bank of Maharashtra',
  accountHolderName: 'Test Holder',
  accountNumber: '1234567890',
  ifscCode: 'MAHB0000001',
  termsAndConditions: terms ?? _terms,
);

const _items = [
  PrintBillItem(
    name: 'Dolo 650 Tablet',
    quantity: 2,
    rate: 157.5,
    amount: 315,
    cgstPercent: 6,
    sgstPercent: 6,
    unit: 'Strip',
    batchNumber: 'B12',
    mrp: 160,
  ),
  PrintBillItem(
    name: 'आयुर्वेदिक केश तेल मोठी बाटली 200 मिली',
    quantity: 1,
    rate: 225,
    amount: 225,
    cgstPercent: 2.5,
    sgstPercent: 2.5,
    unit: 'Bottle',
  ),
  PrintBillItem(
    name: 'Cotton roll',
    quantity: 3,
    rate: 20,
    amount: 60,
    unit: 'item',
  ),
];

PrintBillData _bill({
  GstMode mode = GstMode.includeGst,
  bool igst = false,
  double discount = 0,
  double? paid,
  double? due,
  List<PrintBillItem> items = _items,
  bool quotation = false,
  bool returned = false,
  List<BillExtraCharge> extra = const [],
  String customer = 'Ravi Kulkarni',
}) {
  final subtotal = items.fold<double>(0, (t, i) => t + i.amount);
  final tax = BillTaxSettings.fromItemTaxes(
    items: [
      for (final i in items)
        (
          subtotal: i.amount,
          cgstPercent: i.cgstPercent,
          sgstPercent: i.sgstPercent,
        ),
    ],
    discountAmount: discount,
    gstMode: mode,
    forceIgst: igst,
  );
  final charges = extra.fold<double>(0, (t, c) => t + c.amount);
  final exact =
      subtotal +
      charges -
      discount +
      (mode == GstMode.excludeGst ? tax.totalTaxAmount : 0);
  final total = exact.roundToDouble();
  return PrintBillData(
    billNumber: 'BILL-20261103-12',
    barcode: quotation ? null : 'CBTK8W5Q',
    dateTime: DateTime(2026, 11, 3, 10, 5),
    customerName: customer,
    customerPhone: '8888888888',
    customerGstin: '27AAAAA0000A1Z5',
    items: items,
    extraCharges: extra,
    subtotal: subtotal + charges,
    discountAmount: discount,
    roundOff: total - exact,
    grandTotal: total,
    paidAmount: paid ?? total,
    pendingAmount: total - (paid ?? total),
    totalDueAmount: due,
    isQuotation: quotation,
    isReturnBill: returned,
    isGstApplied: mode != GstMode.noGst,
    isTaxInclusive: tax.isInclusive,
    cgstPercent: tax.cgstPercent,
    sgstPercent: tax.sgstPercent,
    igstPercent: tax.igstPercent,
    cgstAmount: tax.cgstAmount,
    sgstAmount: tax.sgstAmount,
    igstAmount: tax.igstAmount,
    totalTaxAmount: tax.totalTaxAmount,
  );
}

Future<int> _print(String name, PrintBillData bill, [Shop? shop]) async {
  final doc = await PdfBillService().generateNormalBillPdf(
    billData: bill,
    shopDetails: shop ?? _shop(),
  );
  final bytes = await doc.save();
  if (_out.isNotEmpty) await File('$_out/$name.pdf').writeAsBytes(bytes);
  return doc.document.pdfPageList.pages.length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final (family, files) in [
      ('IBMPlexSansDevanagari', ['Medium', 'Bold']),
      ('IBMPlexSansCondensed', ['Medium', 'Bold']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/receipt/$family-$f.ttf'));
      }
      await loader.load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CustomerDueResolver.debugLookup = (_) async => null;
    await LanguageService.instance.setLanguage('English');
  });
  tearDown(() => CustomerDueResolver.debugLookup = null);

  group('GST summary', () {
    for (final mode in [GstMode.includeGst, GstMode.excludeGst]) {
      for (final igst in [false, true]) {
        test('${mode.name}, IGST $igst: rates add up to the stored tax', () {
          final bill = _bill(mode: mode, igst: igst, discount: 60);
          final rows = gstRateSummary(bill);
          expect(
            [
              for (final r in rows)
                r.cgstPercent + r.sgstPercent + r.igstPercent,
            ],
            [5, 12],
          );
          double sum(double Function(GstRateRow) f) =>
              rows.fold(0, (t, r) => t + f(r));
          expect(sum((r) => r.cgst), closeTo(bill.cgstAmount, 0.001));
          expect(sum((r) => r.sgst), closeTo(bill.sgstAmount, 0.001));
          expect(sum((r) => r.igst), closeTo(bill.igstAmount, 0.001));
          expect(sum((r) => r.taxable), closeTo(bill.taxableAmount, 0.001));
        });
      }
    }

    test('GST inside the price is taken out, not added', () {
      final tax = printedItemTax(_bill(), _items.first);
      expect(tax.taxable, closeTo(281.25, 0.001));
      expect(tax.cgst + tax.sgst, closeTo(33.75, 0.001)); // not 37.80
    });

    test('tax set for the whole bill keeps its stored amounts', () {
      final bill = PrintBillData(
        billNumber: '1',
        dateTime: DateTime(2026),
        items: const [
          PrintBillItem(name: 'A', quantity: 1, rate: 100, amount: 100),
        ],
        subtotal: 100,
        grandTotal: 118,
        isGstApplied: true,
        cgstPercent: 9,
        sgstPercent: 9,
        cgstAmount: 9,
        sgstAmount: 9,
        totalTaxAmount: 18,
      );
      expect(itemTaxMatchesBill(bill), isFalse);
      final row = gstRateSummary(bill).single;
      expect((row.taxable, row.cgst, row.sgst), (100, 9, 9));
    });

    test('no GST, no summary', () {
      expect(gstRateSummary(_bill(mode: GstMode.noGst)), isEmpty);
    });
  });

  group('prints on one page', () {
    final cases = <String, PrintBillData>{
      'paid': _bill(),
      'pending': _bill(
        mode: GstMode.excludeGst,
        discount: 50,
        paid: 200,
        due: 1450,
        extra: const [BillExtraCharge(id: 'd', label: 'Delivery', amount: 30)],
      ),
      'igst': _bill(igst: true),
      'nogst': _bill(mode: GstMode.noGst),
      'quotation': _bill(quotation: true),
      'return': _bill(
        returned: true,
        items: const [
          PrintBillItem(
            name: 'Dolo 650',
            quantity: 2,
            rate: 100,
            amount: 200,
            returnedQuantity: 1,
          ),
        ],
      ),
    };
    for (final MapEntry(key: name, value: bill) in cases.entries) {
      test(name, () async => expect(await _print(name, bill), 1));
    }

    test('Marathi, long shop name', () async {
      await LanguageService.instance.setLanguage('Marathi');
      expect(
        await _print(
          'marathi',
          _bill(customer: 'महेश शिंदे', paid: 100, due: 900),
          _shop(
            name:
                'श्री विठ्ठल रुक्मिणी मेडिकल आणि जनरल स्टोअर्स नेवासा फाटा शाखा',
          ),
        ),
        1,
      );
    });

    test('empty shop and no items', () async {
      expect(await _print('empty', _bill(items: const []), Shop.empty), 1);
    });
  });

  test('a long bill and very long terms continue on more pages', () async {
    final pages = await _print(
      'long',
      _bill(items: [for (var i = 0; i < 20; i++) ..._items]),
      _shop(
        terms: [for (var i = 1; i < 120; i++) '$i. Goods once sold'].join(' '),
      ),
    );
    expect(pages, greaterThan(3));
  });
}
