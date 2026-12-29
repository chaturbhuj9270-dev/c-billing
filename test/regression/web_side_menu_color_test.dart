// The web and desktop menu bar is made from the selected theme color, and its text stays readable.
// Feature: desktop-web-shell.
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/features/dashboard/presentation/widgets/web_side_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

void main() {
  final accents = [
    for (final p in AppAccentPaletteX.presets) BrandAccent.forPalette(p),
    BrandAccent.fromPrimary(const Color(0xFF5397AB)),
  ];

  Future<void> show(WidgetTester tester, ThemeData theme) async {
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: theme,
        home: Align(
          alignment: Alignment.centerLeft,
          child: WebSideMenu(
            appName: 'C-Billing',
            sections: const [
              WebMenuSection('', [
                WebMenuItem(0, Icons.receipt, 'Billing'),
                WebMenuItem(1, Icons.description, 'Invoices'),
              ]),
            ],
            selectedIndex: 1,
            onSelect: (_) {},
            expanded: true,
            onToggle: () {},
            toggleTooltip: 'Collapse',
            accountName: 'shop',
            accountTooltip: 'Account',
            onAccount: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  List<Color> bar(WidgetTester tester) {
    final menu = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    return (menu.decoration! as BoxDecoration).gradient!.colors;
  }

  Color text(WidgetTester tester, String label) =>
      tester.widget<Text>(find.text(label)).style!.color!;

  testWidgets('light: theme color, all rows readable', (tester) async {
    for (final accent in [
      ...accents,
      BrandAccent.fromPrimary(const Color(0xFFFFD54F)),
      BrandAccent.fromPrimary(const Color(0xFF808080)),
    ]) {
      await show(tester, AppTheme.lightFor(accent));
      final menu = bar(tester);
      final hue = HSLColor.fromColor(accent.primary);
      final middle = HSLColor.fromColor(menu[2]);
      if (hue.saturation > 0.05) {
        expect((middle.hue - hue.hue).abs() % 360, lessThan(4));
      }
      expect(text(tester, 'Billing'), AppTheme.white);
      expect(_contrast(AppTheme.white, menu.first), greaterThan(3));
      for (final shade in menu.skip(1)) {
        expect(_contrast(AppTheme.white, shade), greaterThan(4.5));
      }
      final row = ShellColors.of(tester.element(find.text('Invoices')));
      for (final shade in row.selected) {
        expect(
          _contrast(text(tester, 'Invoices'), shade),
          greaterThan(4.5),
          reason: '${accent.primary}',
        );
      }
    }
  });

  testWidgets('dark theme keeps its dark menu', (tester) async {
    await show(tester, AppTheme.dark);
    expect(bar(tester).last, AppTheme.darkSurface);
  });

  testWidgets('selected row never shows behind the account tile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 330);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final shot = GlobalKey();
    Future<List<int>> draw(int selected) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightFor(BrandAccent.green),
          home: RepaintBoundary(
            key: shot,
            child: Align(
              alignment: Alignment.centerLeft,
              child: WebSideMenu(
                appName: 'C-Billing',
                sections: [
                  WebMenuSection('', [
                    for (var i = 0; i < 12; i++)
                      WebMenuItem(i, Icons.receipt, 'Row $i'),
                  ]),
                ],
                selectedIndex: selected,
                onSelect: (_) {},
                expanded: true,
                onToggle: () {},
                toggleTooltip: 'Collapse',
                accountName: 'Shop Owner',
                accountTooltip: 'Account',
                onAccount: () {},
              ),
            ),
          ),
        ),
      );
      final top = tester
          .getRect(find.byKey(const ValueKey('web-account-menu')))
          .top
          .round();
      final box =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late List<int> pixels;
      await tester.runAsync(() async {
        final image = await box.toImage();
        final data = await image.toByteData();
        pixels = data!.buffer.asUint8List(top * image.width * 4).toList();
      });
      return pixels;
    }

    // One of the rows just below the visible part would sit under the tile.
    final none = await draw(-1);
    for (var i = 3; i < 9; i++) {
      expect(await draw(i), none, reason: 'row $i');
    }
  });

  test('the menu shows a person name, not the email', () {
    String name(String? profile, String? saved) =>
        AccessControlService.pickAccountName(profile, saved);
    expect(name('Asha Patil', 'Asha'), 'Asha Patil');
    expect(name(' ', ' Asha '), 'Asha');
    expect(name(null, 'Asha'), 'Asha');
    expect(name(null, null), '');
  });

  testWidgets('only shell sections have a clear background', (tester) async {
    late Color inside, outside;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(BrandAccent.green),
        home: Column(
          children: [
            ShellPageArea(
              child: Builder(
                builder: (context) {
                  inside = ShellBackdrop.page(context);
                  return const SizedBox();
                },
              ),
            ),
            Builder(
              builder: (context) {
                outside = ShellBackdrop.page(context);
                expect(outside, AppColors.scaffold(context));
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    expect(inside.a, 0);
    expect(outside.a, 1);
  });
}
