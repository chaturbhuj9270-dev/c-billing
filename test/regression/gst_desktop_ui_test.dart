// My GST on web and desktop: full-width page, tables and drawers. The figures
// must be the ones the phone layout shows. Feature: gst-module.
// Pictures: --dart-define=OUT=/some/folder [--dart-define=DARK=true]
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';
import 'package:c_billing/features/gst/presentation/pages/gst_module_page.dart';
import 'package:c_billing/features/gst/presentation/widgets/gst_desktop_home.dart';
import 'package:c_billing/features/gst/presentation/widgets/gst_register_table.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('OUT');
const _dark = bool.fromEnvironment('DARK');
const _gstin = '27AAPFU0939F1ZV';

final _period = GstPeriod.fromPreset(GstPeriodPreset.thisMonth);
DateTime _day(int d) => DateTime(_period.start.year, _period.start.month, d);

/// Name, bill amount before tax, with GST or not. All at 18%.
typedef _Sale = (String, int, bool);
const _mixed = <_Sale>[
  ('Shree Electricals', 10000, true),
  ('Mahalaxmi Stores', 2000, true),
  ('Customer Without GST', 1200, false),
];
const _noGst = <_Sale>[('Asha', 5000, false), ('Vikram', 6450, false)];

(GstSummaryReport, GstTallyReport) _reports(
  List<_Sale> sales, {
  bool purchases = true,
  bool composition = false,
}) {
  final lines = [
    for (final (i, (name, rupees, gst)) in sales.indexed)
      GstTallySaleLine(
        date: _day(i + 1),
        invoiceNumber: 'INV-${i + 1}',
        customerName: name,
        customerGstin: gst && i == 0 ? _gstin : null,
        isInterstate: false,
        taxablePaise: rupees * 100,
        ratePercent: gst ? 18 : 0,
        cgstPaise: gst ? rupees * 9 : 0,
        sgstPaise: gst ? rupees * 9 : 0,
        igstPaise: 0,
        gstCharged: gst,
      ),
  ];
  return (
    GstSummaryEngine.build(
      period: _period,
      shopName: 'Shree Traders',
      shopGstin: '27AAPFU',
      sales: [
        for (final (i, (name, rupees, gst)) in sales.indexed)
          GstSaleInput(
            id: '$i',
            invoiceNumber: 'INV-${i + 1}',
            billDate: _day(i + 1),
            customerName: name,
            customerGstin: gst && i == 0 ? _gstin : null,
            isGstApplied: gst,
            isTaxInclusive: false,
            isInterstate: false,
            totalAmount: rupees.toDouble(),
            finalAmount: rupees * (gst ? 1.18 : 1),
            cgstPercent: gst ? 9 : 0,
            sgstPercent: gst ? 9 : 0,
            cgstAmount: gst ? rupees * 0.09 : 0,
            sgstAmount: gst ? rupees * 0.09 : 0,
            totalTaxAmount: gst ? rupees * 0.18 : 0,
            items: const [],
          ),
      ],
      purchases: const [],
    ),
    GstTallyReportEngine.build(
      from: _period.start,
      to: _period.end,
      shopName: 'Shree Traders',
      shopGstin: _gstin,
      registrationType: composition
          ? GstRegistrationType.composition
          : GstRegistrationType.regular,
      sales: [
        for (final l in lines)
          if (l.gstCharged || composition) l,
      ],
      nonGstSales: [
        for (final l in lines)
          if (!l.gstCharged && !composition) l,
      ],
      purchases: [
        if (purchases)
          GstTallyPurchaseLine(
            date: _day(2),
            billNumber: 'P-1',
            supplierName: 'Bharat Wholesale',
            isInterstate: false,
            taxablePaise: 500000,
            ratePercent: 18,
            cgstPaise: 45000,
            sgstPaise: 45000,
            igstPaise: 0,
            claimItc: true,
          ),
      ],
      expenses: const [],
      salaries: const [],
    ),
  );
}

void main() {
  final shot = GlobalKey();
  GstPeriod? loaded;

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

  /// The page as the shell shows it: right of the 228 wide menu.
  Future<void> open(
    WidgetTester tester,
    (GstSummaryReport, GstTallyReport) reports, {
    Size size = const Size(1440, 900),
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final desktop = debugDefaultTargetPlatformOverride == TargetPlatform.macOS;
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _dark ? AppTheme.dark : AppTheme.lightFor(BrandAccent.green),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: AppTheme.uiTextScaler(TextScaler.noScaling)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => ColoredBox(
              color: AppColors.scaffold(context),
              child: Padding(
                padding: EdgeInsets.only(left: desktop ? 228 : 0, top: 20),
                child: GstModulePage(
                  isEmbedded: true,
                  loadReports: (period) async {
                    loaded = period;
                    return reports;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  void onDesktop(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  onDesktop('shows the figures of the report', (tester) async {
    await open(tester, _reports(_mixed));
    expect(find.byType(GstDesktopHome), findsOneWidget);
    // Collected 2,160 - credit 900 = 1,260 to pay, half CGST and half SGST.
    expect(find.text('₹2,160'), findsOneWidget);
    expect(find.text('₹900'), findsOneWidget);
    expect(find.text('₹1,260'), findsNWidgets(2));
    expect(find.text('₹630'), findsNWidgets(2));
    expect(find.text('₹14,160'), findsOneWidget);
    expect(find.text('₹1,200'), findsOneWidget);
    expect(find.text('₹15,360'), findsOneWidget);
    expect(find.text('₹5,900'), findsOneWidget);
    // The card has the theme color, like the menu bar and the buttons.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color ==
                (_dark ? AppTheme.darkSurface : BrandAccent.green.primary) &&
            w.padding == const EdgeInsets.all(22),
      ),
      findsOneWidget,
    );
    await save(tester, 'home_pay');
  });

  onDesktop('credit and bills without GST', (tester) async {
    await open(tester, _reports(_noGst));
    expect(find.text('₹900'), findsNWidgets(2));
    await save(tester, 'home_credit');
    await tester.tap(find.byKey(const ValueKey('gst_see_bills_without_gst')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(GstRegisterTable), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Vikram'), findsOneWidget);
    await save(tester, 'details_without_gst');
  });

  onDesktop('tax details are tables with the same rows', (tester) async {
    await open(tester, _reports(_mixed));
    await tester.tap(find.byKey(const ValueKey('gst_desktop_tax_details')));
    await tester.pumpAndSettle();
    await save(tester, 'details_overview');
    await tester.tap(find.textContaining('Sales bills'));
    await tester.pumpAndSettle();
    expect(find.text('Shree Electricals'), findsOneWidget);
    expect(find.text('₹11,800'), findsOneWidget);
    await save(tester, 'details_sales');
    for (final (chip, seen) in [
      ('With GST number', 'Shree Electricals'),
      ('Other customers', 'INTRA'),
    ]) {
      final filter = find.textContaining(chip);
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(find.text(seen), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.textContaining('Purchase bills'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  onDesktop('fix list and export formats open as drawers', (tester) async {
    await open(tester, _reports(_mixed));
    final fix = find.text('Fix these now');
    await tester.ensureVisible(fix);
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(find.text('Open Shop Details'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await save(tester, 'fix');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('gst_desktop_more_formats')));
    await tester.pumpAndSettle();
    expect(find.text('CA Report (PDF)'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await save(tester, 'export');
  });

  onDesktop('changing the period moves the selection', (tester) async {
    await open(tester, _reports(_mixed));
    await tester.tap(find.text('Full year'));
    await tester.pumpAndSettle();
    final bar = tester.widget<GstDesktopToolbar>(
      find.byType(GstDesktopToolbar),
    );
    expect(bar.period.preset, GstPeriodPreset.thisFy);
    // The loaded report is for one month, so it must not be exported.
    expect(bar.onExport, isNull);
    expect(bar.onMoreFormats, isNull);
  });

  for (final desktop in [true, false]) {
    testWidgets('Custom opens the popup calendar (desktop: $desktop)', (
      tester,
    ) async {
      if (desktop) debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await open(
          tester,
          _reports(_mixed),
          size: desktop ? const Size(1440, 900) : const Size(390, 844),
        );
        final custom = find.text('Custom');
        await tester.ensureVisible(custom);
        await tester.pumpAndSettle();
        await tester.tap(custom);
        await tester.pumpAndSettle();
        expect(find.byType(DateRangePickerDialog), findsNothing);
        expect(find.byType(AppRangeCalendarPage), findsOneWidget);
        await save(tester, 'custom_$desktop');
        await tester.tap(find.text('Last month').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apply range'));
        await tester.pumpAndSettle();
        expect(find.byType(AppRangeCalendarPage), findsNothing);
        expect(tester.takeException(), isNull);
        final last = GstPeriod.fromPreset(GstPeriodPreset.lastMonth);
        expect(loaded!.preset, GstPeriodPreset.custom);
        expect(loaded!.sameCalendarRange(last), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  onDesktop('empty period and composition shop', (tester) async {
    await open(tester, _reports(const [], purchases: false));
    expect(find.text('No bills in this period yet'), findsOneWidget);
    await save(tester, 'home_empty');
    await tester.pumpWidget(const SizedBox());
    await open(tester, _reports(_noGst, composition: true));
    expect(find.text('₹11,450'), findsWidgets);
    await save(tester, 'home_composition');
  });

  onDesktop('fits every desktop size and language', (tester) async {
    addTearDown(() => LanguageService.instance.setLanguage('English'));
    for (final language in ['Hindi', 'Marathi', 'English']) {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.instance.setLanguage(language);
      for (final width in [980.0, 1100.0, 1280.0, 1920.0]) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, _reports(_mixed), size: Size(width, 1000));
        expect(find.byType(GstDesktopHome), findsOneWidget);
        await save(tester, 'home_${language}_${width.toInt()}');
      }
    }
  });

  testWidgets('phones keep their own layout', (tester) async {
    await open(tester, _reports(_mixed), size: const Size(390, 3000));
    expect(find.byType(GstDesktopHome), findsNothing);
    expect(find.byType(GstDesktopToolbar), findsNothing);
    expect(find.text('₹1,260'), findsNWidgets(2));
  });
}
