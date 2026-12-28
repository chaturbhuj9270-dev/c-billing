// Regression guard: bill PDFs open quickly, never come out blank, and never
// fail because of a bad shop image. Feature: print-formats.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/report_branding_footer.dart';
import 'package:c_billing/core/printing/services/customer_due_resolver.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/core/printing/shop_print_images.dart';
import 'package:c_billing/features/event_order/data/services/event_order_pdf_service.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

const _shop = Shop(id: 's', shopName: 'Test Medical', address: 'Road', phone: '9');

PrintBillData _bill(int count) => PrintBillData(
  billNumber: 'B1',
  dateTime: DateTime(2026),
  items: [
    for (var i = 0; i < count; i++)
      PrintBillItem(name: 'Item $i', quantity: 1, rate: 10, amount: 10),
  ],
  subtotal: 10.0 * count,
  grandTotal: 10.0 * count,
  paidAmount: 0,
  pendingAmount: 10.0 * count,
);

EventOrder _order(int count) => EventOrder(
  id: 'e',
  orderType: OrderType.event,
  customerName: 'Asha',
  customerContact: '9',
  orderName: 'Wedding',
  eventDate: DateTime(2026),
  items: [
    for (var i = 0; i < count; i++)
      OrderItem(
        id: '$i',
        productId: '$i',
        productName: 'Chair $i',
        quantity: 1,
        rate: 10,
        subtotal: 10,
        total: 10,
      ),
  ],
  totalAmount: 10.0 * count,
  remainingAmount: 10.0 * count,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<({int pages, int bytes})> _save(pw.Document pdf) async {
  final bytes = await pdf.save();
  return (pages: pdf.document.pdfPageList.pages.length, bytes: bytes.length);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CustomerDueResolver.debugLookup = (_) async => null;
    ReportBrandingFooter.debugReset();
  });
  tearDown(() => CustomerDueResolver.debugLookup = null);

  group('long documents continue on more pages instead of printing blank', () {
    test('Normal A4 bill', () async {
      final service = PdfBillService();
      Future<({int pages, int bytes})> build(int n) async => _save(
        await service.generateNormalBillPdf(
          billData: _bill(n),
          shopDetails: _shop,
        ),
      );
      final short = await build(5);
      final long = await build(100);
      expect(short.pages, 1);
      expect(long.pages, greaterThan(1));
      // A page whose content overflowed held nothing at all.
      expect(long.bytes, greaterThan(short.bytes));
    });

    test('event order A4 invoice', () async {
      Future<int> pages(int n) async => (await _save(
        await EventOrderPdfService().generateA4EventOrderPdf(
          order: _order(n),
          shopDetails: _shop,
        ),
      )).pages;
      expect(await pages(5), 1);
      expect(await pages(120), greaterThan(2));
    });

    test(
      'POS receipt printed on A4 paper; a paper roll stays one page',
      () async {
        Future<int> pages(int n, [PdfPageFormat? format]) async => (await _save(
          await PdfBillService().generateBillPdf(
            billData: _bill(n),
            shopDetails: _shop,
            pageFormat: format,
          ),
        )).pages;
        expect(await pages(5, PdfPageFormat.a4), 1);
        expect(await pages(100, PdfPageFormat.a4), greaterThan(1));
        expect(await pages(100), 1);
      },
    );
  });

  test('the branding logo does not bloat the A4 file', () async {
    final saved = await _save(
      await PdfBillService().generateNormalBillPdf(
        billData: _bill(3),
        shopDetails: _shop,
      ),
    );
    expect(saved.bytes, lessThan(200 * 1024)); // was 1.8 MB
  });

  group('shop images', () {
    final logo = File('assets/images/app_logo.png').readAsBytesSync();

    test('unreadable images are skipped and the bill still prints', () async {
      final shop = _shop.copyWith(
        shopLogoBase64: base64Encode(utf8.encode('not an image')),
        setShopLogoBase64: true,
        qrCodeBase64: 'zzz',
        setQrCodeBase64: true,
      );
      final ready = await ShopPrintImages.prepare(shop);
      expect(ready.shopLogoBase64, isNull);
      expect(ready.qrCodeBase64, isNull);
      expect(ready.shopName, shop.shopName);
      for (final pdf in [
        await PdfBillService().generateNormalBillPdf(
          billData: _bill(1),
          shopDetails: shop,
        ),
        await PdfBillService().generateBillPdf(
          billData: _bill(1),
          shopDetails: shop,
        ),
      ]) {
        expect((await _save(pdf)).pages, 1);
      }
    });

    test('data: prefix is accepted and big pictures are reduced', () async {
      final ready = await ShopPrintImages.prepare(
        _shop.copyWith(
          shopLogoBase64: 'data:image/png;base64,${base64Encode(logo)}',
          setShopLogoBase64: true,
        ),
      );
      final image = pw.MemoryImage(base64Decode(ready.shopLogoBase64!));
      expect(image.width, lessThanOrEqualTo(400));
      expect(image.height, lessThanOrEqualTo(400));
    });
  });

  group('shop details for a print', () {
    const quick = Duration(milliseconds: 20);
    const max = Duration(milliseconds: 60);
    final fresh = _shop.copyWith(upiId: 'new@upi');
    final saved = _shop.copyWith(upiId: 'saved@upi');

    Future<Shop> resolve(Future<Shop> server, {Shop? memory, Shop? device}) =>
        ShopRepository.resolveForPrint(
          server: server,
          inMemory: () => memory,
          onDevice: () async => device,
          quickWait: quick,
          maxWait: max,
        );

    test('a quick server reply wins, so QR / UPI stay current', () async {
      expect(await resolve(Future.value(fresh), memory: saved), fresh);
    });

    test(
      'a slow server falls back to the saved shop, not an empty one',
      () async {
        final never = Completer<Shop>().future;
        expect(await resolve(never, memory: saved), saved);
        expect(await resolve(never, device: saved), saved);
        expect(await resolve(Future.error('offline'), device: saved), saved);
      },
    );

    test(
      'with nothing saved it waits longer, then gives the empty shop',
      () async {
        final late = Future.delayed(
          const Duration(milliseconds: 40),
          () => fresh,
        );
        expect(await resolve(late), fresh);
        expect(await resolve(Completer<Shop>().future), same(Shop.empty));
      },
    );
  });

  test('a preview starts with the saved shop, never waiting for the server', () async {
    final saved = _shop.copyWith(upiId: 'saved@upi');
    final fresh = _shop.copyWith(upiId: 'new@upi');
    final slow = Completer<Shop>();
    expect(
      await ShopRepository.firstForPreview(
        onDevice: Future.value(saved),
        current: slow.future,
      ),
      saved,
    );
    final nothingSaved = ShopRepository.firstForPreview(
      onDevice: Future.value(null),
      current: slow.future,
    );
    slow.complete(fresh);
    expect(await nothingSaved, fresh);
  });

  test('new install: a silent server or phone storage never holds the preview',
      () async {
    final never = Completer<Shop>();
    for (final onDevice in [
      Future<Shop?>.value(null),
      Completer<Shop?>().future,
    ]) {
      expect(
        await ShopRepository.firstForPreview(
          onDevice: onDevice,
          current: never.future,
          quickWait: const Duration(milliseconds: 20),
        ).timeout(const Duration(seconds: 1)),
        same(Shop.empty),
      );
    }
  });

  test('the shop is loaded at sign-in, before the first sync starts', () {
    final boot = File(
      'lib/core/services/sync_bootstrap.dart',
    ).readAsStringSync();
    final preload = boot.indexOf('unawaited(ShopRepository.preload());');
    expect(preload, greaterThan(boot.indexOf('ensureBoundToCurrentUser()')));
    expect(preload, lessThan(boot.indexOf('LiveSyncService.instance.start()')));
  });

  test('opening a billing screen prepares the bill before the shop loads', () {
    for (final page in ['billing_page', 'bills_list_page']) {
      expect(
        File(
          'lib/features/billing/presentation/pages/$page.dart',
        ).readAsStringSync(),
        contains('unawaited(BillPdfSource.warmUp());'),
      );
    }
  });

  test('preview draws A4 at screen sharpness, receipts stay at 300 dpi', () {
    double dpi(double? page) =>
        pdfPreviewDpi(screenWidth: 360, devicePixelRatio: 3, pageWidth: page);
    expect(dpi(PdfPageFormat.a4.width), inInclusiveRange(150, 200));
    expect(dpi(PdfPageFormat.roll80.width), 300);
    expect(dpi(null), 300); // other reports unchanged
  });

  test('bill print flows open the preview first and build the bill in it', () {
    for (final path in [
      'lib/features/billing/presentation/pages/billing_page.dart',
      'lib/features/billing/presentation/pages/bills_list_page.dart',
      'lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, contains('openBillPdfPreview('), reason: path);
      expect(source, isNot(contains('savePdfToFile(')), reason: path);
      expect(source, isNot(contains('return Shop.empty')), reason: path);
    }
    expect(
      File(
        'lib/features/quotation/data/services/quotation_print_service.dart',
      ).readAsStringSync(),
      contains('BillPdfSource('),
    );
    expect(
      File(
        'lib/core/printing/services/pdf_bill_service.dart',
      ).readAsStringSync(),
      isNot(contains('already in progress for this bill')),
    );
  });
}
