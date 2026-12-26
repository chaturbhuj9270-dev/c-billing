// One order flow on the real local database: order money and customer ledger.
// Features: event-order-cancel, orders-module-branding.
import 'dart:io';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/event_service_charge.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/event_order/presentation/cubit/event_order_cubit.dart';
import 'package:c_billing/features/event_order/presentation/pages/event_order_screen.dart';
import 'package:c_billing/features/event_order/presentation/widgets/order_add_items_sheet.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;
  late String customerId;
  late final orders = EventOrderOfflineController.instance;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('order_flow');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    for (final name in [
      'registerIdTokenListener',
      'registerAuthStateListener',
    ]) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_auth_platform_interface.'
        'FirebaseAuthHostApi.$name',
        (_) async =>
            const StandardMessageCodec().encodeMessage(<Object?>['auth_$name']),
      );
      messenger.setMockMethodCallHandler(
        MethodChannel('auth_$name'),
        (_) async => null,
      );
    }
    // The wide default test font would overflow rows that fit in the app.
    final poppins = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      poppins.addFont(
        rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
      );
    }
    await poppins.load();
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();
    final products = ProductOfflineController.instance;
    await products.addProduct(
      name: 'Dolo',
      companyName: 'Micro',
      indexNo: 11,
      purchasePrice: 3,
      salesPrice: 6,
      currentStock: 100,
      unit: 'Tablet',
      packUnit: 'Strip',
      unitsPerPack: 10,
      packSalesPrice: 50,
    );
    await products.addProduct(
      name: 'Cake',
      companyName: '',
      indexNo: 12,
      purchasePrice: 90,
      salesPrice: 250,
      currentStock: 0,
      unit: 'Piece',
    );
    final customer = await CustomerOfflineController.instance.addCustomer(
      name: 'Asha Patil',
      mobile: '9000000001',
    );
    customerId = '${customer.id}';
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> show(WidgetTester tester, Widget page, {double h = 2000}) async {
    tester.view.physicalSize = Size(390, h);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(create: (_) => EventOrderCubit(), child: page),
      ),
    );
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<double> pending() async =>
      (await LocalDatabase.instance.db.loadCustomers())
          .firstWhere((c) => '${c.id}' == customerId)
          .currentPendingAmount;

  /// An order saved by an older version with "Event" selected.
  Future<EventOrderEntity> oldBooking({String? serverId}) async {
    final row = await orders.addEventOrder(
      orderType: OrderType.event,
      customerId: customerId,
      customerName: 'Asha Patil',
      customerContact: '9000000001',
      orderName: 'Hall decoration',
      description: 'Old description',
      eventDate: DateTime(2027, 1, 5, 10),
      eventCharges: 500,
      subEvents: [
        SubEvent(
          id: 's',
          name: 'Setup',
          date: DateTime(2027, 1, 5),
          charges: 300,
        ),
      ],
      advanceAmount: 400,
    );
    if (serverId != null) {
      row.serverId = serverId;
      row.syncStatus = EventOrderSyncStatus.synced;
      await LocalDatabase.instance.db.saveEventOrder(row);
    }
    return row;
  }

  for (final serverId in [null, 'aB3dE6gH9jK2mN5pQ8sT']) {
    final kind = serverId == null ? 'unsynced' : 'synced';
    testWidgets('editing an old $kind booking keeps its money', (tester) async {
      final row = (await tester.runAsync(
        () => oldBooking(serverId: serverId),
      ))!;
      await show(tester, EventOrderScreen(existingOrder: row.toDomain()));
      expect(find.text('Setup'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Hall decoration'),
        'Hall decoration 2',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Old description'),
        '',
      );
      await tester.tap(find.text('Update Order'));
      await settle(tester);

      final saved = (await tester.runAsync(
        () => orders.getEventOrderById(row.id),
      ))!;
      expect(saved.orderName, 'Hall decoration 2');
      expect(saved.description, '');
      expect(saved.orderType, OrderType.event.index);
      expect(saved.totalAmount, 800);
      expect(saved.advanceAmount, 400);
      expect(saved.remainingAmount, 400);
      if (serverId != null) {
        expect(saved.syncStatus, EventOrderSyncStatus.updated);
      }
      expect(await tester.runAsync(pending), 0);
      await close(tester);
    });
  }

  testWidgets('a new order is saved as an order, without a type choice', (
    tester,
  ) async {
    await show(tester, const EventOrderScreen());
    expect(
      find.textContaining(RegExp('event', caseSensitive: false)),
      findsNothing,
    );
    await tester.tap(find.text('Enter details manually'));
    await settle(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Customer Name *'),
      'Ravi',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Order Name *'),
      'Cake order',
    );
    await tester.tap(find.text('Save Order'));
    await settle(tester);
    final saved = (await tester.runAsync(
      orders.getAllEventOrders,
    ))!.firstWhere((o) => o.orderName == 'Cake Order');
    expect(saved.orderType, OrderType.salesOrder.index);
    expect(saved.customerName, 'Ravi');
    await close(tester);
  });

  testWidgets('order charges and advance give the right due', (tester) async {
    await tester.runAsync(() async {
      final before = await pending();
      final row = await orders.addEventOrder(
        orderType: OrderType.salesOrder,
        customerId: customerId,
        customerName: 'Asha Patil',
        orderName: 'Delivery',
        eventDate: DateTime(2027, 1, 6),
        serviceCharges: const [
          EventServiceCharge(id: 'c', description: 'Labour', amount: 250),
        ],
        advanceAmount: 100,
      );
      expect(row.totalAmount, 250);
      expect(row.remainingAmount, 150);
      // Booking an order never writes the customer ledger.
      expect(await pending(), before);
    });
  });

  testWidgets('products are added like on the billing page', (tester) async {
    await show(tester, const EventOrderScreen());
    await tester.tap(find.text('Enter details manually'));
    await settle(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Customer Name *'),
      'Ravi',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Order Name *'),
      'Medicine order',
    );
    await tester.tap(find.byTooltip('Search products...'));
    await settle(tester);

    // 2 Strip of 10 at 50 per strip is 20 tablets for exactly 100.
    await tester.tap(find.text('Dolo'));
    await settle(tester);
    await tester.tap(find.text('STRIP'));
    await tester.enterText(find.byKey(const Key('order_qty')), '2');
    await tester.pump();
    await tester.tap(find.text('Add to Order'));
    await settle(tester);

    // The drawer stays open; no stock does not block an order.
    await tester.tap(find.text('Cake'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('order_rate')), '200');
    await tester.enterText(find.byKey(const Key('order_discount')), '10');
    await tester.pump();
    await tester.tap(find.text('Add to Order'));
    await settle(tester);
    expect(find.text('2 items'), findsWidgets);
    await tester.tap(find.text('Done'));
    await settle(tester);

    // The same product by code raises its line instead of adding a new one,
    // also for a product that is not synced yet.
    await tester.enterText(
      find.widgetWithText(TextField, 'Product code or barcode'),
      '12',
    );
    await settle(tester);
    await settle(tester);
    expect(find.byType(OrderQuantityField), findsNWidgets(2));

    // Type a quantity in the line.
    await tester.enterText(find.byType(OrderQuantityField).last, '3');
    await settle(tester);

    await tester.tap(find.text('Save Order'));
    await settle(tester);
    final saved = (await tester.runAsync(
      orders.getAllEventOrders,
    ))!.firstWhere((o) => o.orderName == 'Medicine Order');
    expect(saved.items, hasLength(2));
    final dolo = saved.items[0].toDomain();
    final cake = saved.items[1].toDomain();
    expect(dolo.quantity, 20);
    expect(dolo.total, closeTo(100, 0.0001));
    expect(cake.quantity, 3);
    expect(cake.total, closeTo(540, 0.0001));
    expect(saved.totalAmount, closeTo(640, 0.0001));
    await close(tester);
  });

  testWidgets('swiping a line away removes only that line', (tester) async {
    final row = (await tester.runAsync(
      () => orders.addEventOrder(
        orderType: OrderType.salesOrder,
        customerName: 'Ravi',
        orderName: 'Two lines',
        eventDate: DateTime(2027, 1, 6),
        items: [
          for (final n in ['Pen', 'Book'])
            OrderItem.fromProductData(
              id: n,
              productId: n,
              productName: n,
              quantity: 1,
              rate: 10,
            ),
        ],
      ),
    ))!;
    await show(tester, EventOrderScreen(existingOrder: row.toDomain()));
    await tester.drag(find.text('Pen'), const Offset(-380, 0));
    await settle(tester);
    expect(find.text('Pen'), findsNothing);
    expect(find.text('Book'), findsOneWidget);
    await close(tester);
  });

  testWidgets('order charges and schedule count in total and due', (
    tester,
  ) async {
    await show(tester, const EventOrderScreen(), h: 3000);
    Finder amount(String label) => find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Column))
          .first,
      matching: find.byType(TextFormField),
    );
    Finder field(String hint) => find.widgetWithText(TextFormField, hint);

    // Amounts start empty with a placeholder, not with 0.
    expect(find.text('Enter amount'), findsNWidgets(2));
    expect(find.widgetWithText(TextFormField, '0'), findsNothing);

    await tester.tap(find.text('Enter details manually'));
    await settle(tester);
    await tester.enterText(field('Customer Name *'), 'Ravi');
    await tester.enterText(field('Order Name *'), 'Hall');
    // An advance above the total is refused and does not leave a 0 behind.
    await tester.enterText(amount('Advance Amount Received'), '50');
    await settle(tester);
    expect(find.widgetWithText(TextFormField, '0.00'), findsNothing);

    await tester.enterText(amount('Additional Order Charges'), '500.50');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.byTooltip('Add Schedule Item'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Name *'), 'Setup');
    await tester.enterText(find.widgetWithText(TextField, 'Charges *'), '300');
    await tester.tap(find.text('Add').last);
    await settle(tester);
    await tester.enterText(amount('Advance Amount Received'), '200');
    await settle(tester);
    final before = (await tester.runAsync(pending))!;
    await tester.tap(find.text('Save Order'));
    await settle(tester);

    Future<EventOrderEntity> saved() async => (await tester.runAsync(
      orders.getAllEventOrders,
    ))!.firstWhere((o) => o.orderName == 'Hall');
    var row = await saved();
    expect(row.subEvents, hasLength(1));
    expect(row.totalAmount, 800.50);
    expect(row.advanceAmount, 200);
    expect(row.remainingAmount, 600.50);
    expect(await tester.runAsync(pending), before);
    await close(tester);

    // Switch off: asks first, then the schedule no longer counts.
    await show(
      tester,
      EventOrderScreen(existingOrder: row.toDomain()),
      h: 3000,
    );
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('Setup'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Setup'), findsNothing);
    await tester.tap(find.text('Update Order'));
    await settle(tester);
    row = await saved();
    expect(row.subEvents, isEmpty);
    expect(row.totalAmount, 500.50);
    expect(row.remainingAmount, 300.50);
    await close(tester);
  });

  testWidgets('cancel with refund credits the ledger once', (tester) async {
    await tester.runAsync(() async {
      final row = await oldBooking();
      final before = await pending();
      final cubit = EventOrderCubit();
      final ok = await cubit.cancelEventOrder(
        orderId: 'local_${row.id}',
        reason: 'Customer asked',
      );
      expect(ok, isTrue);
      expect(await pending(), before - 400);
      // A second cancel must not give the advance back again.
      await cubit.cancelEventOrder(orderId: 'local_${row.id}', reason: 'Again');
      expect(await pending(), before - 400);
      final entries =
          (await CustomerTransactionOfflineController.instance
                  .getTransactionsByCustomerId(customerId))
              .where((t) => t.referenceId == 'local_${row.id}')
              .toList();
      expect(entries, hasLength(1));
      expect(entries.single.amount, -400);
      expect(entries.single.description, startsWith('Order cancel'));
      await cubit.close();
    });
  });
}
