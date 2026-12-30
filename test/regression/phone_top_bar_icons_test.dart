// Feature: app-tour. The buttons at the end of the phone bar are small plain
// icons, with the help icon of the tour after the buttons of the page.
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester, {double width = 320}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppTopBar(
                title: 'Orders',
                onBack: () {},
                actions: [
                  AppTopBar.action(icon: Icons.refresh_rounded, onTap: () {}),
                  AppTopBar.action(icon: Icons.settings_rounded, onTap: () {}),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Size button(WidgetTester tester, IconData icon) => tester.getSize(
    find.ancestor(of: find.byIcon(icon), matching: find.byType(InkWell)).first,
  );

  testWidgets(
    'phone: small icons, help last, no overflow at 320',
    (tester) async {
      await open(tester);
      expect(tester.takeException(), isNull);
      expect(button(tester, Icons.settings_rounded), const Size(34, 40));
      expect(button(tester, Icons.help_outline_rounded), const Size(34, 40));
      expect(button(tester, Icons.arrow_back_rounded), const Size(40, 40));
      expect(
        tester.getCenter(find.byIcon(Icons.help_outline_rounded)).dx,
        greaterThan(tester.getCenter(find.byIcon(Icons.settings_rounded)).dx),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'desktop keeps its boxed buttons',
    (tester) async {
      await open(tester, width: 1200);
      expect(button(tester, Icons.settings_rounded), const Size(40, 40));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
