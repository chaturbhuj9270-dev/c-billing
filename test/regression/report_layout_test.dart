// Regression guard: the shared look of the report PDFs. The design may change,
// the figures may not: every record, column and total must be on the paper.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:c_billing/core/printing/report_layout.dart';
import 'package:c_billing/core/services/inventory_report_service.dart';
import 'package:c_billing/features/billing/data/services/bill_report_pdf_generator.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/customer/data/services/customer_pending_report_service.dart';
import 'package:c_billing/features/event_order/data/services/event_order_report_pdf_generator.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/expense/domain/expense_report.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/inventory_management/data/services/purchase_report_pdf_generator.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/reports/data/services/unified_report_export_service.dart';
import 'package:c_billing/features/reports/domain/models/unified_report_kind.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Set to a folder to look at the PDFs:
/// flutter test --dart-define=REPORT_DIR=/path test/regression/report_layout_test.dart
const _dir = String.fromEnvironment('REPORT_DIR');

/// Drawn text of each page, words separated by one space. Every font writes
/// its own codes, so they are read back through the font's character list.
List<String> _pages(Uint8List pdf) {
  final raw = latin1.decode(pdf);
  final objects = {
    for (final m in RegExp(r'(\d+) 0 obj').allMatches(raw))
      m[1]!: raw.substring(m.end, raw.indexOf('endobj', m.end)),
  };
  String content(String id) {
    final body = objects[id]!;
    final start = RegExp(r'stream\r?\n').firstMatch(body)!.end;
    final end = body.lastIndexOf('endstream');
    final bytes = latin1.encode(body.substring(start, end));
    try {
      return latin1.decode(zlib.decode(bytes));
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  final letters = <String, Map<String, String>>{};
  for (final m in RegExp(r'/(F\d+) (\d+) 0 R').allMatches(raw)) {
    letters.putIfAbsent(m[1]!, () {
      final list = RegExp(
        r'/ToUnicode (\d+) 0 R',
      ).firstMatch(objects[m[2]!] ?? '');
      if (list == null) return const {};
      return {
        for (final c in RegExp(
          r'<([0-9A-F]{4})> <([0-9A-F]{4,})>',
        ).allMatches(content(list[1]!)))
          c[1]!: String.fromCharCode(int.parse(c[2]!, radix: 16)),
      };
    });
  }

  final pages = <String>[];
  for (final body in objects.values) {
    if (!RegExp(r'/Type ?/Page\b(?!s)').hasMatch(body)) continue;
    final ids = RegExp(
      r'/Contents ?\[?((?: ?\d+ 0 R)+)',
    ).firstMatch(body)![1]!;
    final drawn = [
      for (final id in RegExp(r'(\d+) 0 R').allMatches(ids)) content(id[1]!),
    ].join('\n');
    var font = '';
    final words = <String>[];
    for (final m in RegExp(
      r'/(F\d+) [\d.]+ Tf|\[<([0-9a-fA-F]*)>\]TJ|\[\(((?:\\.|[^\\)])*)\)\]TJ',
    ).allMatches(drawn)) {
      if (m[1] != null) {
        font = m[1]!;
      } else if (m[2] != null) {
        words.add([
          for (final c in RegExp('.{4}').allMatches(m[2]!.toUpperCase()))
            letters[font]?[c[0]!] ?? '?',
        ].join());
      } else {
        words.add(m[3]!.replaceAllMapped(RegExp(r'\\(.)'), (e) => e[1]!));
      }
    }
    pages.add(words.join(' '));
  }
  return pages;
}

Future<String> _text(String name, Uint8List pdf) async {
  expect(String.fromCharCodes(pdf.take(4)), '%PDF');
  if (_dir.isNotEmpty) await File('$_dir/$name.pdf').writeAsBytes(pdf);
  return _pages(pdf).join('\n');
}

final _day = DateTime(2026, 12, 23, 11);

final _shop = Shop.empty.copyWith(
  shopName: 'Shree Ganesh Traders',
  address: 'Shop 12, Market Yard\nMain Road, Pune',
  phone: '9800000000',
  gstNumber: '27ABCDE1234F1Z5',
  upiId: 'shop@upi',
  bankName: 'State Bank',
  accountNumber: '1234567890',
  ifscCode: 'SBIN0001234',
);

Bill _bill(int n, {String? customer, double paid = 400}) => Bill(
  id: '$n',
  localId: n,
  customerName: customer ?? 'Customer Number $n',
  items: [
    for (final id in ['Basmati Rice Premium 5 Kg Pack', 'Sugar'])
      BillItem(
        id: '$n$id',
        billId: '$n',
        productId: id,
        productName: id,
        sellingPrice: 61728.25,
        quantity: 10,
        subtotal: 617282.5,
        batchNumber: 'BT-$n',
      ),
  ],
  totalQuantity: 20,
  totalAmount: 1234565,
  finalAmount: 1234565,
  billDate: _day,
  createdAt: _day,
  updatedAt: _day,
  paidAmount: paid,
  pendingAmount: 1234565 - paid,
  paymentStatus: PaymentStatus.partiallyPaid,
);

class _NoAuth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  FirebaseAuthPlatform.instance = _NoAuth();
  setUpAll(Firebase.initializeApp);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('figures keep their value in every printed form', () {
    expect(ReportLayout.money(1234567.5), '12,34,567.50');
    expect(ReportLayout.money(999), '999.00');
    expect(ReportLayout.money(100000), '1,00,000.00');
    expect(ReportLayout.money(-1500.5), '-1,500.50');
    expect(ReportLayout.money(-0.001), '0.00');
    expect(ReportLayout.rupees(0), 'Rs. 0.00');
    expect(ReportLayout.quantity(12.0), '12');
    expect(ReportLayout.quantity(100), '100');
    expect(ReportLayout.quantity(1.25), '1.25');
    expect(ReportLayout.quantity(0.1 + 0.2), '0.3');
    expect(ReportLayout.figure('Rs.500.00'), '500.00');
    expect(ReportLayout.figure('1,234,567.50'), '12,34,567.50');
    expect(ReportLayout.figure('100.0'), '100');
    expect(ReportLayout.figure('9.0%'), '9%');
    // Codes, dates and names are not touched.
    for (final same in ['123456', '9876543210', '01-02', 'Box 12', '-', '']) {
      expect(ReportLayout.figure(same), same);
    }
    expect(ReportLayout.statusLabel('partiallyPaid'), 'Partially Paid');
  });

  test('sales: all bills, totals and column names on every page', () async {
    final bills = [for (var n = 1; n <= 60; n++) _bill(n)];
    final watch = Stopwatch()..start();
    final pdf = await BillReportPdfGenerator.generate(
      bills: bills,
      filterDescription: 'This Month',
      shop: _shop,
    );
    debugPrintTime('sales', watch);
    final text = await _text('sales', pdf);
    final pages = _pages(pdf);
    expect(pages.length, greaterThan(2));
    for (final page in pages) {
      expect(page, contains('Bill Total Paid Pending'));
      expect(page, contains('Visit www.cbillings.com'));
      expect(page, contains('of ${pages.length}'));
    }
    for (final b in bills) {
      expect(text, contains(b.billNumber));
      expect(text, contains('BT-${b.id}'));
    }
    expect(text, contains('Shree Ganesh Traders'));
    expect(text, contains('GSTIN: 27ABCDE1234F1Z5'));
    expect(text, contains('This Month'));
    // In the figures on top (Amount and Total Sales) and in the last row.
    expect('7,40,73,900.00'.allMatches(text).length, 3);
    expect('7,40,49,900.00'.allMatches(text).length, 2);
    expect('24,000.00'.allMatches(text).length, 2);
  });

  test('sales: Hindi and Marathi names are drawn', () async {
    final pdf = await BillReportPdfGenerator.generate(
      bills: [
        _bill(1, customer: 'राहुल पाटील'),
        _bill(2),
      ],
      filterDescription: 'ग्राहक: राहुल',
      shop: _shop.copyWith(shopName: 'श्री गणेश ट्रेडर्स'),
    );
    await _text('sales_marathi', pdf);
    expect('/Subtype/Image'.allMatches(latin1.decode(pdf)), isNotEmpty);
  });

  test('purchase: totals and every record', () async {
    final pdf = await PurchaseReportPdfGenerator.generate(
      shop: _shop,
      filterDescription: 'All',
      purchases: [
        for (var n = 1; n <= 45; n++)
          PurchaseBatchEntity(
            productId: 'p$n',
            productName: 'Product Number $n With A Long Name',
            companyName: 'Company Private Limited',
            productUniqueKey: 'k$n',
            purchasePrice: 100.5,
            sellingPrice: 120,
            quantityPurchased: 10,
            quantityRemaining: 2.5,
            purchaseDate: _day,
            supplierName: 'Supplier And Sons',
            batchNumber: n.isEven ? 'LOT-2026-$n' : null,
            createdAt: _day,
            updatedAt: _day,
          ),
      ],
    );
    final text = await _text('purchase', pdf);
    for (var n = 1; n <= 45; n++) {
      expect(text, contains('Product Number $n With'));
      if (n.isEven) expect(text, contains('LOT-2026-$n'));
    }
    expect(text, contains('Total Purchase ₹45,225.00'));
    // The totals row, in one piece.
    expect(text, contains('Total 450 112.5 45,225.00'));
    expect(text, contains('112.5'));
  });

  test('orders: figures, status and one closing block', () async {
    final pdf = await EventOrderReportPdfGenerator.generate(
      shopDetails: _shop,
      filterDescription: 'All',
      orders: [
        for (var n = 1; n <= 30; n++)
          EventOrder(
            id: '$n',
            orderType: OrderType.salesOrder,
            orderName: 'Order $n Wedding Reception Hall Booking',
            customerName: 'Customer $n',
            customerContact: '9876543210',
            eventDate: _day,
            totalAmount: 15000.5,
            advanceAmount: 5000,
            remainingAmount: 10000.5,
            status: OrderStatus.values[n % OrderStatus.values.length],
            createdAt: _day,
            updatedAt: _day,
          ),
      ],
    );
    final text = await _text('orders', pdf);
    expect(text, contains('4,50,015.00'));
    expect(text, contains('1,50,000.00'));
    expect(text, contains('3,00,015.00'));
    expect('Customer Signature'.allMatches(text).length, 1);
    expect(text, contains('A/C: 1234567890'));
  });

  test('stock: totals and status', () async {
    final pdf = await InventoryReportService().buildPdfBytesWithOrderQty(
      products: [
        for (var n = 0; n < 30; n++)
          Product(
            id: '$n',
            indexNo: n,
            name: 'Product Name $n',
            companyName: 'Company',
            category: 'Grocery',
            purchasePrice: 100,
            salesPrice: 1250,
            currentStock: n * 1.0,
            createdAt: _day,
            updatedAt: _day,
          ),
      ],
      orderQuantities: [for (var n = 0; n < 30; n++) n < 2 ? 5 : null],
      reportType: ReportType.allProducts,
      shop: _shop,
    );
    final text = await _text('stock', pdf);
    expect(text, contains('435')); // units
    expect(text, contains('Out of Stock'));
    expect(text, contains('Product Name 29'));
  });

  test('expenses: summary block is on the paper', () async {
    final table = ExpenseReport.build([
      for (final (i, c) in ExpenseCategory.values.indexed)
        ExpenseEntity(
          title: 'Expense ${i + 1}',
          amount: 1000.0 * (i + 1),
          category: c,
          paymentMethod: i.isEven ? 'Cash' : 'UPI',
          vendorName: i.isEven ? 'Landlord' : null,
          expenseDate: _day,
          syncStatus: ExpenseSyncStatus.newRecord,
          createdAt: _day,
          updatedAt: _day,
        ),
    ], filterLabel: 'This Month');
    final result = await UnifiedReportExportService.instance.export(
      table: table,
      format: UnifiedExportFormat.pdf,
      shop: _shop,
    );
    final text = await _text('expenses', result.bytes);
    expect(text, contains('BY CATEGORY'));
    // The amount is in the black box at the end, not the name of a category.
    expect(text, contains(RegExp(r'Top \w+ Total ₹36,000\.00 Sr Date')));
    expect(text, contains('PAID VIA'));
  });

  test('other reports: wide table, totals row, unchanged Excel', () async {
    final table = UnifiedReportTable(
      title: 'Sales / Bills Report (with GST)',
      filterDescription: '01 Dec 2026 - 31 Dec 2026',
      headers: const [
        'Sr', 'Bill No', 'Date', 'Customer', 'GSTIN', 'Supply', 'Items', //
        'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Tax', 'Discount',
        'Invoice Value', 'Payment',
      ],
      rows: [
        for (var n = 1; n <= 25; n++)
          [
            '$n', 'BILL-20261223-$n', '23 Dec 2026', 'Customer Number $n', //
            '27ABCDE1234F1Z5', 'Intra (CGST+SGST)', '2', '20.0',
            '1,234,567.00', '111,111.03', '111,111.03', '0.00', '222,222.06',
            '0.00', '1,456,789.06', 'partiallyPaid',
          ],
      ],
      summaryLine: 'Bills: 25 | Tax: Rs 5,555,551.50 | Total: Rs 36,419,726.50',
      totals: const {'Invoice Value': '36,419,726.50'},
    );
    final pdf = await UnifiedReportExportService.instance.export(
      table: table,
      format: UnifiedExportFormat.pdf,
      shop: _shop,
    );
    final text = await _text('hub_sales', pdf.bytes);
    expect('3,64,19,726.50'.allMatches(text).length, 2);
    expect(text, contains('Partially Paid'));

    final csv = utf8.decode(
      (await UnifiedReportExportService.instance.export(
        table: table,
        format: UnifiedExportFormat.excel,
      )).bytes,
    );
    expect(csv, contains('"1,234,567.00"'));
    expect(csv, contains('partiallyPaid'));
    expect(csv, isNot(contains('TOTAL')));

    for (final (name, headers, row) in [
      (
        'hub_suppliers',
        const ['Sr', 'Name', 'Code', 'Phone', 'Address'],
        const ['1', 'Supplier And Sons', 'SUP-1', '9876543210', 'Pune'],
      ),
      (
        'hub_customers',
        const ['Sr', 'Name', 'Phone', 'GSTIN', 'Address', 'Pending'],
        const ['1', 'Vasant', '9876543210', '-', 'Main Road, Pune', '1,200.00'],
      ),
    ]) {
      final other = await UnifiedReportExportService.instance.export(
        table: UnifiedReportTable(
          title: name,
          filterDescription: 'All',
          headers: headers,
          rows: [for (var i = 0; i < 5; i++) row],
          summaryLine: 'Records: 5',
        ),
        format: UnifiedExportFormat.pdf,
        shop: _shop,
      );
      expect(await _text(name, other.bytes), contains('9876543210'));
    }

    final empty = await UnifiedReportExportService.instance.export(
      table: const UnifiedReportTable(
        title: 'Orders Report',
        filterDescription: 'Today',
        headers: ['Sr', 'Date', 'Amount'],
        rows: [],
        summaryLine: 'Orders: 0 | Total: Rs 0.00',
      ),
      format: UnifiedExportFormat.pdf,
    );
    expect(
      await _text('empty', empty.bytes),
      contains('No records for this selection.'),
    );
  });

  test('customer statement adds up to the pending amount', () async {
    final pdf = await CustomerPendingReportService.instance.buildPdf(
      CustomerPendingReport(
        customerName: 'Vasant Shende',
        phone: '9876543210',
        generatedAt: _day,
        bills: [
          PendingBillRow(
            billNo: 'BILL-20261223-12',
            date: _day,
            total: 150000,
            paid: 30000,
            pending: 120000,
          ),
        ],
        events: [
          PendingEventRow(
            name: 'Wedding',
            date: _day,
            total: 1000,
            paid: 400,
            pending: 600,
          ),
        ],
        totalPending: 120800,
      ),
      _shop,
      message:
          'Dear Customer, your pending payment is ₹1,20,800.\n\nThank you!',
    );
    final text = await _text('customer', pdf);
    expect(text, contains('1,20,000.00'));
    expect(text, contains('600.00'));
    expect(text, contains('Opening balance / adjustments 200.00'));
    expect(text, contains('₹1,20,800.00'));
    expect(text, contains('Dear Customer'));
  });

  test('a long report stays quick', () async {
    final watch = Stopwatch()..start();
    final pdf = await BillReportPdfGenerator.generate(
      bills: [for (var n = 1; n <= 1000; n++) _bill(n)],
      shop: _shop,
    );
    debugPrintTime('2000 rows', watch);
    expect(_pages(pdf).length, greaterThan(20));
    expect(watch.elapsed, lessThan(const Duration(seconds: 30)));
  });
}

void debugPrintTime(String name, Stopwatch watch) {
  if (_dir.isNotEmpty) stdout.writeln('$name: ${watch.elapsedMilliseconds} ms');
}
