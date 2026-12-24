// Print opens the bill at once: nothing waits for the network, but a changed
// QR / UPI is always in the copy that is printed. Feature: print-formats.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/core/printing/bill_pdf_source.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/printing/services/customer_due_resolver.dart';
import 'package:c_billing/core/printing/services/pdf_bill_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shop = Shop(
  id: 's',
  shopName: 'Test Shop',
  address: 'Road',
  phone: '9',
  upiId: 'old@upi',
);
const _newUpi = Shop(
  id: 's',
  shopName: 'Test Shop',
  address: 'Road',
  phone: '9',
  upiId: 'new@upi',
);

PrintBillData _bill({String? format}) => PrintBillData(
  billNumber: 'B1',
  dateTime: DateTime(2026),
  items: const [PrintBillItem(name: 'Soap', quantity: 1, rate: 10, amount: 10)],
  subtotal: 10,
  grandTotal: 10,
  paidAmount: 0,
  pendingAmount: 10,
  formatOverride: format,
);

BillPdfSource _source(Future<Shop> current, {String? format}) =>
    BillPdfSource.test(
      billData: _bill(format: format),
      shops: () => (first: Future.value(_shop), current: current),
    );

class _FakeSource implements PdfPreviewSource {
  final first = Completer<Uint8List>();
  final newer = Completer<Uint8List?>();

  @override
  Future<Uint8List> load() => first.future;
  @override
  Future<Uint8List?> refreshed() => newer.future;
  @override
  PdfPageFormat? get pageFormat => PdfPageFormat.roll80;
  @override
  Future<Uint8List> bytesFor(PdfPageFormat format) =>
      throw UnimplementedError();
  @override
  Future<File> writeFile(Uint8List bytes) => throw UnimplementedError();
}

/// Draws a 2x2 page and records what is sent to the printer.
class _FakePrinting extends PrintingPlatform {
  final drawn = <Uint8List>[];
  int printDialogs = 0;

  /// When set, a second page follows once this completes.
  Completer<void>? secondPage;

  @override
  Stream<PdfRaster> raster(
    Uint8List document,
    List<int>? pages,
    double dpi,
  ) async* {
    drawn.add(document);
    yield PdfRaster(2, 2, Uint8List(16));
    final more = secondPage;
    if (more == null) return;
    await more.future;
    yield PdfRaster(2, 2, Uint8List(16));
  }

  @override
  Future<bool> layoutPdf(
    Printer? printer,
    LayoutCallback onLayout,
    String name,
    PdfPageFormat format,
    bool dynamicLayout,
    bool usePrinterSettings,
    OutputType outputType,
    bool forceCustomPrintPaper,
  ) async {
    printDialogs++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Uint8List _pdf(int tag) => Uint8List.fromList([...'%PDF'.codeUnits, tag]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CustomerDueResolver.debugLookup = (_) async => null;
  });
  tearDown(() => CustomerDueResolver.debugLookup = null);

  group('BillPdfSource', () {
    test('the first copy never waits for the server', () async {
      final source = _source(Completer<Shop>().future);
      expect(await source.load(), isNotEmpty);
      expect(source.pageFormat, PdfPageFormat.roll80);
    });

    test('same shop: no second build', () async {
      final source = _source(Future.value(_shop.copyWith()));
      await source.load();
      expect(await source.refreshed(), isNull);
    });

    test('a changed UPI id gives a new copy, also for printing', () async {
      final source = _source(Future.value(_newUpi));
      final first = await source.load();
      final latest = await source.refreshed();
      expect(latest, isNotNull);
      expect(latest, isNot(same(first)));
      expect(await source.bytesFor(PdfPageFormat.roll80), same(latest));
    });

    test('print reuses the bill unless the paper changes it', () async {
      final pos = _source(Future.value(_shop));
      final roll = await pos.load();
      const printer = PdfPageFormat(
        80 * PdfPageFormat.mm,
        200 * PdfPageFormat.mm,
        marginAll: 4,
      );
      expect(await pos.bytesFor(printer), same(roll));
      expect(await pos.bytesFor(PdfPageFormat.a4), isNot(same(roll)));

      final a4 = _source(Future.value(_shop), format: 'normal');
      final page = await a4.load();
      expect(a4.pageFormat, PdfPageFormat.a4);
      expect(await a4.bytesFor(PdfPageFormat.letter), same(page));
    });
  });

  test('receipt paper: rolls are endless, sheets keep their height', () {
    expect(
      PdfBillService.posPageFormat(PdfPageFormat.roll57).height,
      double.infinity,
    );
    expect(
      PdfBillService.posPageFormat(PdfPageFormat.a4).height,
      PdfPageFormat.a4.height,
    );
  });

  test('printsSame ignores only the id and the save time', () {
    expect(
      ShopRepository.printsSame(
        _shop,
        _shop.copyWith(updatedAt: DateTime(2026)),
      ),
      isTrue,
    );
    expect(ShopRepository.printsSame(_shop, _newUpi), isFalse);
  });

  group('preview page', () {
    late _FakePrinting printing;
    late PrintingPlatform real;
    setUp(() {
      real = PrintingPlatform.instance;
      PrintingPlatform.instance = printing = _FakePrinting();
    });
    tearDown(() => PrintingPlatform.instance = real);

    Future<_FakeSource> open(WidgetTester tester) async {
      final source = _FakeSource();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightFor(BrandAccent.green),
          home: FilePreviewPage(
            source: source,
            fileName: 'Bill - B1',
            fileType: FilePreviewType.pdf,
          ),
        ),
      );
      return source;
    }

    /// Lets real image work finish between frames.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
    }

    testWidgets('is on screen before the bill exists, then shows it', (
      tester,
    ) async {
      final source = await open(tester);
      expect(find.text('Bill - B1'), findsWidgets);
      expect(printing.drawn, isEmpty);

      source.first.complete(_pdf(1));
      await settle(tester);
      expect(find.byType(RawImage), findsOneWidget);
      expect(tester.takeException(), isNull);
      source.newer.complete(null);
      await settle(tester);
      expect(printing.drawn, hasLength(1));
    });

    testWidgets('redraws when the server has newer shop details', (
      tester,
    ) async {
      final source = await open(tester);
      source.first.complete(_pdf(1));
      await settle(tester);
      source.newer.complete(_pdf(2));
      await settle(tester);
      expect(printing.drawn.map((d) => d.last), [1, 2]);
      expect(find.byType(RawImage), findsOneWidget);
    });

    testWidgets('Print waits for the shop check', (tester) async {
      final source = await open(tester);
      source.first.complete(_pdf(1));
      await settle(tester);
      expect(printing.drawn, hasLength(1));
      await tester.tap(find.textContaining('Print').last);
      await settle(tester);
      expect(printing.printDialogs, 0);
      source.newer.complete(null);
      await settle(tester);
      expect(printing.printDialogs, 1);
    });

    testWidgets('closing while the next page is drawn is safe', (tester) async {
      final more = printing.secondPage = Completer<void>();
      final source = await open(tester);
      source.first.complete(_pdf(1));
      await settle(tester);
      expect(find.byType(RawImage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      more.complete();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed build shows Retry instead of an endless wait', (
      tester,
    ) async {
      final source = await open(tester);
      source.first.completeError(Exception('broken'));
      await settle(tester);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  test('points for employee tokens never hold back the bill', () {
    final repo = File(
      'lib/features/employee/data/repositories/employee_repository.dart',
    ).readAsStringSync();
    final body = repo.substring(repo.indexOf('Future<void> addSalesPoints('));
    final write = body.substring(0, body.indexOf('FieldValue.increment'));
    expect(write, contains('unawaited('));
    final billing = File(
      'lib/features/billing/presentation/pages/billing_page.dart',
    ).readAsStringSync();
    expect(billing, contains('_awardTokenPoints(pointsByToken);'));
  });
}
