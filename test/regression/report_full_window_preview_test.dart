// A report or bill preview fills the desktop window and has its buttons beside
// the close button. Features: reports, printing.
import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printing/printing.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Draws two landscape pages, 30 x 20 dots each.
class _FakePrinting extends PrintingPlatform {
  /// When set: one page of this paper width instead.
  double? inches;

  @override
  Stream<PdfRaster> raster(
    Uint8List document,
    List<int>? pages,
    double dpi,
  ) async* {
    if (inches case final inches?) {
      final width = (inches * dpi).round();
      yield PdfRaster(width, width * 2, Uint8List(width * width * 8));
      return;
    }
    yield PdfRaster(30, 20, Uint8List(30 * 20 * 4));
    yield PdfRaster(30, 20, Uint8List(30 * 20 * 4));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const window = Size(1440, 860);
  late PrintingPlatform real;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    real = PrintingPlatform.instance;
    PrintingPlatform.instance = _FakePrinting();
  });
  tearDown(() => PrintingPlatform.instance = real);

  Future<void> show(
    WidgetTester tester, {
    required bool isReport,
    Size size = window,
    VoidCallback? onQr,
    String? phone,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(BrandAccent.green),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => FilePreviewPage.open(
              context,
              isReport: isReport,
              onViewPaymentQr: onQr,
              customerPhone: phone,
              bytes: Uint8List.fromList('%PDF'.codeUnits),
              fileName: 'Purchase Report',
              fileType: FilePreviewType.pdf,
              subtitle: 'All purchases',
              details: const FilePreviewDetails(
                title: 'Report preview',
                extras: [MapEntry('Entries', '42')],
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  void desktop(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(
      name,
      body,
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );
  }

  final paper = find.byType(RawImage);

  desktop('a report fills the window, buttons beside the close icon', (
    tester,
  ) async {
    await show(tester, isReport: true);
    expect(tester.getSize(find.byType(FilePreviewPage)), window);

    final close = tester.getCenter(find.byIcon(Icons.close_rounded));
    final print = tester.getCenter(find.text('Print'));
    final download = tester.getCenter(find.text('Download PDF'));
    expect(print.dy, moreOrLessEquals(close.dy, epsilon: 2));
    expect(download.dy, moreOrLessEquals(close.dy, epsilon: 2));
    expect(print.dx, lessThan(download.dx));
    expect(download.dx, lessThan(close.dx));

    // The page uses the whole width, so its text is as large as possible.
    expect(tester.getSize(paper.first).width, window.width - 32);
    expect(tester.takeException(), isNull);
  });

  desktop('zoom changes the page width and the wheel scrolls', (tester) async {
    await show(tester, isReport: true);
    final before = tester.getTopLeft(paper.first).dy;
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(FilePreviewPage)),
        scrollDelta: const Offset(0, 200),
      ),
    );
    await tester.pump();
    expect(tester.getTopLeft(paper.first).dy, lessThan(before));

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(find.text('125%'), findsOneWidget);
    expect(tester.getSize(paper.first).width, (window.width - 32) * 1.25);
    expect(tester.takeException(), isNull);
  });

  desktop('details stay one press away, without a second Print', (
    tester,
  ) async {
    await show(tester, isReport: true);
    expect(find.text('42'), findsNothing);
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pump();
    expect(find.text('42'), findsOneWidget);
    expect(find.text('Print'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  desktop('a narrow window shows icons without words', (tester) async {
    await show(tester, isReport: true, size: const Size(560, 700));
    expect(find.text('Print'), findsNothing);
    expect(find.byTooltip('Print'), findsOneWidget);
    expect(find.byTooltip('Download PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  desktop('the close icon closes the report', (tester) async {
    await show(tester, isReport: true);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(FilePreviewPage), findsNothing);
  });

  desktop('a bill fills the window, all its buttons at the top right', (
    tester,
  ) async {
    var qr = 0;
    await show(tester, isReport: false, onQr: () => qr++, phone: '9999999999');
    expect(tester.getSize(find.byType(FilePreviewPage)), window);
    final close = tester.getCenter(find.byIcon(Icons.close_rounded));
    var x = window.width / 2;
    for (final label in ['Print', 'Download PDF', 'Scan QR', 'WhatsApp']) {
      // Once each: not at the side as well.
      final at = tester.getCenter(find.text(label));
      expect(at.dy, moreOrLessEquals(close.dy, epsilon: 2), reason: label);
      expect(at.dx, greaterThan(x), reason: label);
      x = at.dx;
    }
    expect(close.dx, greaterThan(x));
    await tester.tap(find.text('Scan QR'));
    expect(qr, 1);

    // The details are shown, and can be hidden for more room.
    expect(find.text('42'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pump();
    expect(find.text('42'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  desktop('a bill without QR or phone number has no such buttons', (
    tester,
  ) async {
    await show(tester, isReport: false);
    expect(find.text('Print'), findsOneWidget);
    expect(find.text('Scan QR'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
  });

  desktop('an A4 bill is shown large, a receipt stays a strip', (
    tester,
  ) async {
    final printing = PrintingPlatform.instance as _FakePrinting;
    printing.inches = 8.27;
    await show(tester, isReport: false);
    expect(tester.getSize(paper).width, 1000);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    printing.inches = 3.15;
    await show(tester, isReport: false);
    expect(tester.getSize(paper).width, closeTo(410, 2));
  });

  desktop('all four buttons fit in every window size', (tester) async {
    for (final width in [560.0, 730.0, 860.0, 985.0, 1100.0]) {
      await show(
        tester,
        isReport: false,
        size: Size(width, 640),
        onQr: () {},
        phone: '9999999999',
      );
      expect(tester.takeException(), isNull, reason: '$width');
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a phone keeps the full page with the bottom bar', (
    tester,
  ) async {
    await show(tester, isReport: true, size: const Size(400, 800));
    expect(find.byIcon(Icons.share_rounded), findsWidgets);
    expect(find.text('Download PDF'), findsNothing);
  });
}
