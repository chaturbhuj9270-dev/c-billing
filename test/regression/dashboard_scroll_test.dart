import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _PaintCounter extends CustomPainter {
  _PaintCounter(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_PaintCounter oldDelegate) => false;
}

void main() {
  Future<ScrollController> pumpPage(
    WidgetTester tester, {
    double height = 2160,
    VoidCallback? onPaint,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: SingleChildScrollView(
          controller: controller,
          physics: const DashboardScrollPhysics(),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _PaintCounter(onPaint ?? () {}),
              child: SizedBox(height: height, width: 390),
            ),
          ),
        ),
      ),
    );
    return controller;
  }

  testWidgets('dashboard keeps gliding after the finger lifts', (tester) async {
    final controller = await pumpPage(tester);
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, -80),
      1500,
    );
    final atLift = controller.offset;
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(atLift + 100));
    // A normal flick must not run to the end of the page.
    expect(controller.offset, lessThan(controller.position.maxScrollExtent));
  });

  testWidgets('offset stays put when the page grows', (tester) async {
    final controller = await pumpPage(tester, height: 1400);
    controller.jumpTo(700);
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: SingleChildScrollView(
          controller: controller,
          physics: const DashboardScrollPhysics(),
          child: const SizedBox(height: 2400, width: 390),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, 700);
  });

  testWidgets('scrolling does not repaint the page content', (tester) async {
    var paints = 0;
    final controller = await pumpPage(tester, onPaint: () => paints++);
    controller.jumpTo(10);
    await tester.pump();
    paints = 0;
    for (var i = 2; i < 20; i++) {
      controller.jumpTo(i * 10.0);
      await tester.pump();
    }
    expect(paints, 0);
  });

  testWidgets('pull-to-refresh still works when content fits', (tester) async {
    var refreshed = false;
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: RefreshIndicator(
            onRefresh: () async => refreshed = true,
            child: const SingleChildScrollView(
              physics: DashboardScrollPhysics(),
              child: SizedBox(height: 200, width: 390, child: Text('short')),
            ),
          ),
        ),
      ),
    );
    await tester.fling(find.text('short'), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(refreshed, isTrue);
  });
}
