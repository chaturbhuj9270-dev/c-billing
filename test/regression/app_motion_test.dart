// Regression guard: pages, drawers, popups, tabs and the printed paper move,
// and no work, typed text or button waits for or is lost by the movement.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _shots = String.fromEnvironment('SHOTS');
final _screen = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots.isEmpty) return;
  await tester.runAsync(() async {
    final box =
        _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

Widget _app(Widget home, {bool still = false}) => RepaintBoundary(
  key: _screen,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: home,
  ),
);

Widget _buttons(Map<String, void Function(BuildContext)> actions) => Scaffold(
  body: Builder(
    builder: (context) => Column(
      children: [
        for (final MapEntry(:key, :value) in actions.entries)
          TextButton(onPressed: () => value(context), child: Text(key)),
      ],
    ),
  ),
);

void main() {
  void phone(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a page slides in, works, and slides away', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      _app(
        _buttons({
          'go': (context) => showAppPage<void>(
            context,
            const Scaffold(body: Center(child: Text('second'))),
          ),
        }),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final moving = tester.getCenter(find.text('second')).dx;
    await _shot(tester, 'page');
    await tester.pumpAndSettle();
    final landed = tester.getCenter(find.text('second')).dx;
    expect(moving, greaterThan(landed));
    expect(landed, 200);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
    expect(tester.getTopLeft(find.byType(Scaffold)), Offset.zero);
  });

  test('every platform has a page movement; iOS keeps its back swipe', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final builders = theme.pageTransitionsTheme.builders;
      for (final platform in TargetPlatform.values) {
        expect(
          builders[platform],
          platform == TargetPlatform.iOS
              ? isNot(isA<AppPageTransitionsBuilder>())
              : isA<AppPageTransitionsBuilder>(),
        );
      }
    }
  });

  testWidgets('a popup grows, gives back its answer and closes', (
    tester,
  ) async {
    phone(tester);
    bool? answer;
    await tester.pumpWidget(
      _app(
        _buttons({
          'ask': (context) async => answer = await showAppDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Delete?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Yes'),
                ),
              ],
            ),
          ),
        }),
      ),
    );
    await tester.tap(find.text('ask'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final small = tester.getRect(find.byType(Material).last).width;
    await tester.pumpAndSettle();
    expect(small, lessThan(tester.getRect(find.byType(Material).last).width));
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
    expect(find.text('Delete?'), findsNothing);
  });

  testWidgets('a drawer rises and returns its value', (tester) async {
    phone(tester);
    int? picked;
    await tester.pumpWidget(
      _app(
        _buttons({
          'open': (context) async => picked = await showAppBottomSheet<int>(
            context: context,
            builder: (context) => SizedBox(
              height: 300,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(7),
                child: const Text('seven'),
              ),
            ),
          ),
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final moving = tester.getCenter(find.text('seven')).dy;
    await tester.pumpAndSettle();
    expect(moving, greaterThan(tester.getCenter(find.text('seven')).dy));
    await tester.tap(find.text('seven'));
    await tester.pumpAndSettle();
    expect(picked, 7);
  });

  testWidgets('tabs glide in and keep what was typed', (tester) async {
    phone(tester);
    final open = ValueNotifier(0);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ValueListenableBuilder(
            valueListenable: open,
            builder: (context, index, _) => Stack(
              children: [
                for (var i = 0; i < 2; i++)
                  Offstage(
                    offstage: i != index,
                    child: PaneEntrance(
                      active: i == index,
                      from: const Offset(0.06, 0),
                      child: TextField(key: ValueKey(i)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // The first section after sign-in stands still.
    expect(tester.hasRunningAnimations, isFalse);
    await tester.enterText(find.byKey(const ValueKey(0)), 'typed');
    open.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(tester.getTopLeft(find.byKey(const ValueKey(1))).dx, greaterThan(0));
    // Changing again in the middle of the movement is fine.
    open.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('typed'), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dx, 0);
  });

  testWidgets('the receipt comes out once and does not start again', (
    tester,
  ) async {
    phone(tester);
    Widget preview(String text) => _app(
      Scaffold(
        body: PaperFeed(
          child: ColoredBox(
            color: AppTheme.white,
            child: Center(child: Text(text)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(preview('first copy'));
    await tester.pump(const Duration(milliseconds: 380));
    expect(tester.getCenter(find.text('first copy')).dy, lessThan(400));
    await _shot(tester, 'paper');
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('first copy')).dy, 400);

    await tester.pumpWidget(preview('corrected copy'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(find.text('corrected copy')).dy, 400);
  });

  testWidgets('the printer icon stops by itself after the print', (
    tester,
  ) async {
    Widget icon(bool printing) => _app(
      Scaffold(
        body: Center(
          child: PrintingIcon(
            printing: printing,
            size: 200,
            color: Colors.teal,
          ),
        ),
      ),
    );
    await tester.pumpWidget(icon(true));
    await tester.pump(const Duration(milliseconds: 350));
    await _shot(tester, 'printer');
    await tester.pump(const Duration(seconds: 3));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(icon(false));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.print_rounded), findsOneWidget);
  });

  testWidgets('no movement when the device asks for none', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              PrintingIcon(printing: true),
              Expanded(child: PaperFeed(child: Text('paper'))),
            ],
          ),
        ),
        still: true,
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byIcon(Icons.print_rounded), findsOneWidget);
  });

  testWidgets('a saving Print button cannot be pressed twice', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: AppPillButton(
            label: 'Print',
            icon: Icons.print_rounded,
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(AppPillButton));
    await tester.pump();
    expect(taps, 0);
    expect(find.byType(PrintingIcon), findsOneWidget);
  });
}
