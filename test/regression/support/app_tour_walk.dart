// Goes through whole tours with the Next button, also through every drawer that
// a tour opens. Feature: app-tour.
//   Pictures: flutter test <file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/app_tour/tour_catalog.dart';
import 'package:c_billing/features/app_tour/tour_press.dart';
import 'package:c_billing/features/app_tour/tour_words.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_tour_shop.dart';

const _out = String.fromEnvironment('OUT');
const _lang = String.fromEnvironment('LANG', defaultValue: 'English');
const _only = String.fromEnvironment('ONLY');
const _dark = bool.fromEnvironment('DARK');
const _size = Size(
  1.0 * int.fromEnvironment('W'),
  1.0 * int.fromEnvironment('H'),
);

final _next = find.byKey(const ValueKey('app-tour-next'));
final _card = find.byKey(const ValueKey('app-tour-card'));

/// Steps whose button is not on the screen of this small test shop. The card
/// then explains them in the middle of the page.
const _noButton = {
  'phone billing Customer Name',
  'phone billing Bill Summary',
  'phone billing Full Or Partial',
  'phone billing How Was It Paid?',
  'phone billing Print The Bill',
  'phone billing Payment QR',
  'phone barcode How Many Stickers?',
};

/// Buttons that show more without opening a window.
const _noDrawer = {
  // A line of the stock list unfolds on the page itself.
  'phone availability Correct The Stock',
  'desktop availability Correct The Stock',
};

void walkTours({required bool phone, required int part, required int parts}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await startShop();
    if (_out.isNotEmpty) await loadIcons();
  });
  tearDownAll(endShop);
  final where = phone ? 'phone' : 'desktop';
  for (final (i, tour) in TourCatalog.all.indexed) {
    if (i % parts != part) continue;
    if (_only.isNotEmpty && !_only.split(',').contains(tour.id)) continue;
    testWidgets(
      '$where ${tour.id}: the tour explains every step and drawer',
      (tester) async {
        final old = FlutterError.onError;
        FlutterError.onError = (d) =>
            d.library == 'Flutter test framework' ? old?.call(d) : null;
        await openApp(
          tester,
          phone: phone,
          language: _lang,
          dark: _dark,
          size: _size.isEmpty ? null : _size,
        );
        final navigator = Navigator.of(
          tester.element(find.byType(OptimizedDashboardPage)),
        );
        final before = await allData(tester);
        AppTour.instance.start(tour.id);
        await settle(tester, 12);

        final steps = tour.stepsFor(desktop: !phone);
        final wrong = <String>[];
        final drawers = <String>{};
        var step = 0;
        var cards = 0;
        var finish = false;
        var finishes = 0;
        String? last;
        while (cards < 260) {
          var shown = '';
          for (var n = 0; n < 40; n++) {
            await settle(tester, 1);
            if (_card.evaluate().isEmpty) break;
            shown = _texts(_card).take(3).join('|');
            if (shown != last && _next.hitTestable().evaluate().isNotEmpty) {
              break;
            }
          }
          if (_card.evaluate().isEmpty) break;
          if (shown == last) {
            wrong.add('stuck at $shown');
            break;
          }
          last = shown;
          cards++;
          await settle(tester, 1);
          final framed = find
              .byWidgetPredicate(
                (w) =>
                    w is Icon &&
                    w.icon == Icons.touch_app_rounded &&
                    w.size == 38,
              )
              .evaluate()
              .isNotEmpty;
          final area = tester.getRect(_card);
          final screen = tester.view.physicalSize;
          if (area.left < 0 ||
              area.top < 0 ||
              area.right > screen.width ||
              area.bottom > screen.height) {
            wrong.add('card outside: $shown');
          }
          if (_out.isNotEmpty) {
            await _save(
              tester,
              '${where}_${tour.id}_${'$cards'.padLeft(3, '0')}',
            );
          }
          if (shown.startsWith('${tour.name.of(_lang)}  ·')) {
            if (step >= steps.length) {
              wrong.add('unexpected card: $shown');
              break;
            }
            final now = steps[step++];
            if (!shown.contains(now.title.of(_lang))) {
              wrong.add('expected ${now.title.en}, got $shown');
            }
            final name = '$where ${tour.id} ${now.title.en}';
            if (now.spots.isNotEmpty && framed == _noButton.contains(name)) {
              wrong.add('$name: button ${framed ? 'found' : 'missing'}');
            }
          } else if (step > 0 &&
              steps[step - 1].opensWhen(desktop: !phone) &&
              shown.startsWith(steps[step - 1].title.of(_lang))) {
            drawers.add(steps[step - 1].title.en);
            if (TourPress.top(navigator) is! ModalRoute) {
              wrong.add('drawer closed: $shown');
            }
          }
          // Only things of the module, and Finish only on the last card.
          for (final other in [
            TourWords.accountTitle.of(_lang),
            'More Modules',
            'Page Options',
          ]) {
            if (tour.module != null && shown.contains('|$other|')) {
              wrong.add('not about the module: $shown');
            }
          }
          finish = find
              .descendant(
                of: _next,
                matching: find.text(TourWords.finish.of(_lang)),
              )
              .evaluate()
              .isNotEmpty;
          finishes += finish ? 1 : 0;
          // Skip stands below the text, beside Next, and not on the last card.
          final skip = find.byKey(const ValueKey('app-tour-stop'));
          if (skip.evaluate().isEmpty != finish) {
            wrong.add('Skip ${finish ? 'on' : 'missing on'}: $shown');
          } else if (!finish &&
              (tester.getCenter(skip).dy - tester.getCenter(_next).dy).abs() >
                  8) {
            wrong.add('Skip is not beside Next: $shown');
          }
          await tester.tap(_next);
        }
        if (!finish || finishes != 1) {
          wrong.add('Finish on $finishes cards, last card: $finish');
        }
        for (final s in steps.where((s) => s.opensWhen(desktop: !phone))) {
          final name = '$where ${tour.id} ${s.title.en}';
          if (drawers.contains(s.title.en) == _noDrawer.contains(name)) {
            wrong.add(
              '$name: drawer ${_noDrawer.contains(name) ? '' : 'not '}'
              'opened',
            );
          }
        }
        debugPrint('[walk] $where ${tour.id}: $cards cards, $drawers');
        expect(step, steps.length, reason: wrong.join('\n'));
        expect(wrong, isEmpty, reason: wrong.join('\n'));
        expect(_card, findsNothing);
        expect(AppTour.instance.isSeen(tour.id), isTrue);
        // Nothing the tour opened is left, and no row was written.
        await settle(tester, 6);
        final top = TourPress.top(navigator);
        expect(top is PopupRoute, isFalse);
        expect(await allData(tester), before);
        await closeApp(tester);
        FlutterError.onError = old;
        tester.takeException();
      },
      variant: TargetPlatformVariant.only(
        phone ? TargetPlatform.android : TargetPlatform.macOS,
      ),
    );
  }
}

List<String> _texts(Finder root) => [
  for (final e
      in find.descendant(of: root, matching: find.byType(Text)).evaluate())
    (e.widget as Text).data ?? '',
].where((t) => t.length > 1).toList();

Future<void> _save(WidgetTester tester, String name) async {
  await settle(tester, 4);
  await tester.runAsync(() async {
    final boundary =
        shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}
