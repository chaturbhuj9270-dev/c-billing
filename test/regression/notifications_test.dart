// Order reminders and low stock alerts. Feature: phone-notifications.
import 'dart:io';

import 'package:c_billing/core/access/app_module.dart';
import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/notifications/app_notifications.dart';
import 'package:c_billing/core/notifications/notification_gateway.dart';
import 'package:c_billing/core/notifications/notification_rules.dart';
import 'package:c_billing/core/notifications/notification_settings.dart';
import 'package:c_billing/core/notifications/notification_settings_page.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeGateway implements NotificationGateway {
  final scheduled = <int, (DateTime, String, String)>{};
  final shown = <(String, String)>[];
  bool allowed = true;
  int scheduleCalls = 0;
  int settingsOpened = 0;
  int permissionAsked = 0;
  String? launch;
  // The service connects to the phone once per app start.
  static late void Function(String) tap;

  @override
  Future<void> initialize(void Function(String payload) onTap) async =>
      tap = onTap;
  @override
  Future<String?> launchPayload() async => launch;
  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> requestPermission() async {
    permissionAsked++;
    return allowed;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
  @override
  Future<Set<int>> pendingIds() async => scheduled.keys.toSet();
  @override
  Future<void> schedule(int id, DateTime at, String title, String body) async {
    scheduleCalls++;
    scheduled[id] = (at, title, body);
  }

  @override
  Future<void> showStock(int id, String title, String body) async =>
      shown.add((title, body));
  @override
  Future<void> cancel(int id) async => scheduled.remove(id);
  @override
  Future<void> cancelAll() async => scheduled.clear();
}

ReminderOrder order(DateTime at, {String key = 'a', List<OrderDate>? items}) =>
    ReminderOrder(
      key: key,
      name: 'Cake',
      customer: 'Asha',
      dates: [OrderDate(at), ...?items],
    );

List<OrderReminder> plan(
  List<ReminderOrder> orders, {
  DateTime? now,
  bool dayBefore = true,
  bool sameDay = true,
}) => NotificationRules.planOrderReminders(
  orders: orders,
  now: now ?? DateTime(2027, 1, 1),
  dayBefore: dayBefore,
  sameDay: sameDay,
  reminderMinutes: 9 * 60,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('when an order is reminded', () {
    test('one day before and on the day, at the reminder time', () {
      final result = plan([order(DateTime(2027, 1, 5, 17))]);
      expect(result.map((r) => r.fireAt), [
        DateTime(2027, 1, 4, 9),
        DateTime(2027, 1, 5, 9),
      ]);
      expect(result.map((r) => r.kind), OrderReminderKind.values);
      expect({for (final r in result) r.id}, hasLength(2));
    });

    test('works over a month and year change', () {
      expect(
        plan([order(DateTime(2027, 3, 1, 17))]).first.fireAt,
        DateTime(2027, 2, 28, 9),
      );
      expect(
        plan([
          order(DateTime(2027, 1, 1, 17)),
        ], now: DateTime(2026, 12, 1)).first.fireAt,
        DateTime(2026, 12, 31, 9),
      );
    });

    test('an order before the reminder time comes one hour earlier', () {
      expect(
        plan([order(DateTime(2027, 1, 5, 7, 30))]).last.fireAt,
        DateTime(2027, 1, 5, 6, 30),
      );
      expect(
        plan([order(DateTime(2027, 1, 5, 9))]).last.fireAt,
        DateTime(2027, 1, 5, 8),
      );
      // Midnight means no time was set.
      expect(
        plan([order(DateTime(2027, 1, 5))]).last.fireAt,
        DateTime(2027, 1, 5, 9),
      );
    });

    test('an order taken today for later today comes one hour before', () {
      final result = NotificationRules.planOrderReminders(
        orders: [
          ReminderOrder(
            key: 'a',
            name: 'Cake',
            customer: 'Asha',
            createdAt: DateTime(2027, 1, 5, 10),
            dates: [OrderDate(DateTime(2027, 1, 5, 17))],
          ),
        ],
        now: DateTime(2027, 1, 5, 10),
        dayBefore: true,
        sameDay: true,
        reminderMinutes: 9 * 60,
      );
      expect(result.single.fireAt, DateTime(2027, 1, 5, 16));
    });

    test('past reminders and switched off kinds are left out', () {
      final at = DateTime(2027, 1, 5, 17);
      expect(plan([order(at)], now: DateTime(2027, 1, 4, 12)), hasLength(1));
      expect(plan([order(at)], now: DateTime(2027, 1, 5, 12)), isEmpty);
      expect(
        plan([order(at)], dayBefore: false).single.kind,
        OrderReminderKind.sameDay,
      );
      expect(
        plan([order(at)], sameDay: false).single.kind,
        OrderReminderKind.dayBefore,
      );
    });

    test('schedule items on other days get their own reminders', () {
      final result = plan([
        order(
          DateTime(2027, 1, 5, 17),
          items: [
            OrderDate(DateTime(2027, 1, 5, 12), 'Setup'),
            OrderDate(DateTime(2027, 1, 7, 12), 'Pickup'),
          ],
        ),
      ]);
      expect(result, hasLength(4));
      expect(result.first.labels, ['Setup']);
      expect(result.first.time, DateTime(2027, 1, 5, 12));
      expect(result.last.labels, ['Pickup']);
    });

    test('keeps the nearest reminders within the phone limit', () {
      final result = plan([
        for (var i = 0; i < 100; i++)
          order(DateTime(2027, 1, 5 + i, 17), key: 'o$i'),
      ]);
      expect(result, hasLength(NotificationRules.maxReminders));
      expect(result.first.fireAt, DateTime(2027, 1, 4, 9));
      expect(result.every((r) => r.id < NotificationRules.stockIdBase), isTrue);
    });

    test('ids stay the same between app starts', () {
      List<int> ids() => [
        for (final r in plan([order(DateTime(2027, 1, 5, 17))])) r.id,
      ];
      expect(ids(), ids());
    });
  });

  group('when stock is reported', () {
    StockItem item(double stock, {String key = 'p', int? min}) =>
        StockItem(key: key, name: key, stock: stock, minLevel: min);
    List<String> alerts(List<StockItem> items, Map<String, int>? previous) => [
      for (final a in NotificationRules.checkStock(
        items: items,
        previous: previous,
      ).alerts)
        a.key,
    ];

    test('limit is the minimum level, or 10', () {
      expect(item(10).level, 1);
      expect(item(10.5).level, 0);
      expect(item(3, min: 2).level, 0);
      expect(item(2, min: 2).level, 1);
      expect(item(0, min: 0).level, 2);
    });

    test('once per drop, and again after restocking', () {
      expect(alerts([item(5)], {'p': 0}), ['p']);
      expect(alerts([item(4)], {'p': 1}), isEmpty);
      expect(alerts([item(0)], {'p': 1}), ['p']);
      expect(alerts([item(50)], {'p': 2}), isEmpty);
    });

    test('a new product is only remembered', () {
      expect(alerts([item(0)], {}), isEmpty);
    });

    test('first check reports low products, not empty ones', () {
      expect(alerts([item(5, key: 'low'), item(0, key: 'none')], null), [
        'low',
      ]);
    });

    test('a product that just got its server id is still known', () {
      final synced = StockItem(
        key: 'srv',
        oldKey: 'local_1',
        name: 'x',
        stock: 5,
      );
      expect(alerts([synced], {'local_1': 0}), ['srv']);
      expect(alerts([synced], {'local_1': 1}), isEmpty);
    });
  });

  group('on the local database', () {
    setupFirebaseCoreMocks();
    late Directory dir;
    late final service = AppNotifications.instance;
    late final orders = EventOrderOfflineController.instance;
    late FakeGateway phone;
    late Set<AppModule> blocked;

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('notifications');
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
          (_) async => const StandardMessageCodec().encodeMessage(<Object?>[
            'auth_$name',
          ]),
        );
        messenger.setMockMethodCallHandler(
          MethodChannel('auth_$name'),
          (_) async => null,
        );
      }
      final poppins = FontLoader('Poppins');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        poppins.addFont(
          rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
        );
      }
      await poppins.load();
      await Firebase.initializeApp();
      SharedPreferences.setMockInitialValues({});
      await LocalDatabase.instance.initialize();
    });
    tearDownAll(() async {
      await LocalDatabase.instance.close();
      await dir.delete(recursive: true);
    });
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      phone = FakeGateway();
      blocked = {};
      service
        ..resetQueue()
        ..gateway = phone
        ..clock = (() => DateTime(2027, 1, 1))
        ..isSyncing = (() => false)
        ..ownerId = (() => 'shop')
        ..canAccess = ((module) => !blocked.contains(module));
      await service.stop();
      await LocalDatabase.instance.db.clearAll();
    });

    Future<EventOrderEntity> addOrder() => orders.addEventOrder(
      orderType: OrderType.salesOrder,
      customerName: 'Asha Patil',
      orderName: 'Birthday cake',
      eventDate: DateTime(2027, 1, 5, 17),
      subEvents: [
        SubEvent(
          id: 's',
          name: 'Setup',
          date: DateTime(2027, 1, 5, 12),
          charges: 300,
        ),
      ],
      advanceAmount: 100,
    );

    test('open orders are scheduled without money', () async {
      await addOrder();
      await service.refresh();
      final texts = phone.scheduled.values.toList()
        ..sort((a, b) => a.$1.compareTo(b.$1));
      expect(texts.map((t) => t.$2), [
        'Order tomorrow: Birthday cake',
        'Order today: Birthday cake',
      ]);
      expect(texts.first.$3, 'Asha Patil · 5 Jan, 12:00 PM · Setup');
      expect('$texts', isNot(contains('₹')));
      expect('$texts', isNot(contains('300')));

      // Nothing changed: the phone is left alone.
      final calls = phone.scheduleCalls;
      await service.refresh();
      expect(phone.scheduleCalls, calls);
    });

    for (final status in [
      OrderStatus.delivered,
      OrderStatus.cancelled,
      OrderStatus.convertedToBill,
    ]) {
      test('a ${status.name} order loses its reminders', () async {
        final row = await addOrder();
        await service.refresh();
        expect(phone.scheduled, hasLength(2));
        row.status = status.index;
        await LocalDatabase.instance.db.saveEventOrder(row);
        await service.refresh();
        expect(phone.scheduled, isEmpty);
      });
    }

    test('moving an order moves its reminders', () async {
      final row = await addOrder();
      await service.refresh();
      row
        ..eventDate = DateTime(2027, 1, 20, 17)
        ..subEvents = [];
      await LocalDatabase.instance.db.saveEventOrder(row);
      await service.refresh();
      expect(
        {for (final s in phone.scheduled.values) s.$1},
        {DateTime(2027, 1, 19, 9), DateTime(2027, 1, 20, 9)},
      );
    });

    test('a reminder the phone delivers late is not cancelled', () async {
      await addOrder();
      await service.refresh();
      service.clock = () => DateTime(2027, 1, 4, 9, 5);
      await service.refresh();
      expect(phone.scheduled, hasLength(2));
      service.clock = () => DateTime(2027, 1, 4, 12);
      await service.refresh();
      expect(phone.scheduled, hasLength(1));
    });

    test(
      'staff without orders access and signed-out phones get none',
      () async {
        await addOrder();
        await service.refresh();
        blocked = {AppModule.events};
        await service.refresh();
        expect(phone.scheduled, isEmpty);
        blocked = {};
        await service.refresh();
        expect(phone.scheduled, hasLength(2));
        await service.stop();
        expect(phone.scheduled, isEmpty);
      },
    );

    test('switching reminders off removes them', () async {
      await addOrder();
      await service.refresh();
      await service.saveSettings(
        const NotificationSettings(dayBefore: false, sameDay: false),
      );
      expect(phone.scheduled, isEmpty);
    });

    // Sales are taken from the open batch and copied to the product.
    Future<void> setStock(int id, double stock) async {
      final db = LocalDatabase.instance.db;
      final batch = (await db.loadBatches()).single
        ..quantityRemaining = stock
        ..isConsumed = stock == 0;
      await db.saveBatch(batch);
      final row = (await db.loadProductById(id))!..currentStock = stock;
      await db.saveProduct(row);
    }

    test('low stock is reported when it happens, once', () async {
      final product = await ProductOfflineController.instance.addProduct(
        name: 'Dolo',
        companyName: '',
        indexNo: 1,
        purchasePrice: 3,
        salesPrice: 6,
        currentStock: 100,
        unit: 'Tablet',
      );
      await service.checkStock();
      expect(phone.shown, isEmpty);

      await setStock(product.id, 8);
      await service.checkStock();
      await setStock(product.id, 7);
      await service.checkStock();
      expect(phone.shown, [('Low Stock: Dolo', 'Only 8 Tablet left')]);

      await setStock(product.id, 0);
      await service.checkStock();
      expect(phone.shown.last.$1, 'Out of Stock: Dolo');
      expect(phone.shown, hasLength(2));
    });

    test('several low products share one notification', () async {
      for (var i = 0; i < 7; i++) {
        await ProductOfflineController.instance.addProduct(
          name: 'P$i',
          companyName: '',
          indexNo: i,
          purchasePrice: 3,
          salesPrice: 6,
          currentStock: i + 1,
          unit: 'Piece',
        );
      }
      await service.checkStock();
      expect(phone.shown.single.$1, '7 products are low on stock');
      expect(phone.shown.single.$2, contains('P0 - Only 1 Piece left'));
      expect(phone.shown.single.$2, endsWith('+2'));
    });

    test('no stock alert without permission, access or the switch', () async {
      await ProductOfflineController.instance.addProduct(
        name: 'Low',
        companyName: '',
        indexNo: 1,
        purchasePrice: 3,
        salesPrice: 6,
        currentStock: 2,
        unit: 'Piece',
      );
      phone.allowed = false;
      await service.checkStock();
      phone.allowed = true;
      blocked = {AppModule.availability};
      await service.checkStock();
      blocked = {};
      await const NotificationSettings(lowStock: false).save();
      await service.checkStock();
      expect(phone.shown, isEmpty);
      await const NotificationSettings().save();
      await service.checkStock();
      expect(phone.shown, hasLength(1));
    });

    test('orders, stock and customer pending stay untouched', () async {
      final db = LocalDatabase.instance.db;
      await CustomerOfflineController.instance.addCustomer(
        name: 'Asha',
        mobile: '9000000001',
      );
      await addOrder();
      Future<String> dump() async => [
        for (final table in db.allTables)
          for (final row
              in await db
                  .customSelect('SELECT * FROM "${table.actualTableName}"')
                  .get())
            '${table.actualTableName}${row.data}',
      ].join('\n');
      final before = await dump();
      await service.refresh();
      await service.checkStock();
      await service.stop();
      expect(await dump(), before);
    });

    test('a tap waits until the shop is open', () async {
      final opened = <String>[];
      await service.isAllowed();
      FakeGateway.tap(stockPayload);
      expect(opened, isEmpty);
      await service.start(opened.add);
      expect(opened, [stockPayload]);
      blocked = {AppModule.events};
      FakeGateway.tap(ordersPayload);
      expect(opened, [stockPayload]);
      await service.stop();
    });

    // The service finishes outside the test's fake clock.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    for (final language in ['English', 'Hindi', 'Marathi']) {
      for (final dark in [false, true]) {
        testWidgets(
          'settings page fits a small phone ($language, dark $dark)',
          (tester) async {
            await LanguageService.instance.setLanguage(language);
            addTearDown(() => LanguageService.instance.setLanguage('English'));
            tester.view.physicalSize = const Size(320, 640);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            phone.allowed = false;
            await tester.pumpWidget(
              MaterialApp(
                theme: dark ? ThemeData.dark() : ThemeData.light(),
                home: const NotificationSettingsPage(),
              ),
            );
            await settle(tester);
            expect(tester.takeException(), isNull);
            expect(
              find.byIcon(Icons.notifications_off_outlined),
              findsOneWidget,
            );
            await tester.tap(find.byType(TextButton).first);
            await settle(tester);
            expect(phone.settingsOpened, 1);

            await tester.tap(find.byType(Switch).first);
            await settle(tester);
            expect((await NotificationSettings.load()).dayBefore, isFalse);
          },
        );

        testWidgets('question is a popup ($language, dark $dark)', (
          tester,
        ) async {
          await LanguageService.instance.setLanguage(language);
          addTearDown(() => LanguageService.instance.setLanguage('English'));
          tester.view.physicalSize = const Size(320, 480);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showNotificationPrompt(context),
                  child: const Text('open'),
                ),
              ),
            ),
          );
          for (final button in [OutlinedButton, FilledButton]) {
            phone.permissionAsked = 0;
            await tester.tap(find.text('open'));
            await settle(tester);
            expect(tester.takeException(), isNull);
            expect(find.byType(AlertDialog), findsOneWidget);
            await tester.tap(find.byType(button));
            await settle(tester);
            expect(find.byType(AlertDialog), findsNothing);
            // Only "Turn on" asks the phone for permission.
            expect(phone.permissionAsked, button == FilledButton ? 1 : 0);
          }
        });
      }
    }
  });
}
