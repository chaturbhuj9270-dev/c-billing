// Guided tour of the whole app, one tour for each module.
// Feature: app-tour. A tour only shows: it must never save or change anything.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glassy_bottom_nav_bar.dart';
import 'package:c_billing/core/access/app_module.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/app_tour/tour_book.dart';
import 'package:c_billing/features/app_tour/tour_catalog.dart';
import 'package:c_billing/features/app_tour/tour_hub_page.dart';
import 'package:c_billing/features/app_tour/tour_models.dart';
import 'package:c_billing/features/app_tour/tour_welcome.dart';
import 'package:c_billing/features/app_tour/tour_words.dart';
import 'package:c_billing/features/dashboard/presentation/pages/flyout_menu.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/enhanced_product_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_tour_shop.dart';

const _out = String.fromEnvironment('OUT');
const _lang = String.fromEnvironment('LANG', defaultValue: 'English');
const _dark = bool.fromEnvironment('DARK');
const _phoneSize = Size(
  1.0 * int.fromEnvironment('W', defaultValue: 390),
  1.0 * int.fromEnvironment('H', defaultValue: 844),
);

Iterable<TourText> _texts(TourModule tour) sync* {
  yield tour.name;
  yield tour.about;
  for (final step in tour.steps) {
    yield step.title;
    yield step.body;
    for (final (_, label) in step.flow) {
      yield label;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('texts', () {
    test('every module has a tour, and settings are explained', () {
      for (final module in AppModule.values) {
        expect(
          TourCatalog.byShellIndex(module.shellIndex),
          isNotNull,
          reason: module.key,
        );
      }
      expect(
        TourCatalog.all.map((t) => t.id).toSet().length,
        TourCatalog.all.length,
      );
      final pages = {
        for (final tour in TourCatalog.all)
          for (final step in tour.steps)
            if (step.place.page != null) step.place.id,
      };
      expect(pages, {
        'bill_settings',
        'bill_columns',
        'purchase_settings',
        'purchase_columns',
        'stock_columns',
        'product_settings',
        'barcode_settings',
        'order_settings',
        'quotation_settings',
      });
    });

    test('the word book is complete in all languages', () {
      final indic = RegExp(r'[\u0900-\u097F]');
      final texts = [
        for (final word in TourBook.words) ...[word.text, ?word.title],
        for (final intro in TourBook.intros) intro.text,
      ];
      expect(texts.length, greaterThan(250));
      for (final text in texts) {
        expect(text.en, isNot(matches(indic)));
        expect(text.en.toLowerCase(), isNot(matches(RegExp(r'\bevents?\b'))));
        expect(text.en.length, lessThan(130), reason: text.en);
        if (const ['WhatsApp', 'SMS', 'QR'].contains(text.en)) continue;
        expect(text.hi, matches(indic), reason: text.en);
        expect(text.mr, matches(indic), reason: text.en);
      }
    });

    test('a tour never presses a button that saves, sends or makes a file', () {
      const never = [
        'Send It To Your CA',
        'Bill Report',
        'Print The Bill',
        'Payment QR',
        'Get The File',
        'Do Not Forget To Save',
        'Logout',
      ];
      final names = <String>{};
      for (final tour in TourCatalog.all) {
        for (final step in tour.steps) {
          names.add(step.title.en);
          if (never.contains(step.title.en)) {
            expect(step.opens, isFalse, reason: step.title.en);
          }
        }
      }
      expect(names, containsAll(never));
    });

    test('every text exists in all languages and says order, not event', () {
      final indic = RegExp(r'[\u0900-\u097F]');
      for (final tour in TourCatalog.all) {
        for (final text in _texts(tour)) {
          for (final language in ['English', 'Hindi', 'Marathi']) {
            expect(text.of(language).trim(), isNotEmpty, reason: text.en);
          }
          expect(text.en, isNot(matches(indic)));
          expect(text.hi, matches(indic), reason: text.en);
          expect(text.mr, matches(indic), reason: text.en);
          expect(
            text.en.toLowerCase(),
            isNot(contains(RegExp(r'\bevents?\b'))),
          );
        }
        // Short enough to be read at a glance.
        for (final step in tour.steps) {
          expect(step.body.en.length, lessThan(190), reason: step.body.en);
        }
      }
    });
  });

  group('in the app', () {
    final next = find.byKey(const ValueKey('app-tour-next'));
    final card = find.byKey(const ValueKey('app-tour-card'));
    // The finger is only drawn beside a widget that was really found.
    final finger = find.byWidgetPredicate(
      (w) => w is Icon && w.icon == Icons.touch_app_rounded && w.size == 38,
    );

    setUpAll(() async {
      await startShop();
      if (_out.isNotEmpty) await loadIcons();
    });
    tearDownAll(endShop);

    Future<void> save(WidgetTester tester, String name) async {
      if (_out.isEmpty) return;
      await tester.runAsync(() async {
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
      });
    }

    for (final phone in [true, false]) {
      final where = phone ? 'phone' : 'desktop';
      final variant = TargetPlatformVariant.only(
        phone ? TargetPlatform.android : TargetPlatform.macOS,
      );

      testWidgets('$where: Welcome, then one offer for a new module', (
        tester,
      ) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: phone,
          marks: const [],
        );
        expect(find.byType(TourWelcome), findsOneWidget);
        await save(tester, 'welcome');
        await tester.tap(find.byKey(const ValueKey('app-tour-welcome-start')));
        await settle(tester, 16);
        expect(find.byType(TourWelcome), findsNothing);
        expect(card, findsOneWidget);
        // The page below takes no press while the tour runs.
        await tester.tap(find.byKey(const ValueKey('app-tour-stop')));
        await settle(tester);
        expect(card, findsNothing);

        await tester.tap(
          phone
              ? find.descendant(
                  of: find.byType(GlassyBottomNavBar),
                  matching: find.byIcon(Icons.people_rounded),
                )
              : find.text(AppLocalizations.of(_lang).customers).first,
        );
        await settle(tester);
        final offer = find.byKey(const ValueKey('app-tour-offer'));
        expect(offer, findsOneWidget);
        await save(tester, 'offer');
        await tester.tap(find.byKey(const ValueKey('app-tour-offer-show')));
        await settle(tester, 16);
        expect(offer, findsNothing);
        expect(
          find.textContaining(
            '${TourCatalog.byId('customers')!.name.of(_lang)}  ·  1 /',
          ),
          findsOneWidget,
        );
        await closeApp(tester);
      }, variant: variant);
    }

    testWidgets(
      'phone: "?" on a module page, Back stops, page stays',
      (tester) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: true,
          size: _phoneSize,
        );
        expect(find.byType(TourWelcome), findsNothing);
        // A tab has its help in the options drawer.
        expect(find.byKey(const ValueKey('app-tour-help')), findsNothing);
        await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
        await settle(tester);
        final help = find.text(TourWords.help.of(_lang));
        await tester.ensureVisible(help);
        await tester.tap(help);
        await settle(tester);
        expect(card, findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(card, findsNothing);
        final nav = Navigator.of(
          tester.element(
            find.byType(OptimizedDashboardPage, skipOffstage: false),
          ),
        );
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const TourPage(id: 'products', child: EnhancedProductPage()),
          ),
        );
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('app-tour-help')));
        await settle(tester);
        expect(card, findsOneWidget);
        expect(find.byType(EnhancedProductPage), findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(card, findsNothing);
        expect(find.byType(EnhancedProductPage), findsOneWidget);
        expect(AppTour.instance.isSeen('products'), isFalse);
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'Back inside settings or the menu ends the tour cleanly',
      (tester) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: true,
          size: _phoneSize,
        );
        AppTour.instance.start('account');
        await settle(tester, 18);
        expect(find.byType(FlyoutMenu), findsOneWidget);
        expect(card, findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(card, findsNothing);
        expect(find.byType(FlyoutMenu), findsNothing);
        // The main screen is on top again and a new tour can start.
        expect(
          ModalRoute.of(
            tester.element(find.byType(GlassyBottomNavBar)),
          )!.isCurrent,
          isTrue,
        );
        AppTour.instance.start('start');
        await settle(tester);
        expect(card, findsOneWidget);
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'a popup without a header gets a round "?" that explains it',
      (tester) async {
        await openApp(tester, phone: true, still: false, language: _lang);
        final badge = find.byKey(const ValueKey('app-tour-badge'));
        expect(badge, findsNothing);
        final page = tester.element(find.byType(OptimizedDashboardPage));
        var answer = 'open';
        showDialog<bool>(
          context: page,
          builder: (context) => AlertDialog(
            title: const Text('Delete Product?'),
            content: const Text('This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ).then((v) => answer = '$v');
        await settle(tester);
        expect(badge.hitTestable(), findsOneWidget);
        await save(tester, 'badge_dialog');
        await tester.tap(badge);
        await settle(tester);
        expect(card, findsOneWidget);
        expect(badge, findsNothing);
        await tester.tap(next);
        await settle(tester);
        expect(finger, findsOneWidget);
        await save(tester, 'badge_dialog_2');
        // The Back button of the phone ends the tour, not the popup.
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(card, findsNothing);
        expect(find.text('Delete Product?'), findsOneWidget);
        expect(answer, 'open');
        expect(badge.hitTestable(), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await settle(tester);
        expect(answer, 'false');
        expect(badge, findsNothing);
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'a drawer opened by the tour: skip it, go back, or leave with Back',
      (tester) async {
        await openApp(tester, phone: true, still: false, language: _lang);
        final drawer = find.byType(AppFormSheetHeader);
        final skipPart = find.byKey(const ValueKey('app-tour-skip-part'));
        Future<void> toDrawer() async {
          AppTour.instance.start('products');
          await settle(tester, 18);
          for (var i = 0; i < 4 && drawer.evaluate().isEmpty; i++) {
            await tester.tap(next);
            await settle(tester, 22);
          }
          expect(drawer, findsOneWidget);
          expect(skipPart, findsOneWidget);
        }

        await toDrawer();
        await tester.tap(find.byKey(const ValueKey('app-tour-back')));
        await settle(tester, 16);
        expect(drawer, findsNothing);
        expect(card, findsOneWidget);
        await tester.tap(next);
        await settle(tester, 22);
        expect(drawer, findsOneWidget);
        await tester.tap(skipPart);
        await settle(tester, 16);
        expect(drawer, findsNothing);
        expect(card, findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('app-tour-stop')));
        await settle(tester);

        await toDrawer();
        await tester.binding.handlePopRoute();
        await settle(tester, 16);
        expect(drawer, findsNothing);
        expect(card, findsNothing);
        expect(AppTour.instance.isRunning, isFalse);
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'desktop: keys move the tour and Escape stops it',
      (tester) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: false,
        );
        await tester.tap(find.byKey(const ValueKey('app-tour-help')).first);
        await settle(tester);
        expect(find.textContaining('  1 /'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await settle(tester);
        expect(find.textContaining('  2 /'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await settle(tester);
        expect(find.textContaining('  1 /'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        expect(card, findsNothing);
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'desktop: the finger points at the button inside swipe tabs',
      (tester) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: false,
        );
        AppTour.instance.start('purchase_return');
        await settle(tester, 16);
        await tester.tap(next);
        await settle(tester, 12);
        final label = AppLocalizations.of(_lang).startPurchaseReturn;
        final button = tester.getRect(find.text(label).first);
        expect(
          button.inflate(60).contains(tester.getCenter(finger)),
          isTrue,
          reason: '$button ${tester.getCenter(finger)}',
        );
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'the list of tours starts a tour; small phone and big text fit',
      (tester) async {
        await openApp(
          tester,
          still: false,
          language: _lang,
          dark: _dark,
          phone: true,
          size: const Size(320, 568),
        );
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        Navigator.of(
          tester.element(find.byType(OptimizedDashboardPage)),
        ).push(MaterialPageRoute<void>(builder: (_) => const TourHubPage()));
        await settle(tester);
        expect(find.text(TourWords.appTour.of(_lang)), findsOneWidget);
        await save(tester, 'hub_small');
        await tester.tap(find.byKey(const ValueKey('app-tour-open-start')));
        await settle(tester, 18);
        expect(find.byType(TourHubPage), findsNothing);
        for (var i = 0; i < 4; i++) {
          final area = tester.getRect(card);
          expect(area.left, greaterThanOrEqualTo(0));
          expect(area.right, lessThanOrEqualTo(320));
          expect(area.bottom, lessThanOrEqualTo(568));
          await save(tester, 'small_$i');
          await tester.tap(next);
          await settle(tester);
        }
        await closeApp(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  });
}
