// Presses its way through the app and looks at every page, drawer and popup it
// can reach: each needs a "?" and an explanation of everything on it.
// Feature: app-tour.
import 'dart:async';

import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/app_tour/tour_guide.dart';
import 'package:c_billing/features/app_tour/tour_models.dart';
import 'package:c_billing/features/app_tour/tour_press.dart';
import 'package:c_billing/features/app_tour/tour_reader.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_tour_shop.dart';

const _modules = [
  'billing',
  'invoices',
  'customers',
  'products',
  'purchase',
  'availability',
  'purchase_return',
  'suppliers',
  'companies',
  'events',
  'quotations',
  'barcode',
  'expenses',
  'reports',
  'gst',
  'employees',
  'shop',
  'dashboard',
  'menu',
];

const _noPress = [
  Icons.arrow_back_rounded,
  Icons.arrow_back,
  Icons.close_rounded,
  Icons.close,
];

/// [part] of [parts] goes through every n-th module, so files run side by side.
void crawlApp({required bool phone, required int part, required int parts}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(startShop);
  tearDownAll(endShop);
  final where = phone ? 'phone' : 'desktop';
  for (final (i, module) in _modules.indexed) {
    if (i % parts != part) continue;
    testWidgets(
      '$where $module: every window has a "?" and is explained',
      (tester) => _crawl(tester, module, phone: phone),
      variant: TargetPlatformVariant.only(
        phone ? TargetPlatform.android : TargetPlatform.macOS,
      ),
    );
  }
}

Future<void> _crawl(
  WidgetTester tester,
  String module, {
  required bool phone,
}) async {
  // Pages without a server or a printer complain here; that is not the topic.
  final old = FlutterError.onError;
  // Everything else is shown, or a stopped test would give no reason.
  FlutterError.onError = (details) =>
      details.library == 'Flutter test framework' ? old?.call(details) : null;
  final wrong = <String>[];
  var windows = 0;
  await openApp(tester, phone: phone);
  final screen = tester.view.physicalSize;
  final navigator = Navigator.of(
    tester.element(find.byType(OptimizedDashboardPage)),
  );
  final seen = <String>{};

  Element? rootOf(Route<dynamic>? route) => route == null
      ? null
      : route.isFirst
      ? AppTour.instance.sectionForTest as Element?
      : (route as ModalRoute).subtreeContext as Element?;

  Future<void> look(String path, int depth) async {
    final base = TourPress.top(navigator);
    final root = rootOf(base);
    if (root == null) return;
    final first = TourReader.read(root, screen);
    final looks = first.items
        .take(14)
        .map((i) => '${i.kind.name}:${i.name ?? i.icon?.codePoint}');
    if (!seen.add('${first.title}|${looks.join(',')}')) return;
    windows++;
    // Choices of one field are explained by the field.
    final menu =
        base is PopupRoute &&
        base is! RawDialogRoute &&
        base is! ModalBottomSheetRoute;
    if (!base!.isFirst && !menu && first.items.isNotEmpty) {
      await settle(tester, 4);
      final own = find
          .byKey(const ValueKey('app-tour-help'))
          .evaluate()
          .any((e) => ModalRoute.of(e) == base);
      final round = find
          .byKey(const ValueKey('app-tour-badge'))
          .hitTestable()
          .evaluate()
          .isNotEmpty;
      if (own == round) wrong.add('$path: ${own ? 'two' : 'no'} "?"');
    }
    List<TourPlay>? plays;
    unawaited(
      TourGuide('English')
          .read(
            TourPart(name: const TourText.same(''), root: () => root),
            screen,
            popup: !base.isFirst,
          )
          .then((v) => plays = v),
    );
    for (var i = 0; i < 80 && plays == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    if (plays == null) wrong.add('$path: not read');
    for (final play in plays ?? const <TourPlay>[]) {
      if (play.unknown) {
        wrong.add('$path: ${play.step.title.en} ${play.spot?.id}');
      }
    }
    if (depth == 0) return;
    final tried = <String>{};
    for (var n = 0; n < first.items.length && n < 70; n++) {
      final now = rootOf(TourPress.top(navigator));
      if (now == null) return;
      final items = TourReader.read(now, screen).items
        ..sort((a, b) => (a.repeated ? 0 : 1) - (b.repeated ? 0 : 1));
      final pick = items.where((i) {
        if (i.kind != TourKind.button &&
            i.kind != TourKind.row &&
            i.kind != TourKind.picker) {
          return false;
        }
        if (i.names.isEmpty && _noPress.contains(i.icon)) return false;
        if (RegExp('logout', caseSensitive: false).hasMatch(i.name ?? '')) {
          return false;
        }
        return tried.add(
          '${i.kind.name}:${i.icon?.codePoint}:${i.repeated ? '' : i.name}',
        );
      }).firstOrNull;
      if (pick == null) break;
      final name = pick.name ?? 'icon ${pick.icon?.codePoint}';
      final action = TourPress.of(pick.element);
      if (action == null) continue;
      try {
        action();
      } catch (_) {}
      await settle(tester, 8);
      if (TourPress.top(navigator) == base) continue;
      if (!base.isActive) return;
      await look('$path > $name', depth - 1);
      navigator.popUntil((r) => r == base || r.isFirst);
      await settle(tester, 5);
      if (TourPress.top(navigator) != base) return;
    }
  }

  if (module == 'menu') {
    AppTour.instance.openMenuForTest();
  } else {
    await AppTour.instance.openForTest(module);
  }
  await settle(tester, 12);
  await look(module, 3);
  await closeApp(tester);
  FlutterError.onError = old;
  tester.takeException();
  debugPrint('[crawl] $module: $windows windows');
  expect(windows, greaterThan(0));
  expect(wrong, isEmpty, reason: wrong.join('\n'));
}
