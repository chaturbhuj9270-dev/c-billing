// Bill details of the web and desktop app. Feature: bill-details.
// It only shows the stored bill and passes on what was pressed.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_details_desktop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = String.fromEnvironment('OUT');

BillItem _item(String name, double qty, double price, String unit,
        {double returned = 0}) =>
    BillItem(
      id: name,
      billId: '38',
      productId: name,
      productName: name,
      purchasePrice: 1,
      sellingPrice: price,
      quantity: qty,
      subtotal: qty * price,
      returnedQuantity: returned,
      unit: unit,
      sellUnit: unit,
    );

Bill _bill({
  double returned = 0,
  double paid = 285,
  double pending = 0,
  double discount = 0,
  List<BillExtraCharge> extra = const [],
}) => Bill(
  id: '38',
  localId: 38,
  customerName: 'Virat Banakar',
  customerContact: '9850345256',
  items: [
    _item('TOSSEX DMR', 1, 210, 'bottle'),
    _item('Tooth brush', 3, 25, 'items', returned: returned),
  ],
  totalQuantity: 4,
  totalAmount: 285,
  discountAmount: discount,
  discountPercent: discount / 2.85,
  extraCharges: extra,
  finalAmount: 285 - discount + extra.fold(0.0, (t, c) => t + c.amount),
  billDate: DateTime(2027, 1, 2, 10, 4),
  createdAt: DateTime(2027, 1, 2, 10, 4),
  updatedAt: DateTime(2027, 1, 2, 10, 4),
  paidAmount: paid,
  pendingAmount: pending,
  paymentStatus: pending > 0 ? PaymentStatus.partiallyPaid : PaymentStatus.paid,
  notes: extra.isEmpty ? null : 'Deliver in the evening',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // The real letters: the ones of the test are much wider.
    await _loadFonts();
  });
  final shot = GlobalKey();
  late List<String> pressed;

  Future<void> show(
    WidgetTester tester,
    Bill bill, {
    String language = 'English',
    Size size = const Size(1300, 775),
    bool dark = false,
    bool canReturn = true,
    double refund = 0,
  }) async {
    pressed = [];
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: RepaintBoundary(
          key: shot,
          child: Material(
            child: BillDetailsDesktop(
              bill: bill,
              printData: PrintBillData.fromBill(bill),
              cashRefund: refund,
              includeReturnsInPrint: true,
              onIncludeReturnsChanged: (_) => pressed.add('print'),
              onClose: () => pressed.add('close'),
              onQr: () => pressed.add('qr'),
              onPreview: () => pressed.add('preview'),
              onReturn: canReturn ? () => pressed.add('return') : null,
              onReplace: canReturn ? () => pressed.add('replace') : null,
              localizations: AppLocalizations.of(language),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> picture(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/images/app_logo.png'),
        shot.currentContext!,
      );
    });
    await tester.pump();
    await tester.runAsync(() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await (await boundary.toImage()).toByteData(
        format: ui.ImageByteFormat.png,
      );
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  testWidgets('a paid bill', (tester) async {
    await show(tester, _bill());
    for (final text in [
      'BILL-20270102-38', 'Paid', '02 Jan 2027, 10:04 AM', '2 products, 4 units',
      '1 bottle', '3 items', '₹75.00', 'Virat Banakar', '98503 45256',
      'Sales return', 'Replace products', 'Final amount', 'Scan QR',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Subtotal, final amount, paid amount.
    expect(find.text('₹285.00'), findsNWidgets(3));
    expect(find.text('Bill total'), findsNothing);
    await picture(tester, 'd_paid');
  });

  testWidgets('discount and charges lead to the bill total', (tester) async {
    await show(
      tester,
      _bill(
        discount: 28.5,
        paid: 100,
        pending: 206.5,
        extra: [BillExtraCharge(id: 'l', label: 'Labour', amount: 50)],
      ),
    );
    expect(find.text('Labour'), findsOneWidget);
    expect(find.text('-₹28.50'), findsOneWidget);
    expect(find.text('₹306.50'), findsNWidgets(2));
    expect(find.text('₹206.50'), findsOneWidget);
    expect(find.text('Partial payment'), findsOneWidget);
    expect(find.text('Deliver in the evening'), findsOneWidget);
    await picture(tester, 'd_pending');
  });

  testWidgets('a return shows what is left and the refund', (tester) async {
    await show(tester, _bill(returned: 1, paid: 260), refund: 25);
    expect(find.text('Final payable'), findsOneWidget);
    expect(find.text('₹260.00'), findsOneWidget);
    expect(find.text('-₹25.00'), findsNWidgets(2));
    expect(find.text('Partial return'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    expect(pressed, ['print']);
    await picture(tester, 'd_return');
  });

  testWidgets('buttons and their keys do the same', (tester) async {
    await show(tester, _bill());
    for (final text in [
      'Scan QR', 'Preview bill', 'Sales return', 'Replace products',
    ]) {
      await tester.tap(find.text(text));
    }
    expect(pressed, ['qr', 'preview', 'return', 'replace']);
    pressed.clear();
    for (final key in [
      LogicalKeyboardKey.keyQ,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyR,
      LogicalKeyboardKey.keyE,
    ]) {
      // A person's pace, on the real clock.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 130)),
      );
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 130));
    }
    expect(pressed, ['qr', 'preview', 'return', 'replace']);
  });

  testWidgets('a barcode scanned here presses nothing', (tester) async {
    await show(tester, _bill());
    for (final key in [
      LogicalKeyboardKey.keyR,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.keyP,
      LogicalKeyboardKey.keyQ,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump(const Duration(seconds: 1));
    expect(pressed, isEmpty);
  });

  testWidgets('nothing left to return: no change buttons', (tester) async {
    await show(tester, _bill(returned: 3, paid: 210), canReturn: false);
    expect(find.text('Change this bill'), findsNothing);
  });

  for (final language in ['English', 'Hindi', 'Marathi']) {
    for (final dark in [false, true]) {
      testWidgets('fits the smallest window in $language, dark $dark', (
        tester,
      ) async {
        await show(
          tester,
          _bill(returned: 1, paid: 100, pending: 160, discount: 1),
          language: language,
          dark: dark,
          size: const Size(920, 560),
        );
        await picture(tester, 'd_${language}_$dark');
      });
    }
  }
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
