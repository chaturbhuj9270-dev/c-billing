import 'dart:io';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/unit_chain_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _keyboard = 850.0;

Future<void> _open(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(1080, 2412);
  t.view.devicePixelRatio = 2.55;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showAddCustomUnitSheet(
            context: context,
            localizations: AppLocalizations('English'),
            availableUnits: const [
              'Item', 'Qty', 'Kg', 'Grams', 'Ltr', 'Pcs', //
              'Tablet', 'Bottle', 'Strip', 'Box', 'Pack',
            ],
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  await t.tap(find.text('Master units'));
  await t.pumpAndSettle();
}

Finder get _levels => find.byType(UnitChainLevelEditor);
Finder _field(int i) => find.byType(TextField).at(i);

/// Taps "+" and returns only if the finger can really reach the button.
Future<void> _plus(WidgetTester t, String parent) async {
  final button = find.text('Add unit inside $parent');
  await t.ensureVisible(button);
  await t.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await t.tap(button);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('opens as a drawer and never asks for a quantity', (t) async {
    await _open(t);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    expect(find.byType(UnitQtyField), findsNothing);
    expect(find.textContaining('How many'), findsNothing);
  });

  for (final keyboard in [0.0, _keyboard]) {
    testWidgets('+ shows the new level (keyboard $keyboard)', (t) async {
      await _open(t);
      if (keyboard > 0) {
        await t.showKeyboard(_field(0));
        t.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await t.pumpAndSettle();
      }
      await _plus(t, 'Item');
      expect(_levels, findsNWidgets(2));
      expect(find.text('What is inside 1 Item?').hitTestable(), findsOneWidget);
      expect(_field(2).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('three nested units, then no more; removing drops the rest', (
    t,
  ) async {
    await _open(t);
    await t.enterText(_field(0), 'Bunch');
    await t.enterText(_field(1), 'Box');
    await t.pumpAndSettle();
    await _plus(t, 'Box');
    await t.enterText(_field(2), 'Bottle');
    await t.pumpAndSettle();
    await _plus(t, 'Bottle');
    await t.enterText(_field(3), 'ml');
    await t.pumpAndSettle();
    expect(find.text('Bunch → Box → Bottle → ml'), findsOneWidget);
    expect(find.textContaining('Add unit inside'), findsNothing);

    await t.ensureVisible(find.byIcon(Icons.close_rounded).at(1));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.close_rounded).at(1));
    await t.pumpAndSettle();
    expect(_levels, findsOneWidget);
    expect(find.text('Bunch → Box'), findsOneWidget);
  });

  testWidgets('a mistake is explained inside the drawer', (t) async {
    await _open(t);
    await t.tap(find.text('Add'));
    await t.pumpAndSettle();
    expect(find.text('Please enter a unit name').hitTestable(), findsOneWidget);

    await t.enterText(_field(0), 'Bunch');
    await t.enterText(_field(1), 'Box');
    await t.pumpAndSettle();
    await t.tap(find.text('Add'));
    await t.pumpAndSettle();
    expect(find.textContaining('Box is a master unit'), findsOneWidget);
    expect(UnitCatalogService.instance.findByName('Bunch'), isNull);
  });

  test('purchase and product forms have no "bottles inside" switch', () {
    const dir = 'lib/features/inventory_management/presentation/pages';
    for (final f in ['purchase_page.dart', 'enhanced_product_page.dart']) {
      final code = File('$dir/$f').readAsStringSync();
      expect(code, isNot(contains('nestedPackToggle')), reason: f);
      // Products already saved with bottles still show their own fields.
      expect(code, contains('bottlesPerPackLabel'), reason: f);
    }
  });
}
