// Theme drawer: nothing changes until Apply theme. Feature: app-ui-font.
import 'package:c_billing/core/services/theme_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/dashboard/presentation/widgets/theme_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<(ThemeMode, AppAccentPalette, Color?, AppFont)> applied;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeService.instance.init();
    applied = [];
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightFor(BrandAccent.green),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => SizedBox(
                height: size.height * 0.92,
                child: ThemeSheet(
                  scrollController: ScrollController(),
                  onApply: (mode, accent, custom, font) async =>
                      applied.add((mode, accent, custom, font)),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey<T>(WidgetTester tester, T value) async {
    final target = find.byKey(ValueKey<T>(value));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('applies the drafted mode, font and colour once', (tester) async {
    await open(tester);
    await tapKey(tester, ThemeMode.light);
    await tapKey(tester, AppFont.rubik);
    await tapKey(tester, AppAccentPalette.maroon);
    expect(applied, isEmpty);
    await tester.tap(find.text('Apply theme'));
    await tester.pumpAndSettle();
    expect(applied, [
      (ThemeMode.light, AppAccentPalette.maroon, null, AppFont.rubik),
    ]);
    expect(find.byType(ThemeSheet), findsNothing);
  });

  testWidgets('Cancel, close and an unchanged Apply save nothing', (
    tester,
  ) async {
    await open(tester);
    await tapKey(tester, AppFont.inter);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeSheet), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeSheet), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply theme'));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeSheet), findsNothing);
    expect(applied, isEmpty);
  });

  testWidgets('dark mode hides the light accent colours', (tester) async {
    await open(tester);
    await tapKey(tester, ThemeMode.light);
    expect(find.byKey(const ValueKey(AppAccentPalette.green)), findsOneWidget);
    await tapKey(tester, ThemeMode.dark);
    expect(find.byKey(const ValueKey(AppAccentPalette.green)), findsNothing);
  });

  testWidgets('fits a small phone', (tester) async {
    await open(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    expect(find.text('Apply theme'), findsOneWidget);
  });
}
