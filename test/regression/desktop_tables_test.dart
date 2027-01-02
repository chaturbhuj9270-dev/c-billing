// Lists of the web and desktop app as tables, opened in the real app.
// Feature: desktop-tables. The tables only show: their totals must equal the
// summary above them, and nothing may be written by looking at them.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/company/offline/controllers/company_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/expense/offline/controllers/expense_offline_controller.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/quotation/domain/entities/quotation.dart';
import 'package:c_billing/features/quotation/offline/controllers/quotation_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart';
import 'package:c_billing/features/purchase_return/domain/entities/purchase_return.dart';
import 'package:c_billing/features/purchase_return/presentation/widgets/purchase_return_table.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_tour_shop.dart';

const _out = String.fromEnvironment('OUT');

/// Tour id of the page and the name of its table.
const _pages = {
  'products': 'product',
  'suppliers': 'supplier',
  'companies': 'company',
  'customers': 'customer',
  'invoices': 'invoice',
  'quotations': 'quotation',
  'events': 'order',
  'expenses': 'expense',
  'availability': 'stock',
};

final _desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

BillItemEmbedded _line(double price, double qty, {double returned = 0}) =>
    BillItemEmbedded(
      itemId: 'line$price',
      productId: 'local_1',
      productName: 'Product 1',
      purchasePrice: price / 2,
      sellingPrice: price,
      quantity: qty,
      subtotal: price * qty,
      unit: 'pcs',
      returnedQuantity: returned,
    );

/// More rows than the tour shop has: Asha 240, Ravi 500 with 100 returned,
/// a walk-in customer 1000.
Future<void> _fillShop() async {
  for (final (name, pending) in [('Ravi Kulkarni', 750.0), ('Meena', 0.0)]) {
    await CustomerOfflineController.instance.addCustomer(
      name: name,
      mobile: name == 'Meena' ? '9000000003' : '9000000002',
      address: 'Shivaji Nagar, near the big market, Pune',
      currentPendingAmount: pending,
    );
  }
  Future<void> bill(String? customer, BillItemEmbedded line) =>
      BillOfflineController.instance.addBill(
        customerName: customer,
        items: [line],
        totalQuantity: line.quantity,
        totalAmount: line.subtotal,
        finalAmount: line.subtotal,
        paymentStatus: BillPaymentStatus.paid,
        paidAmount: line.subtotal,
        pendingAmount: 0,
      );
  await bill('Ravi Kulkarni', _line(50, 10, returned: 2));
  await bill(null, _line(100, 10));
  final supplier = await SupplierOfflineController.instance.addSupplier(
    firstName: 'Karande Traders and Distributors',
    contactPerson: 'Mahesh Karande',
    supplierCode: '10',
    contact: '9000000021',
    email: 'sales@karande.example',
    gstNumber: '27AAAAA0000A1Z5',
  );
  await SupplierTransactionOfflineController.instance.addPurchaseTransaction(
    supplierId: 'local_${supplier.id}',
    supplierName: supplier.firstName,
    amount: 12500,
    invoiceReferenceId: 'inv-1',
  );
  await CompanyOfflineController.instance.addCompany(
    companyName: 'Zydus life science',
    companyCode: '9',
    contactPerson: 'Farida',
  );
  await ProductOfflineController.instance.addProduct(
    name: 'Umbrella',
    companyName: 'Zydus life science',
    indexNo: 40,
    purchasePrice: 200,
    salesPrice: 350,
    unit: 'pcs',
    category: 'Rain',
  );
  await ExpenseOfflineController.instance.addExpense(
    title: 'Electricity',
    category: ExpenseCategory.values.last,
    amount: 1250.5,
    vendorName: 'MSEB',
    paymentMethod: 'UPI',
  );
  final order = await EventOrderOfflineController.instance.addEventOrder(
    orderType: OrderType.event,
    customerName: 'Meena',
    customerContact: '9000000003',
    orderName: 'Diwali boxes',
    eventDate: DateTime.now().add(const Duration(days: 9)),
    eventCharges: 5000,
    advanceAmount: 2000,
  );
  await EventOrderOfflineController.instance.addEventOrder(
    orderType: OrderType.event,
    customerName: 'Ravi Kulkarni',
    orderName: 'School bags',
    eventDate: DateTime.now().add(const Duration(days: 1)),
    eventCharges: 800,
  );
  await EventOrderOfflineController.instance.cancelEventOrder(
    id: order.id,
    reason: 'Too late',
  );
  for (final (title, amount) in [('Shop opening', 9000.0), ('Lamps', 700.0)]) {
    await QuotationOfflineController.instance.addQuotation(
      quotationType: QuotationType.event,
      customerName: 'Asha',
      customerContact: '9000000001',
      title: title,
      referenceDate: DateTime(2026, 12, 20),
      validUntil: DateTime(2027, 2, 20),
      eventCharges: amount,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await startShop();
    await _fillShop();
    if (_out.isNotEmpty) await loadIcons();
  });
  tearDownAll(endShop);

  late List<String> problems;
  void Function(FlutterErrorDetails)? old;

  Future<void> open(
    WidgetTester tester,
    String page, {
    Size size = const Size(1440, 900),
    String language = 'English',
    bool dark = false,
  }) async {
    problems = [];
    old = FlutterError.onError;
    // Pages without a server complain too; only drawing problems count here.
    FlutterError.onError = (d) {
      if (d.library == 'Flutter test framework') return old?.call(d);
      if ((d.library ?? '').contains('rendering') ||
          (d.library ?? '').contains('widgets')) {
        problems.add(d.toString().split('\n').take(12).join('\n'));
      }
    };
    await openApp(
      tester,
      phone: false,
      size: size,
      language: language,
      dark: dark,
    );
    await AppTour.instance.openForTest(page);
    await settle(tester, 16);
  }

  Future<void> close(WidgetTester tester) async {
    await closeApp(tester);
    FlutterError.onError = old;
    tester.takeException();
    expect(problems, isEmpty, reason: problems.join('\n\n'));
  }

  Future<void> picture(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Finder key(String name) => find.byKey(ValueKey(name));
  final anyRow = find.byWidgetPredicate(
    (w) => w.key is ValueKey<String> &&
        RegExp(r'^[a-z]+-row-').hasMatch((w.key! as ValueKey<String>).value),
  );
  Finder rowWith(String text) =>
      find.ancestor(of: find.text(text), matching: anyRow);
  Finder inRow(String text, Finder what) =>
      find.descendant(of: rowWith(text), matching: what);
  Finder inTotal(String table, String text) => find.descendant(
    of: key('$table-table-total'),
    matching: find.text(text),
  );
  String stat(String label) => find
      .byType(DesktopStatBar)
      .evaluate()
      .expand((e) => (e.widget as DesktopStatBar).stats)
      .firstWhere((s) => s.label == label)
      .value;
  Future<void> type(WidgetTester tester, String table, String text) async {
    await tester.enterText(key('$table-table-search'), text);
    await settle(tester, 8);
  }

  for (final page in _pages.entries) {
    for (final (size, language, dark) in const [
      (Size(1440, 900), 'English', false),
      (Size(1280, 720), 'Hindi', true),
      (Size(990, 640), 'Marathi', false),
    ]) {
      testWidgets('${page.key} is a table, ${size.width} wide in $language', (
        tester,
      ) async {
        await open(
          tester,
          page.key,
          size: size,
          language: language,
          dark: dark,
        );
        expect(find.byWidgetPredicate((w) => w is AppDataTable), findsOneWidget);
        expect(anyRow, findsAtLeastNWidgets(2));
        await picture(tester, '${page.key}_${size.width.toInt()}');
        await close(tester);
      }, variant: _desktop);
    }
  }

  testWidgets('invoices: amount minus returned is the total of the summary', (
    tester,
  ) async {
    await open(tester, 'invoices');
    expect(inTotal('invoice', '₹1,740.00'), findsOneWidget);
    expect(inTotal('invoice', '₹100.00'), findsOneWidget);
    expect(inTotal('invoice', '₹1,640.00'), findsOneWidget);
    expect(stat('Total Sales'), '₹1.6K');

    await type(tester, 'invoice', 'ravi');
    expect(anyRow, findsOneWidget);
    expect(inTotal('invoice', '₹400.00'), findsOneWidget);
    expect(stat('Total Sales'), contains('400'));
    await close(tester);
  }, variant: _desktop);

  testWidgets('suppliers: what is shown, added up and pressed', (tester) async {
    await open(tester, 'suppliers');
    final before = await allData(tester);
    expect(inTotal('supplier', '₹12,500.00'), findsOneWidget);
    // The pay button is only there when money is due.
    expect(inRow('Karande Traders and Distributors', find.text('Pay')),
        findsOneWidget);
    expect(inRow('Sunil', find.text('Pay')), findsNothing);
    // The summary finds the same suppliers as the table.
    await type(tester, 'supplier', 'karande.example');
    expect(anyRow, findsOneWidget);
    expect(stat('Suppliers'), '1');
    // A right click opens the menu.
    await tester.tap(
      find.text('Karande Traders and Distributors'),
      buttons: kSecondaryButton,
    );
    await settle(tester);
    expect(find.text('Delete'), findsOneWidget);
    expect(await allData(tester), before);
    await close(tester);
  }, variant: _desktop);

  testWidgets('companies: the summary counts what the search finds', (
    tester,
  ) async {
    await open(tester, 'companies');
    await type(tester, 'company', 'farida');
    expect(anyRow, findsOneWidget);
    expect(stat('Companies'), '1');
    await close(tester);
  }, variant: _desktop);

  testWidgets('customers: pending is a filter and a total', (tester) async {
    await open(tester, 'customers');
    expect(anyRow, findsNWidgets(3));
    expect(inRow('Meena', find.text('Collect')), findsNothing);
    expect(inRow('Ravi Kulkarni', find.text('Collect')), findsOneWidget);
    await tester.tap(find.widgetWithText(AppTableButton, 'Pending Amount'));
    await settle(tester, 4);
    expect(rowWith('Meena'), findsNothing);
    expect(rowWith('Ravi Kulkarni'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppTableButton, 'Pending Amount'));
    await settle(tester, 4);
    expect(anyRow, findsNWidgets(3));
    await close(tester);
  }, variant: _desktop);

  testWidgets('products: category, grouped view and back', (tester) async {
    await open(tester, 'products');
    expect(anyRow, findsNWidgets(4));
    expect(inRow('Umbrella', find.text('Out of Stock')), findsOneWidget);
    await tester.tap(find.widgetWithText(AppTableButton, 'All Categories'));
    await settle(tester, 4);
    await tester.tap(find.widgetWithText(MenuItemButton, 'Rain'));
    await settle(tester, 4);
    expect(anyRow, findsOneWidget);
    await tester.tap(find.text('Grouped View'));
    await settle(tester, 4);
    expect(anyRow, findsNothing);
    await tester.tap(find.text('Flat View'));
    await settle(tester, 4);
    expect(anyRow, findsOneWidget);
    await close(tester);
  }, variant: _desktop);

  for (final (page, table, letters, name) in const [
    ('expenses', 'expense', ['m', 'ms', 'mseb'], 'Electricity'),
    ('events', 'order', ['d', 'di', 'diwali'], 'Diwali boxes'),
  ]) {
    testWidgets('$page: the search keeps the cursor while it loads', (
      tester,
    ) async {
      await open(tester, page);
      for (final text in letters) {
        await type(tester, table, text);
        final field = tester.widget<EditableText>(
          find.descendant(
            of: key('$table-table-search'),
            matching: find.byType(EditableText),
          ),
        );
        expect(field.focusNode.hasFocus, isTrue);
        expect(field.controller.text, text);
      }
      expect(anyRow, findsOneWidget);
      expect(rowWith(name), findsOneWidget);
      await close(tester);
    }, variant: _desktop);
  }

  testWidgets('expenses: the total is the one of the summary', (tester) async {
    await open(tester, 'expenses');
    expect(inTotal('expense', '₹1,750.50'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppTableButton, 'All Categories'));
    await settle(tester, 4);
    await tester.tap(
      find.widgetWithText(
        MenuItemButton,
        ExpenseCategory.values.last.displayName,
      ),
    );
    await settle(tester, 8);
    expect(inTotal('expense', '₹1,250.50'), findsOneWidget);
    await type(tester, 'expense', 'nothing like this');
    expect(find.text('No Expenses Yet'), findsNothing);
    expect(find.text('No results found'), findsOneWidget);
    await close(tester);
  }, variant: _desktop);

  testWidgets('orders: totals, status and the menu of a row', (tester) async {
    await open(tester, 'events');
    expect(inTotal('order', '₹5,800.00'), findsOneWidget);
    expect(inTotal('order', '₹2,000.00'), findsOneWidget);

    Future<void> menuOf(String order) async {
      await tester.tap(inRow(order, find.byIcon(Icons.more_vert_rounded)));
      await settle(tester, 4);
    }

    await menuOf('School bags');
    await picture(tester, 'order_menu');
    expect(find.widgetWithText(MenuItemButton, 'Cancel order'), findsOneWidget);
    expect(find.widgetWithText(MenuItemButton, 'Delete'), findsOneWidget);
    await menuOf('School bags');
    // A cancelled order cannot be cancelled again.
    await menuOf('Diwali boxes');
    expect(find.widgetWithText(MenuItemButton, 'Cancel order'), findsNothing);
    await close(tester);
  }, variant: _desktop);

  testWidgets('stock: a row opens its batches, filters count', (tester) async {
    await open(tester, 'availability');
    final before = await allData(tester);
    expect(anyRow, findsNWidgets(4));
    // The arrow column has no name, so it is not in the menu.
    await tester.tap(key('stock-table-columns'));
    await settle(tester, 4);
    expect(key('stock-column-value'), findsAtLeastNWidgets(1));
    expect(key('stock-column-open'), findsNothing);
    await tester.tap(key('stock-table-columns'));
    await settle(tester, 4);
    // What is missing in the shop comes first.
    expect(
      tester.getTopLeft(find.text('Umbrella')).dy,
      lessThan(tester.getTopLeft(find.text('Product 1')).dy),
    );
    // Two lots: the oldest is named, the other counted.
    expect(inRow('Product 1', find.text('B1')), findsOneWidget);
    expect(inRow('Product 1', find.text('Exp 02/28')), findsOneWidget);
    expect(inRow('Product 1', find.text(' +1')), findsOneWidget);
    await tester.tap(find.text('Product 1'));
    await settle(tester, 4);
    expect(find.text('Batch 2 · Acme'), findsOneWidget);
    expect(find.textContaining('B1 · Exp 02/28'), findsOneWidget);
    expect(find.text('+ Add stock'), findsOneWidget);
    await picture(tester, 'stock_open');
    await tester.tap(find.text('Product 1'));
    await settle(tester, 4);
    expect(find.text('+ Add stock'), findsNothing);
    await tester.tap(find.text('Out of Stock  1'));
    await settle(tester, 4);
    expect(anyRow, findsOneWidget);
    expect(await allData(tester), before);
    await close(tester);
  }, variant: _desktop);

  testWidgets('return history: totals, and a row shows its items', (
    tester,
  ) async {
    PurchaseReturn back(String id, String supplier, List<double> rates) =>
        PurchaseReturn(
          id: id,
          supplierId: id,
          supplierName: supplier,
          returnDate: DateTime(2026, 12, id == 'a' ? 20 : 10),
          totalAmount: rates.fold(0, (sum, rate) => sum + 2 * rate),
          reason: id == 'a' ? 'Broken' : '',
          items: [
            for (final (i, rate) in rates.indexed)
              PurchaseReturnItem(
                id: '$i',
                batchId: '$i',
                productId: '$i',
                productName: 'Lamp $i',
                quantity: 2,
                rate: rate,
                amount: 2 * rate,
              ),
          ],
          createdAt: DateTime(2026, 12),
          updatedAt: DateTime(2026, 12),
        );
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: shot,
          child: PurchaseReturnTable(
            returns: [
              back('a', 'Sunil', [100, 50, 25, 10]),
              back('b', 'Mahesh', [500]),
            ],
            isLoading: false,
            localizations: AppLocalizations.of('English'),
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await settle(tester, 4);
    expect(inTotal('purchase_return', '₹1,370.00'), findsOneWidget);
    expect(find.text('2.0 × ₹10.00'), findsNothing);
    await tester.tap(find.text('Sunil'));
    await settle(tester, 2);
    // Every item, where the card stops after three.
    expect(find.text('2.0 × ₹10.00'), findsOneWidget);
    await picture(tester, 'return_history');
    await tester.tap(find.text('Sunil'));
    await settle(tester, 2);
    expect(find.text('2.0 × ₹10.00'), findsNothing);
  }, variant: _desktop);

  testWidgets('the row buttons stay in view in a smaller window', (
    tester,
  ) async {
    for (final (page, icon, size) in const [
      ('invoices', Icons.print_rounded, Size(990, 640)),
      ('expenses', Icons.edit_outlined, Size(990, 640)),
      ('customers', Icons.swap_horiz_rounded, Size(990, 640)),
      ('events', Icons.more_vert_rounded, Size(1280, 720)),
      ('suppliers', Icons.swap_horiz_rounded, Size(1280, 720)),
    ]) {
      await open(tester, page, size: size);
      expect(
        tester.getRect(find.byIcon(icon).first).right,
        lessThan(size.width - 16),
        reason: page,
      );
      await close(tester);
    }
  }, variant: _desktop);

  testWidgets('a narrow window keeps the cards', (tester) async {
    for (final page in _pages.keys) {
      await open(tester, page, size: const Size(900, 800));
      expect(
        find.byWidgetPredicate((w) => w is AppDataTable),
        findsNothing,
        reason: page,
      );
      await closeApp(tester);
      FlutterError.onError = old;
      tester.takeException();
    }
  }, variant: _desktop);

}
