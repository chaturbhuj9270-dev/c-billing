import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/common_widgets/glassy_bottom_nav_bar.dart';

const _items = [
  GlassyNavItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
  GlassyNavItem(icon: Icons.people_rounded, label: 'Customers'),
  GlassyNavItem(
    icon: Icons.receipt_long_rounded,
    label: 'Billing',
    isPrimary: true,
  ),
  GlassyNavItem(icon: Icons.event_available_rounded, label: 'Stock'),
  GlassyNavItem(icon: Icons.shopping_cart_rounded, label: 'Purchase'),
];

Widget _host({
  required int selected,
  required ValueChanged<int> onTap,
  ThemeData? theme,
  double width = 360,
}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: width,
          child: GlassyBottomNavBar(
            selectedIndex: selected,
            onTap: onTap,
            items: _items,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows every tab label and icon', (tester) async {
    await tester.pumpWidget(_host(selected: 0, onTap: (_) {}));
    for (final item in _items) {
      expect(find.text(item.label), findsOneWidget);
      expect(find.byIcon(item.icon), findsOneWidget);
    }
  });

  testWidgets('tapping a tab reports its index', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(_host(selected: 0, onTap: taps.add));
    await tester.tap(find.text('Billing'));
    await tester.tap(find.text('Purchase'));
    await tester.tap(find.byIcon(Icons.people_rounded));
    expect(taps, [2, 4, 1]);
  });

  testWidgets('tapping the selected tab is still forwarded', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(_host(selected: 2, onTap: taps.add));
    await tester.tap(find.text('Billing'));
    expect(taps, [2]);
  });

  testWidgets('the bar floats with side margins and rounded-rectangle corners', (tester) async {
    await tester.pumpWidget(_host(selected: 0, onTap: (_) {}));
    final bar = find.byType(GlassyBottomNavBar);
    final decorated = find.descendant(
      of: bar,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).borderRadius ==
                BorderRadius.circular(GlassyBottomNavBar.barRadius),
      ),
    );
    expect(decorated, findsOneWidget);
    final rect = tester.getRect(decorated);
    expect(rect.height, GlassyBottomNavBar.barHeight);
    // Not a full capsule: corners are well under half the height.
    expect(GlassyBottomNavBar.barRadius, lessThan(rect.height / 2));
    expect(GlassyBottomNavBar.pillRadius, lessThan(rect.height / 2));
    // Margin on both sides: narrower than the host.
    final host = tester.getRect(find.byType(GlassyBottomNavBar));
    expect(rect.left - host.left, greaterThanOrEqualTo(16));
    expect(host.right - rect.right, greaterThanOrEqualTo(16));
  });

  testWidgets('the selected pill slides to the new tab', (tester) async {
    var selected = 0;
    late StateSetter setHost;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHost = setState;
              return Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 360,
                  child: GlassyBottomNavBar(
                    selectedIndex: selected,
                    onTap: (_) {},
                    items: _items,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    Rect pill() {
      final f = find.descendant(
        of: find.byType(GlassyBottomNavBar),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border != null &&
              (w.decoration as BoxDecoration).gradient != null &&
              (w.decoration as BoxDecoration).boxShadow != null &&
              (w.decoration as BoxDecoration).boxShadow!.length == 1,
        ),
      );
      return tester.getRect(f.first);
    }

    final first = pill();
    setHost(() => selected = 3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final moved = pill();
    expect(moved.left, greaterThan(first.left + 100));
    expect(moved.width, closeTo(first.width, 0.5));
    expect(moved.height, lessThan(GlassyBottomNavBar.barHeight));
  });

  testWidgets('renders in dark theme and on a narrow screen without errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        selected: 1,
        onTap: (_) {},
        theme: ThemeData.dark(),
        width: 320,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Customers'), findsOneWidget);
  });
}
