// Every date range is chosen in one popup calendar, on phones and desktop.
// Pictures: --dart-define=OUT=/some/folder
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = String.fromEnvironment('OUT');

void main() {
  final shot = GlobalKey();
  DateTimeRange? picked;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool dark = false,
    AppAccentPalette accent = AppAccentPalette.green,
    double textScale = 1,
    DateTimeRange? initial,
  }) async {
    picked = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: dark
              ? AppTheme.dark
              : AppTheme.lightFor(BrandAccent.forPalette(accent)),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: AppTheme.uiTextScaler(TextScaler.linear(textScale)),
            ),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async => picked = await showAppRangeCalendar(
                    context: context,
                    firstDate: DateTime(2017, 7),
                    lastDate: DateTime(2027, 12, 29),
                    initialDateRange:
                        initial ??
                        DateTimeRange(
                          start: DateTime(2026, 4),
                          end: DateTime(2027, 3, 31),
                        ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> save(WidgetTester tester, String name) async {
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

  /// The month heading is inside the calendar's visible area, near its top.
  void expectAtTop(WidgetTester tester, String month) {
    final heading = find.text(month).hitTestable();
    expect(heading, findsOneWidget);
    final list = tester.getRect(find.byType(ListView).last);
    expect(tester.getRect(heading).top - list.top, inInclusiveRange(0, 40));
  }

  for (final (name, size, dark, accent) in [
    ('phone', const Size(390, 844), false, AppAccentPalette.green),
    ('small_phone', const Size(320, 568), true, AppAccentPalette.green),
    ('desktop', const Size(1440, 900), false, AppAccentPalette.violet),
    ('desktop_dark', const Size(1440, 900), true, AppAccentPalette.green),
  ]) {
    testWidgets('popup opens on the chosen month, years shown ($name)', (
      tester,
    ) async {
      await open(tester, size: size, dark: dark, accent: accent);
      await save(tester, name);
      final card = tester.getSize(find.byType(BackdropFilter));
      expect(card.width, lessThan(size.width));
      expect(card.height, lessThan(size.height));
      expectAtTop(tester, 'April 2026');
      expect(find.text('Apr 1, 2026 – Mar 31, 2027'), findsOneWidget);
    });
  }

  testWidgets('opens on early and last months too', (tester) async {
    await open(
      tester,
      initial: DateTimeRange(start: DateTime(2018, 2), end: DateTime(2018, 2)),
    );
    expectAtTop(tester, 'February 2018');
    await open(
      tester,
      initial: DateTimeRange(
        start: DateTime(2027, 12),
        end: DateTime(2027, 12, 5),
      ),
    );
    expect(find.text('December 2027').hitTestable(), findsOneWidget);
  });

  testWidgets('two taps and Apply give the range', (tester) async {
    await open(tester);
    await tester.tap(find.text('10').hitTestable().first);
    await tester.pump();
    await tester.tap(find.text('Apply range'));
    await tester.pump();
    expect(picked, isNull, reason: 'one day chosen is not a range yet');
    await tester.tap(find.text('20').hitTestable().first);
    await tester.pump();
    await tester.tap(find.text('Apply range'));
    await tester.pumpAndSettle();
    expect(
      picked,
      DateTimeRange(start: DateTime(2026, 4, 10), end: DateTime(2026, 4, 20)),
    );
  });

  testWidgets('typed dates are used by Apply, unreadable ones are refused', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '05/01/2026');
    await tester.enterText(find.byType(TextField).last, 'abc');
    await tester.tap(find.text('Apply range'));
    await tester.pumpAndSettle();
    expect(find.byType(AppRangeCalendarPage), findsOneWidget);
    expect(find.textContaining('Enter Both Dates'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '31/01/26');
    await tester.tap(find.text('Apply range'));
    await tester.pumpAndSettle();
    expect(
      picked,
      DateTimeRange(start: DateTime(2026, 1, 5), end: DateTime(2026, 1, 31)),
    );
  });

  testWidgets('close and outside tap change nothing', (tester) async {
    await open(tester, size: const Size(1440, 900));
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(AppRangeCalendarPage), findsNothing);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(AppRangeCalendarPage), findsNothing);
    expect(picked, isNull);
  });

  testWidgets('fits a phone on its side and large text', (tester) async {
    await open(tester, size: const Size(740, 360));
    await save(tester, 'landscape');
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await open(tester, textScale: 1.6);
    await save(tester, 'large_text');
    expectAtTop(tester, 'April 2026');
  });

  test('no screen opens the full-screen range picker', () {
    final left = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('showDateRangePicker('))
          f.path,
    ];
    expect(left, isEmpty);
  });
}
