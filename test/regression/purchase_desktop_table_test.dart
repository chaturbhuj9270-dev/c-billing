// Purchase list of wide desktop windows, as a table. Feature: purchase-list.
// The table only shows: its amounts must equal the summary and the cards.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_desktop_table.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_filter_widget.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_list_widget.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('OUT');

PurchaseBatchEntity _batch(
  int id,
  String name, {
  String company = 'Cipla',
  double qty = 50,
  double price = 10,
  double returned = 0,
  String unit = 'tablets',
}) {
  final day = DateTime(2026, 12, 30, 22, 5).subtract(Duration(days: id));
  return PurchaseBatchEntity(
    productId: 'p$id',
    productName: name,
    companyName: company,
    productUniqueKey: name.toLowerCase(),
    purchasePrice: price,
    sellingPrice: price * 2,
    quantityPurchased: qty,
    quantityRemaining: qty - returned,
    quantityReturned: returned,
    purchaseDate: day,
    supplierName: id.isEven ? 'Mahesh Karande' : 'Nagesh Chavan',
    unit: unit,
    batchNumber: id == 1 ? 'AZ-102' : null,
    expiryDate: id == 1 ? DateTime(2027, 3, 31) : null,
    syncStatus: id == 3 ? BatchSyncStatus.updated : BatchSyncStatus.synced,
    createdAt: day,
    updatedAt: day,
  )..id = id;
}

final _shop = [
  _batch(1, 'Azee 500', company: 'Zydus life science', price: 9),
  _batch(2, 'Lignocaine injection ip 2%', price: 9.5),
  _batch(3, 'Tooth brush', company: 'Colgate', price: 15, unit: 'items'),
  _batch(4, 'Betacap 10', price: 2, returned: 20),
  _batch(5, 'Digital thermometer', company: '', qty: 20, price: 240),
];

void main() {
  late List<int> opened;
  late List<int> menus;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(
    WidgetTester tester, {
    List<PurchaseBatchEntity>? purchases,
    Map<int, double> invoices = const {},
    double width = 1052,
    String language = 'English',
    Brightness brightness = Brightness.light,
  }) async {
    opened = [];
    menus = [];
    var query = '';
    final all = purchases ?? _shop;
    tester.view.physicalSize = Size(width, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: RepaintBoundary(
            key: const ValueKey('picture'),
            child: StatefulBuilder(
              builder: (context, setState) => PurchaseDesktopTable(
                purchases: searchPurchases(all, query),
                invoiceTotalsByBatchId: invoices,
                localizations: AppLocalizations.of(language),
                isLoading: false,
                filters: PurchaseFilterWidget(
                  toolbar: true,
                  selectedDateFilter: PurchaseDateFilter.all,
                  selectedSupplierId: null,
                  suppliers: const [],
                  onDateFilterChanged: (_) {},
                  onSupplierChanged: (_) {},
                  supplierLabel: AppLocalizations.of(language).allSuppliers,
                ),
                emptyState: const Text('nothing'),
                filterKey: query,
                searchQuery: query,
                onSearchChanged: (q) => setState(() => query = q),
                onRefresh: () async {},
                onPurchaseTap: (p) => opened.add(p.id),
                onPurchaseMenu: (p) => menus.add(p.id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> picture(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(
            find.byKey(const ValueKey('picture')),
          )
          .toImage(pixelRatio: 1.5);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Finder row(int id) => find.byKey(ValueKey('purchase-row-$id'));
  Finder sort(String column) => find.byKey(ValueKey('purchase-sort-$column'));
  final total = find.byKey(const ValueKey('purchase-table-total'));
  Finder inTotal(String text) =>
      find.descendant(of: total, matching: find.text(text));
  List<int> order(WidgetTester tester, Iterable<int> ids) =>
      ids.toList()..sort(
        (a, b) => tester
            .getTopLeft(row(a))
            .dy
            .compareTo(tester.getTopLeft(row(b)).dy),
      );

  testWidgets('a linked invoice total is shown, as on the cards', (
    tester,
  ) async {
    await show(tester, invoices: {1: 504});
    Finder cell(int id, String text) =>
        find.descendant(of: row(id), matching: find.text(text));
    expect(cell(1, '₹504.00'), findsOneWidget);
    expect(cell(1, '₹10.08'), findsOneWidget);
    expect(cell(5, '₹4,800.00'), findsOneWidget);
    // 504 + 475 + 750 + 100 + 4800
    expect(inTotal('₹6,629.00'), findsOneWidget);
    expect(inTotal('220'), findsOneWidget);
    expect(find.text('Partial Return'), findsOneWidget);
    expect(cell(1, 'AZ-102'), findsOneWidget);
    expect(cell(1, 'Exp 03/27'), findsOneWidget);
    expect(cell(2, '—'), findsOneWidget);
    await picture(tester, 'table');
  });

  testWidgets('kilograms and pieces are not added up', (tester) async {
    await show(
      tester,
      purchases: [
        _batch(1, 'Rice', unit: 'kg', qty: 2.5),
        _batch(2, 'Soap', unit: 'items'),
      ],
    );
    expect(inTotal('—'), findsOneWidget);
  });

  testWidgets('headings sort and turn the order around', (tester) async {
    await show(tester);
    expect(order(tester, [1, 2, 3, 4, 5]), [1, 2, 3, 4, 5]);
    await tester.tap(sort('date'));
    await tester.pump();
    expect(order(tester, [1, 2, 3, 4, 5]), [5, 4, 3, 2, 1]);
    await tester.tap(sort('amount'));
    await tester.pump();
    expect(order(tester, [1, 2, 3, 4, 5]), [5, 3, 2, 1, 4]);
    await tester.tap(sort('product'));
    await tester.pump();
    expect(order(tester, [1, 2, 3, 4, 5]), [1, 4, 5, 2, 3]);
  });

  testWidgets('a row opens, a right click shows its menu', (tester) async {
    await show(tester);
    await tester.tap(find.text('Tooth brush'));
    await tester.tap(find.text('Betacap 10'), buttons: kSecondaryButton);
    await tester.longPress(find.text('Azee 500'));
    expect(opened, [3]);
    expect(menus, [4, 1]);
  });

  testWidgets('ticked rows are added up and nothing is opened', (tester) async {
    await show(tester);
    Finder tick(int id) =>
        find.descendant(of: row(id), matching: find.byType(Checkbox));
    await tester.tap(tick(1));
    await tester.tap(tick(3));
    await tester.pump();
    expect(find.text('2 selected · ₹1,200.00'), findsOneWidget);
    expect(opened, isEmpty);
    await picture(tester, 'selected');
    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(find.text('Showing 5 of 5 purchases'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.text('5 selected · ₹6,575.00'), findsOneWidget);
  });

  testWidgets('search finds product and company, and the total follows', (
    tester,
  ) async {
    await show(tester);
    final field = find.byKey(const ValueKey('purchase-table-search'));
    await tester.enterText(field, 'cipla');
    await tester.pump();
    expect(row(2), findsOneWidget);
    expect(row(1), findsNothing);
    expect(inTotal('₹575.00'), findsOneWidget);
    await tester.enterText(field, 'zzz');
    await tester.pump();
    expect(find.text('nothing'), findsOneWidget);
  });

  testWidgets('pages hold 50 rows, the total counts all', (tester) async {
    await show(
      tester,
      purchases: [for (var i = 1; i <= 120; i++) _batch(i, 'Product $i')],
    );
    expect(find.text('Page 1 of 3'), findsOneWidget);
    expect(inTotal('₹60,000.00'), findsOneWidget);
    final next = find.byKey(const ValueKey('purchase-page-next'));
    await tester.tap(next);
    await tester.pump();
    expect(row(51), findsOneWidget);
    await tester.tap(next);
    await tester.pump();
    expect(find.text('Showing 20 of 120 purchases'), findsOneWidget);
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    // Another filter starts at page 1 again.
    await tester.enterText(
      find.byKey(const ValueKey('purchase-table-search')),
      'product 1',
    );
    await tester.pump();
    expect(row(1), findsOneWidget);
  });

  testWidgets('hidden columns and compact rows are remembered', (tester) async {
    await show(tester);
    await tester.tap(find.byKey(const ValueKey('purchase-table-compact')));
    await tester.tap(find.byKey(const ValueKey('purchase-table-columns')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('purchase-column-company')).first);
    // Product and amount always stay.
    await tester.tap(
      find.byKey(const ValueKey('purchase-column-amount')).first,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await show(tester);
    expect(sort('company'), findsNothing);
    expect(sort('amount'), findsOneWidget);
    expect(tester.getSize(row(1)).height, lessThan(45));
    await picture(tester, 'compact');
  });

  for (final language in ['English', 'Hindi', 'Marathi']) {
    for (final width in [700.0, 930.0, 1600.0]) {
      testWidgets('fits $width wide in $language', (tester) async {
        await show(tester, width: width, language: language);
        expect(tester.takeException(), isNull);
        expect(row(1), findsOneWidget);
        await picture(tester, '$language-${width.toInt()}');
      });
    }
  }

  testWidgets('dark theme', (tester) async {
    await show(tester, brightness: Brightness.dark);
    expect(tester.takeException(), isNull);
    await picture(tester, 'dark');
  });

  test('weight units of the summary are unchanged', () {
    expect(PurchaseSummaryWidget.isWeightUnit('Kg'), isTrue);
    expect(PurchaseSummaryWidget.isWeightUnit('Tablet'), isFalse);
  });

  setUpAll(() async {
    if (_out.isEmpty) return;
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });
}

Future<void> _loadFonts() async {
  final manifest = await rootBundle.loadStructuredData(
    'FontManifest.json',
    (s) async => s,
  );
  for (final m in RegExp(
    r'\{"family":"([^"]+)","fonts":\[(.*?)\]\}',
  ).allMatches(manifest)) {
    final loader = FontLoader(m[1]!);
    for (final a in RegExp(r'"asset":"([^"]+)"').allMatches(m[2]!)) {
      loader.addFont(rootBundle.load(a[1]!));
    }
    await loader.load();
  }
}
