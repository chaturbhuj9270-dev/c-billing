// Item lines of the web / desktop bill. Feature: desktop-web-shell.
// Editing a line may change quantity, price and amount, and nothing else.
import 'dart:io';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_items_desktop_table.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BillItem _item({
  double price = 30,
  double qty = 2,
  String unit = 'pcs',
  String? sellUnit,
  int unitsPerPack = 1,
}) => BillItem(
  id: '1',
  billId: 'b',
  productId: 'p1',
  productName: 'Paracetamol',
  purchasePrice: 20,
  sellingPrice: price,
  quantity: qty,
  subtotal: price * qty,
  cgstPercent: 6,
  sgstPercent: 6,
  unit: unit,
  sellUnit: sellUnit,
  unitsPerPack: unitsPerPack,
  innerUnit: 'Strip',
  baseQtyPerInner: 10,
  batchLocalId: 7,
  batchNumber: 'PC2417',
  expiryDate: '2028-08-31',
  mrp: 32,
  drugSchedule: 'H1',
  employeeToken: 4,
);

final _product = Product(
  id: 'p1',
  indexNo: 1,
  name: 'Paracetamol',
  companyName: '',
  category: '',
  purchasePrice: 20,
  salesPrice: 30,
  currentStock: 50,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  late List<BillItem> items;
  late int changes;

  Future<void> show(
    WidgetTester tester,
    BillItem item, {
    double width = 820,
    bool allColumns = false,
    List<String>? messages,
  }) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    items = [item];
    changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: StatefulBuilder(
              builder: (context, setState) => BillItemsDesktopTable(
                items: items,
                products: [_product],
                availableBatches: const [],
                localizations: AppLocalizations.of('English'),
                showGst: allColumns,
                showEmployeeToken: allColumns,
                onClear: () {},
                showSnackbar: (text, {isError = false, kind}) => messages?.add(text),
                onItemsChanged: (next) => setState(() {
                  items = next;
                  changes++;
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void expectRestKept() {
    final it = items.single;
    expect(it.batchLocalId, 7);
    expect(it.batchNumber, 'PC2417');
    expect(it.expiryDate, '2028-08-31');
    expect(it.innerUnit, 'Strip');
    expect(it.baseQtyPerInner, 10);
    expect(it.mrp, 32);
    expect(it.drugSchedule, 'H1');
    expect(it.employeeToken, 4);
    expect(it.purchasePrice, 20);
    expect(it.cgstPercent, 6);
  }

  final priceField = find.byType(TextField).last;

  testWidgets('batch and expiry are shown under the name', (tester) async {
    await show(tester, _item());
    expect(
      find.textContaining('Batch PC2417', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('08/2028', findRichText: true), findsOneWidget);
  });

  testWidgets('a new price changes only price and amount', (tester) async {
    await show(tester, _item());
    await tester.enterText(priceField, '45.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(items.single.sellingPrice, 45.5);
    expect(items.single.quantity, 2);
    expect(items.single.subtotal, 91);
    expectRestKept();
  });

  testWidgets('a zero price is refused and the old one shown again', (
    tester,
  ) async {
    await show(tester, _item());
    await tester.enterText(priceField, '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, 0);
    expect(tester.widget<TextField>(priceField).controller!.text, '30.00');
  });

  testWidgets('minus changes only quantity and amount', (tester) async {
    await show(tester, _item());
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    expect(items.single.quantity, 1);
    expect(items.single.subtotal, 30);
    expectRestKept();
  });

  testWidgets('visiting the price without editing never rounds it', (
    tester,
  ) async {
    await show(tester, _item(price: 33.3333));
    await tester.tap(priceField);
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(changes, 0);
    expect(items.single.sellingPrice, 33.3333);
  });

  testWidgets('a line in Feet can be filled up to the limit it shows', (
    tester,
  ) async {
    // 50 Meter in stock = 164.042 Feet, which is 50.0000016 Meter.
    final messages = <String>[];
    await show(
      tester,
      BillItem.create(
        productId: _product.id,
        productName: 'Cable',
        sellingPrice: 15,
        quantity: 0.3048,
        unit: 'Meter',
        sellUnit: 'Feet',
        innerUnit: 'Feet',
        baseQtyPerInner: 0.3048,
      ),
      messages: messages,
    );
    final qtyField = find.byType(TextField).first;
    await tester.enterText(qtyField, '164.042');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(items.single.quantity, closeTo(50, 1e-9));
    expect(messages, isEmpty);
    // Less than one more Feet left: plus names the limit in Feet.
    await tester.enterText(qtyField, '163.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(items.single.quantity, closeTo(163.5 * 0.3048, 1e-9));
    expect(messages.single, contains('164.042 Feet'));
  });

  testWidgets('all columns fit in the narrowest desktop bill', (tester) async {
    await show(tester, _item(), width: 560, allColumns: true);
    expect(tester.takeException(), isNull);
  });

  test('pieces: a weighed line is one piece', () {
    expect(
      billItemsPieceCount([
        _item(),
        _item(qty: 1.25, unit: 'kg', sellUnit: 'kg'),
      ]),
      '3',
    );
  });

  test('cash received is never used outside its own box', () {
    final page = File(
      'lib/features/billing/presentation/pages/billing_page.dart',
    ).readAsStringSync();
    // Declared, disposed, cleared with the bill, read once and shown once.
    expect('_cashTenderedController'.allMatches(page).length, 5);
  });
}
