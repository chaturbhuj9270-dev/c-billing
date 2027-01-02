// Payment type of an invoice: change it and filter by it. It is only a label,
// so no amount, balance or stock may change. Features: bill-payment-type,
// customer-ledger.
//   Pictures: flutter test <this file> --dart-define=OUT=/existing/folder
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/billing/domain/utils/bill_payment_type.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart'
    show PaymentMode, PaymentModeExtension;
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_tour_shop.dart';

const _out = String.fromEnvironment('OUT');
final _desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
final _phone = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late final bills = BillOfflineController.instance;
  late final ledger = CustomerTransactionOfflineController.instance;
  late final customers = CustomerOfflineController.instance;
  var next = 0;

  setUpAll(() async {
    await startShop();
    if (_out.isNotEmpty) await loadIcons();
  });
  tearDownAll(endShop);

  /// A credit bill of 500, then one payment for each of [payments].
  Future<({BillEntity bill, String customer, int customerId})> sell(
    List<(double, PaymentMode)> payments,
  ) async {
    final c = await customers.addCustomer(
      name: 'Payer ${++next}',
      mobile: '8${next.toString().padLeft(9, '0')}',
    );
    final customer = 'local_${c.id}';
    final bill = await bills.addBill(
      customerId: customer,
      customerName: c.name,
      items: [
        BillItemEmbedded(
          itemId: 'l',
          productId: 'p$next',
          productName: 'Fan',
          sellingPrice: 500,
          quantity: 1,
          subtotal: 500,
        ),
      ],
      totalQuantity: 1,
      totalAmount: 500,
      finalAmount: 500,
      pendingAmount: 500,
      paymentStatus: BillPaymentStatus.pending,
    );
    final key = 'local_${bill.id}';
    await ledger.addBillTransaction(
      customerId: customer,
      customerName: c.name,
      amount: 500,
      billId: key,
      description: 'Bill #$key',
    );
    var paid = 0.0;
    for (final (amount, mode) in payments) {
      paid += amount;
      await bills.updatePayment(
        id: bill.id,
        paidAmount: paid,
        paymentStatus: paid >= 500
            ? BillPaymentStatus.paid
            : BillPaymentStatus.partiallyPaid,
        paymentMode: mode.value,
      );
      await ledger.addPaymentTransaction(
        customerId: customer,
        customerName: c.name,
        amount: amount,
        paymentMethod: mode.displayName,
        billId: key,
      );
    }
    return (
      bill: (await bills.getBillById(bill.id))!,
      customer: customer,
      customerId: c.id,
    );
  }

  Future<List<CustomerTransactionEntity>> rows(String customer) async =>
      (await ledger.getTransactionsByCustomerId(customer)).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
  Future<List<String?>> methods(String customer) async => [
    for (final t in await rows(customer))
      if (t.transactionType == TransactionType.payment) t.paymentMethod,
  ];
  Future<List<Object?>> money(String customer, int customerId, int bill) async {
    final b = (await bills.getBillById(bill))!;
    return [
      for (final t in await rows(customer))
        (t.id, t.transactionType, t.amount, t.balanceAfter, t.transactionDate),
      (b.paidAmount, b.pendingAmount, b.paymentStatus, b.finalAmount),
      (await customers.getCustomerById(customerId))!.currentPendingAmount,
    ].map((e) => '$e').toList();
  }

  group('change', () {
    test('bill and ledger get the type, every amount stays', () async {
      final s = await sell([(300, PaymentMode.cash)]);
      final before = await money(s.customer, s.customerId, s.bill.id);
      for (final mode in BillPaymentType.choices.reversed) {
        final changed = await bills.changePaymentMode(s.bill.id, mode);
        expect(changed!.paymentMode, mode.value);
        final method = (await methods(s.customer)).single!;
        expect(PaymentModeExtension.fromString(method), mode);
        expect(await money(s.customer, s.customerId, s.bill.id), before);
      }
      // Also after the balance is worked out again from the ledger.
      await ledger.recomputeCustomerPending(s.customer);
      expect(await money(s.customer, s.customerId, s.bill.id), before);
    });

    test('with two payments only the one of that type changes', () async {
      final s = await sell([(200, PaymentMode.cash), (300, PaymentMode.upi)]);
      await bills.changePaymentMode(s.bill.id, PaymentMode.card);
      expect(await methods(s.customer), ['Cash', 'Card']);
    });

    test('a bill without a received payment has no type', () async {
      final s = await sell(const []);
      expect(await bills.changePaymentMode(s.bill.id, PaymentMode.upi), isNull);
      expect((await bills.getBillById(s.bill.id))!.paymentMode, 'CASH');
    });

    test('a walk-in bill can be changed too', () async {
      final bill = await bills.addBill(
        items: const [],
        totalQuantity: 1,
        totalAmount: 50,
        finalAmount: 50,
        paidAmount: 50,
      );
      final changed = await bills.changePaymentMode(bill.id, PaymentMode.upi);
      expect((changed!.paymentMode, changed.paidAmount), ('UPI', 50));
    });
  });

  group('sync', () {
    test('a synced bill and payment are sent again', () async {
      final s = await sell([(500, PaymentMode.cash)]);
      await bills.markAsSynced(s.bill.id, 'srv-a');
      final pay = (await rows(s.customer)).last;
      await ledger.markSyncedWithServerId(pay.id, 'srv-pay-a');
      await bills.changePaymentMode(s.bill.id, PaymentMode.upi);
      expect(
        (await bills.getBillById(s.bill.id))!.syncStatus,
        BillSyncStatus.updated,
      );
      final row = (await ledger.getTransactionById(pay.id))!;
      expect(row.syncStatus, TransactionSyncStatus.updated);
      expect(row.serverId, 'srv-pay-a');
    });

    test('a change from another device reaches the ledger here', () async {
      final s = await sell([(500, PaymentMode.cash)]);
      await bills.markAsSynced(s.bill.id, 'srv-b');
      final pay = (await rows(s.customer)).last;
      await ledger.markSyncedWithServerId(pay.id, 'srv-pay-b');
      final before = await money(s.customer, s.customerId, s.bill.id);
      final stored = (await bills.getBillById(s.bill.id))!;
      await bills.importFromServer([
        {
          ...stored.toSyncPayload(),
          'id': 'srv-b',
          'paymentMode': 'CARD',
          'updatedAt': DateTime.now()
              .add(const Duration(minutes: 1))
              .toIso8601String(),
        },
      ]);
      expect((await bills.getBillById(s.bill.id))!.paymentMode, 'CARD');
      final row = (await ledger.getTransactionById(pay.id))!;
      expect(row.paymentMethod, 'Card');
      expect(row.syncStatus, TransactionSyncStatus.synced);
      expect(await money(s.customer, s.customerId, s.bill.id), before);
    });
  });

  test(
    'a payment taken on the customer page gives the bill its type',
    () async {
      final s = await sell(const []);
      await ledger.addPaymentTransaction(
        customerId: s.customer,
        customerName: 'x',
        amount: 500,
        paymentMethod: 'online',
        allocateToBills: true,
      );
      final bill = (await bills.getBillById(s.bill.id))!;
      expect(
        (bill.paymentMode, bill.paidAmount, bill.pendingAmount),
        ('ONLINE', 500.0, 0.0),
      );
    },
  );

  test('filter: a type needs received money', () {
    bool m(BillPaymentFilter f, double paid, double pending, String mode) =>
        f.matches(paidAmount: paid, pendingAmount: pending, mode: mode);
    expect(m(BillPaymentFilter.cash, 10, 0, 'CASH'), isTrue);
    expect(m(BillPaymentFilter.cash, 0, 10, 'CASH'), isFalse);
    expect(m(BillPaymentFilter.notPaid, 0, 10, 'CASH'), isTrue);
    expect(m(BillPaymentFilter.notPaid, 5, 5, 'UPI'), isFalse);
    expect(m(BillPaymentFilter.upi, 5, 5, 'UPI'), isTrue);
    expect(m(BillPaymentFilter.notPaid, 0, 0, 'CASH'), isFalse);
    expect(m(BillPaymentFilter.all, 0, 0, ''), isTrue);
    expect(
      PaymentModeExtension.fromString('Online Transfer'),
      PaymentMode.online,
    );
  });

  Future<void> picture(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await (await boundary.toImage()).toByteData(
        format: ui.ImageByteFormat.png,
      );
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  for (final (phone, size, language) in const [
    (false, Size(1440, 900), 'English'),
    (false, Size(990, 640), 'Marathi'),
    (true, Size(390, 844), 'English'),
    (true, Size(360, 740), 'Hindi'),
  ]) {
    testWidgets(
      'page: filter, open, change ($language, ${size.width.toInt()})',
      (tester) async {
        late final String name;
        late final int id;
        await tester.runAsync(() async {
          for (final b in await bills.getAllBills()) {
            await LocalDatabase.instance.db.deleteBillById(b.id);
          }
          await sell([(500, PaymentMode.cash)]);
          final s = await sell([(500, PaymentMode.upi)]);
          await sell(const []);
          id = s.bill.id;
          name = s.bill.customerName!;
        });
        await openApp(
          tester,
          phone: phone,
          size: size,
          language: language,
          dark: false,
        );
        await AppTour.instance.openForTest('invoices');
        await settle(tester, 16);
        final shown = find.text(name);
        final list = find.textContaining(RegExp(r'^Payer \d+$'));
        expect(list, findsNWidgets(3));
        expect(tester.takeException(), isNull);
        await picture(tester, 'list_${language}_${size.width.toInt()}');

        final filter = find.byKey(const ValueKey('invoice-payment-filter'));
        // Every bill shows its type in every window size.
        expect(find.text('UPI'), findsOneWidget);
        // On the desktop the filter is in view without moving the filter row.
        if (!phone) expect(filter.hitTestable(), findsOneWidget);
        Future<void> choose(String text) async {
          await tester.ensureVisible(filter);
          await settle(tester, 4);
          await tester.tap(filter);
          await settle(tester, 6);
          await tester.tap(find.widgetWithText(MenuItemButton, text));
          await settle(tester, 8);
        }

        await choose('UPI');
        expect(list, findsOneWidget);
        expect(shown, findsOneWidget);
        await picture(tester, 'upi_${language}_${size.width.toInt()}');

        await tester.tap(shown);
        await settle(tester, 16);
        final edit = find.byKey(const ValueKey('bill-payment-type'));
        await tester.ensureVisible(edit);
        await settle(tester, 4);
        await picture(tester, 'details_${language}_${size.width.toInt()}');
        await tester.tap(edit);
        await settle(tester, 16);
        final card = find.byKey(const ValueKey('bill-pay-type-card'));
        await tester.ensureVisible(card);
        await tester.tap(card);
        await settle(tester, 4);
        expect(tester.takeException(), isNull);
        await picture(tester, 'sheet_${language}_${size.width.toInt()}');
        final save = {
          'English': 'Save Changes',
          'Hindi': 'बदलाव सहेजें',
          'Marathi': 'बदल सेव्ह करा',
        }[language]!;
        await tester.tap(find.text(save));
        await settle(tester, 24);
        late BillEntity after;
        await tester.runAsync(
          () async => after = (await bills.getBillById(id))!,
        );
        expect((after.paymentMode, after.paidAmount), ('CARD', 500.0));
        expect(card, findsNothing, reason: 'the sheet closed');
        expect(edit, findsOneWidget, reason: 'the bill is still open');
        expect(tester.takeException(), isNull);
        await picture(tester, 'after_${language}_${size.width.toInt()}');
        await closeApp(tester);
      },
      variant: phone ? _phone : _desktop,
    );
  }
}
