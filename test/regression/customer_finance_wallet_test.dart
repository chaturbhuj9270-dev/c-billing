import 'dart:io';

import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/customer/domain/customer_finance_load_policy.dart';
import 'package:c_billing/features/customer/presentation/widgets/customer_filter_widget.dart';
import 'package:c_billing/features/customer/presentation/widgets/customer_list_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finance repairs ledger only on an explicit open or refresh', () {
    expect(customerFinanceShouldRepairLedger(silent: false), isTrue);
    expect(customerFinanceShouldRepairLedger(silent: true), isFalse);
  });

  test('wallet copy exists in English, Hindi, and Marathi', () {
    expect(EnglishLocalization.customerWallet, 'Wallet');
    expect(EnglishLocalization.customerCredit, 'Credit');
    expect(EnglishLocalization.financeHistory, 'Finance History');
    expect(HindiLocalization.customerWallet, isNotEmpty);
    expect(HindiLocalization.customerCredit, isNotEmpty);
    expect(MarathiLocalization.customerWallet, isNotEmpty);
    expect(MarathiLocalization.customerCredit, isNotEmpty);
  });

  test('finance silent reload does not repair, and wallet opens finance', () {
    final finance = File(
      'lib/features/customer/presentation/pages/customer_finance_page.dart',
    ).readAsStringSync();
    expect(finance.contains('customerFinanceShouldRepairLedger'), isTrue);
    expect(finance.contains('_loadData(silent: true)'), isTrue);
    expect(
      finance.contains('getAllEventOrders'),
      isFalse,
      reason: 'wallet open must not scan every event order',
    );

    final page = File(
      'lib/features/customer/presentation/pages/enhanced_customer_page.dart',
    ).readAsStringSync();
    expect(page.contains('onFinanceTap: _openCustomerFinance'), isTrue);
    expect(page.contains('_openCustomerFinance(customer)'), isTrue);
  });

  final customer = <String, dynamic>{
    'firstName': 'Virat',
    'lastName': 'Banakar',
    'contact': '9850345256',
    'address': 'Newasa',
    'currentPendingAmount': 0.0,
    'isSynced': true,
    'createdAt': DateTime(2026, 1, 1),
  };

  Future<void> pumpList(
    WidgetTester tester, {
    required VoidCallback onCustomerTap,
    required VoidCallback onFinanceTap,
    required VoidCallback onTransactionsTap,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CustomerListWidget(
            customers: [customer],
            isLoading: false,
            searchQuery: '',
            sortField: CustomerSortField.createdDate,
            sortAscending: false,
            onRefresh: () async {},
            onCustomerTap: (_) => onCustomerTap(),
            onFinanceTap: (_) => onFinanceTap(),
            onTransactionsTap: (_) => onTransactionsTap(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('mobile wallet tap opens finance and not the details sheet', (
    tester,
  ) async {
    var customerTaps = 0;
    var financeTaps = 0;
    var transactionTaps = 0;
    await pumpList(
      tester,
      onCustomerTap: () => customerTaps++,
      onFinanceTap: () => financeTaps++,
      onTransactionsTap: () => transactionTaps++,
    );

    await tester.tap(find.byIcon(Icons.account_balance_wallet_rounded));
    await tester.pump();
    expect(financeTaps, 1);
    expect(customerTaps, 0);
    expect(transactionTaps, 0);

    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    await tester.pump();
    expect(transactionTaps, 1);
    expect(customerTaps, 0);

    await tester.tap(find.text('Virat Banakar'));
    await tester.pump();
    expect(customerTaps, 1);
  });

  testWidgets('desktop wallet tap opens finance and not the row', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    var customerTaps = 0;
    var financeTaps = 0;
    await pumpList(
      tester,
      size: const Size(1280, 800),
      onCustomerTap: () => customerTaps++,
      onFinanceTap: () => financeTaps++,
      onTransactionsTap: () {},
    );

    await tester.tap(find.byIcon(Icons.account_balance_wallet_outlined));
    await tester.pump();
    expect(financeTaps, 1);
    expect(customerTaps, 0);
    debugDefaultTargetPlatformOverride = null;
  });
}
