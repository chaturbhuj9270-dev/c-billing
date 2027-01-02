// Barcode at the end of a printed bill, and opening the bill by scanning it.
// Feature: bill-barcode. Scanning only finds and shows: no bill, stock or
// ledger row may change.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/printing/formatters/esc_pos_bill_formatter.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/models/printer_models.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/bill_barcode.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'support/app_tour_shop.dart';

const _out = String.fromEnvironment('OUT');
final _desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
final _shop = Shop(
  id: 't',
  shopName: 'Shreedatta Medical',
  ownerName: 'Owner',
  address: 'Newasa Phata',
  phone: '9999999999',
  upiId: 'shop@upi',
  bankName: 'Bank of Maharashtra',
  accountNumber: '1234567890',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late final bills = BillOfflineController.instance;
  late BillEntity old;

  setUpAll(() async {
    await startShop();
    old = await bills.addBill(
      customerName: 'Ravi Kulkarni',
      items: [
        BillItemEmbedded(
          itemId: 'a',
          productId: 'local_1',
          productName: 'Product 1',
          purchasePrice: 50,
          sellingPrice: 100,
          quantity: 2,
          subtotal: 200,
        ),
      ],
      totalQuantity: 2,
      totalAmount: 200,
      finalAmount: 200,
      paidAmount: 200,
      billDate: DateTime(2026, 11, 3, 10),
    );
    // Made long ago, so it is not in the list that opens on today.
    old = old.copyWith(createdAt: DateTime(2026, 11, 3, 10, 20, 30, 456));
    await LocalDatabase.instance.db.saveBill(old);
    if (_out.isNotEmpty) await loadIcons();
  });
  tearDownAll(endShop);

  String codeOf(BillEntity b) => BillBarcode.encode(b.createdAt);

  group('code', () {
    test('gives the second of the bill back', () {
      for (final t in [
        DateTime(2026, 12, 31, 23, 59, 59, 999),
        DateTime(2027, 1, 2, 0, 0, 1),
        DateTime(2045, 6, 1, 12),
      ]) {
        final code = BillBarcode.encode(t);
        final second = DateTime(
          t.year, t.month, t.day, t.hour, t.minute, t.second,
        );
        expect(BillBarcode.decode(code), second);
        expect(BillBarcode.decode(' ${code.toLowerCase()} '), second);
      }
    });

    test('other codes and texts are not bills', () {
      for (final text in [
        '', 'CB', 'CB123456', 'CB999999', '8901234567890', '12',
        'Ravi Kulkarni', 'CBILLING', 'BILL-20261103-1', 'CB-SK4F2A',
      ]) {
        expect(BillBarcode.decode(text), isNull, reason: text);
      }
    });
  });

  test('finds the saved bill by code and by number', () async {
    final code = codeOf(old);
    final number = Bill.fromBillEntity(old).billNumber;
    for (final text in [code, code.toLowerCase(), number, ' $number ']) {
      expect([for (final b in await bills.findBillsByCode(text)) b.id], [
        old.id,
      ], reason: text);
    }
    expect(
      [for (final b in await bills.searchBills(code)) b.id],
      [old.id],
    );
    final next = old.createdAt.add(const Duration(seconds: 1));
    expect(await bills.findBillsByCode(BillBarcode.encode(next)), isEmpty);
    // The id of this bill with another date is not this bill.
    expect(await bills.findBillsByCode('BILL-20200101-${old.id}'), isEmpty);
    expect(await bills.findBillsByCode('Ravi'), isEmpty);
  });

  test('the code stays the same on another device and after a return', () {
    final copy = BillEntity.fromServer({...old.toSyncPayload(), 'id': 'srv'})
      ..id = 977;
    expect(codeOf(copy), codeOf(old));
    expect(
      Bill.fromBillEntity(copy).billNumber,
      isNot(Bill.fromBillEntity(old).billNumber),
    );
    final returned = old.copyWith(returnStatus: true, updatedAt: DateTime.now());
    expect(codeOf(returned), codeOf(old));
  });

  test('a deleted bill is not found', () async {
    final gone = await bills.addBill(
      items: const [],
      totalQuantity: 0,
      totalAmount: 0,
      finalAmount: 0,
    );
    final moved = gone.copyWith(
      createdAt: DateTime(2026, 5, 5, 5, 5, 5),
      syncStatus: BillSyncStatus.deleted,
    );
    await LocalDatabase.instance.db.saveBill(moved);
    expect(await bills.findBillsByCode(codeOf(moved)), isEmpty);
    await LocalDatabase.instance.db.deleteBillById(moved.id);
  });

  group('print', () {
    test('only a saved bill has the barcode', () {
      final bill = Bill.fromBillEntity(old);
      final data = PrintBillData.fromBill(bill);
      expect(data.barcode, codeOf(old));
      expect(data.withTotalDue(5).barcode, data.barcode);
      expect(data.withItems(const []).barcode, data.barcode);
      expect(
        PrintBillData.fromBill(
          buildDraftBillForPaymentQr(
            finalAmount: 1,
            totalAmount: 1,
            totalQuantity: 1,
          ),
        ).barcode,
        isNull,
      );
    });

    for (final (paper, width) in [
      (PosPaperSize.mm58, 2),
      (PosPaperSize.mm80, 3),
    ]) {
      test('Bluetooth ${paper.name}: last thing on the bill', () async {
        final data = PrintBillData.fromBill(Bill.fromBillEntity(old));
        final bytes = await EscPosBillFormatter(
          paperSize: paper,
        ).generateBillBytes(billData: data, shopDetails: _shop);
        final text = String.fromCharCodes(bytes);
        final code = data.barcode!;
        final bars = text.indexOf('\x1Dk\x49${String.fromCharCode(10)}{B$code');
        expect(bars, greaterThan(text.indexOf('THANK YOU')));
        expect(text.lastIndexOf(code), greaterThan(bars));
        expect(text, contains('\x1Dw${String.fromCharCode(width)}'));
      });
    }

    for (final format in ['pos', 'normal']) {
      testWidgets('PDF $format stays on one page', (tester) async {
        await tester.runAsync(() async {
          final bill = Bill.fromBillEntity(old);
          final base = PrintBillData.fromBill(bill);
          final doc = format == 'pos'
              ? await PdfBillService().generateBillPdf(
                  billData: base, shopDetails: _shop)
              : await PdfBillService().generateNormalBillPdf(
                  billData: base, shopDetails: _shop);
          final bytes = await doc.save();
          expect(doc.document.pdfPageList.pages, hasLength(1));
          if (_out.isNotEmpty) {
            await File('$_out/bill_$format.pdf').writeAsBytes(bytes);
            await File('$_out/code.txt').writeAsString(base.barcode!);
          }
        });
      });
    }
  });

  Future<void> open(WidgetTester tester, String page, {bool phone = false}) async {
    await openApp(
      tester,
      phone: phone,
      size: phone ? const Size(390, 844) : const Size(1440, 900),
      language: 'English',
      dark: false,
    );
    await AppTour.instance.openForTest(page);
    await settle(tester, 16);
  }

  Future<void> picture(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await (await boundary.toImage()).toByteData(
        format: ui.ImageByteFormat.png,
      );
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  final details = find.text('Change this bill');

  testWidgets('Invoices: the button asks for a code and opens the bill', (
    tester,
  ) async {
    await open(tester, 'invoices');
    final before = await allData(tester);
    await tester.tap(find.byKey(const ValueKey('bill-scan')));
    await settle(tester, 6);
    final field = find.byKey(const ValueKey('bill-scan-code'));
    expect(
      tester.widget<TextField>(field).focusNode!.hasFocus,
      isTrue,
      reason: 'a USB reader types at once',
    );
    await tester.enterText(field, 'CBZZZZZ1');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester, 6);
    expect(find.textContaining('No bill found with this code'), findsOneWidget);
    await picture(tester, 'scan');
    await tester.enterText(field, codeOf(old));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester, 10);
    expect(field, findsNothing);
    expect(details, findsOneWidget);
    expect(find.text('Ravi Kulkarni'), findsWidgets);
    await picture(tester, 'details');
    expect(await allData(tester), before);
    await closeApp(tester);
  }, variant: _desktop);

  testWidgets('Invoices: a scan into the search box opens an old bill', (
    tester,
  ) async {
    await open(tester, 'invoices');
    await picture(tester, 'invoices');
    await tester.enterText(
      find.byKey(const ValueKey('invoice-table-search')),
      codeOf(old),
    );
    await settle(tester, 12);
    expect(details, findsOneWidget);
    await closeApp(tester);
  }, variant: _desktop);

  testWidgets('phone: the camera window also takes a typed code', (
    tester,
  ) async {
    await open(tester, 'invoices', phone: true);
    await picture(tester, 'phone_invoices');
    await tester.tap(find.byKey(const ValueKey('bill-scan')));
    await settle(tester, 8);
    await picture(tester, 'phone_scan');
    // The camera sees a bill that is not here yet, and sees it again later.
    void see(String code) => tester
        .widget<MobileScanner>(find.byType(MobileScanner))
        .onDetect!(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
    final box = find.byKey(const ValueKey('bill-scan-code'));
    see('CBZZZZZ1');
    await settle(tester, 6);
    expect(find.textContaining('No bill found with this code'), findsOneWidget);
    await tester.enterText(box, '');
    see('CBZZZZZ1');
    expect(tester.widget<TextField>(box).controller!.text, isEmpty);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 3100)),
    );
    see('CBZZZZZ1');
    expect(tester.widget<TextField>(box).controller!.text, 'CBZZZZZ1');
    await settle(tester, 6);
    await tester.enterText(box, codeOf(old).toLowerCase());
    await tester.tap(find.byKey(const ValueKey('bill-scan-open')));
    await settle(tester, 12);
    expect(find.textContaining('Bill Details · '), findsOneWidget);
    await closeApp(tester);
    tester.takeException();
  });

  testWidgets('Billing: a scanned bill opens, the new bill stays empty', (
    tester,
  ) async {
    await open(tester, 'billing');
    final before = await allData(tester);
    final field = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          '${w.decoration?.hintText}'.toLowerCase().contains('scan barcode'),
    );
    expect(field, findsOneWidget);
    await tester.enterText(field, codeOf(old));
    await settle(tester, 20);
    expect(details, findsOneWidget);
    expect(await allData(tester), before);
    await closeApp(tester);
  }, variant: _desktop);
}
