import 'dart:io';

import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('scroll arrow copy exists in English, Hindi, and Marathi', () {
    expect(EnglishLocalization.scrollTabsLeft, 'Show previous');
    expect(EnglishLocalization.scrollTabsRight, 'Show more');
    expect(HindiLocalization.scrollTabsLeft, isNotEmpty);
    expect(HindiLocalization.scrollTabsRight, isNotEmpty);
    expect(MarathiLocalization.scrollTabsLeft, isNotEmpty);
    expect(MarathiLocalization.scrollTabsRight, isNotEmpty);
  });

  test('stock, customer, and bill chip rows use the arrow strip', () {
    final stock = File(
      'lib/features/availability/presentation/pages/availability_page.dart',
    ).readAsStringSync();
    expect(stock.contains('AppHorizontalChipStrip'), isTrue);
    expect(stock.contains("_onStockFilterChanged('low_stock')"), isTrue);
    expect(stock.contains("_onStockFilterChanged('out_of_stock')"), isTrue);
    expect(stock.contains("_onStockFilterChanged('expired')"), isTrue);

    final customers = File(
      'lib/features/customer/presentation/widgets/customer_filter_widget.dart',
    ).readAsStringSync();
    expect(customers.contains('AppHorizontalChipStrip'), isTrue);
    expect(customers.contains('CustomerDateFilter.thisMonth'), isTrue);

    final bills = File(
      'lib/features/billing/presentation/pages/bills_list_page.dart',
    ).readAsStringSync();
    expect(bills.contains('AppHorizontalChipStrip'), isTrue);
    expect(bills.contains('_setDateFilter(_BillDateFilter.today)'), isTrue);
  });

  testWidgets('overflowing chip row shows left and right arrows', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 220,
            child: AppHorizontalChipStrip(
              child: Row(
                children: [
                  for (var i = 0; i < 6; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 90,
                        height: 32,
                        child: Text('Chip $i'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    expect(
      find.byKey(const ValueKey('app-horizontal-chip-strip-bar')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Chip 0'), findsOneWidget);
  });

  testWidgets('short chip row stays aligned without arrows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SizedBox(
            width: 400,
            child: AppHorizontalChipStrip(
              child: Row(
                children: [
                  SizedBox(width: 60, height: 32, child: Text('All')),
                  SizedBox(width: 60, height: 32, child: Text('Today')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
    expect(
      find.byKey(const ValueKey('app-horizontal-chip-strip-bar')),
      findsOneWidget,
    );
    expect(find.text('All'), findsOneWidget);
  });
}
