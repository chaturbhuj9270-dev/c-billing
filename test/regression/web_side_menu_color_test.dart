// The web and desktop menu bar has the selected theme color.
// Feature: desktop-web-shell.
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/dashboard/presentation/widgets/web_side_menu.dart';
import 'package:flutter/material.dart';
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

  Color bar(WidgetTester tester) {
    final menu = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    return (menu.decoration! as BoxDecoration).color!;
  }

  Color text(WidgetTester tester, String label) =>
      tester.widget<Text>(find.text(label)).style!.color!;

  testWidgets('light: same color as buttons, selected row readable', (
    tester,
  ) async {
    for (final accent in accents) {
      await show(tester, AppTheme.lightFor(accent));
      expect(bar(tester), accent.primary);
      expect(text(tester, 'Billing'), AppTheme.white);
      expect(
        _contrast(text(tester, 'Billing'), accent.primary),
        greaterThan(3),
      );
      expect(
        _contrast(text(tester, 'Invoices'), accent.container),
        greaterThan(4.5),
      );
    }
  });

  testWidgets('dark theme keeps its dark menu', (tester) async {
    await show(tester, AppTheme.dark);
    expect(bar(tester), AppTheme.darkSurface);
  });
}
