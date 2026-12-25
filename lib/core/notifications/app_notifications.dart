import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../access/access_control_service.dart';
import '../access/app_module.dart';
import '../access/tenant_context.dart';
import '../database/local_store.dart';
import '../localization/app_localizations.dart';
import '../services/language_service.dart';
import '../services/local_database.dart';
import '../services/sync_bootstrap.dart';
import 'notification_gateway.dart';
import 'notification_rules.dart';
import 'notification_settings.dart';

/// Order reminders and low stock alerts on this phone.
///
/// Reads orders and stock from the local database only. It never writes
/// orders, stock, bills or the customer ledger.
class AppNotifications with WidgetsBindingObserver {
  AppNotifications._();
  static final AppNotifications instance = AppNotifications._();

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @visibleForTesting
  NotificationGateway gateway = PluginNotificationGateway();
  @visibleForTesting
  DateTime Function() clock = DateTime.now;
  @visibleForTesting
  bool Function() isSyncing = () => SyncBootstrap.isSyncing;
  @visibleForTesting
  String? Function() ownerId = () => TenantContext.dataOwnerIdOrNull;
  @visibleForTesting
  bool Function(AppModule module) canAccess = (module) =>
      AccessControlService.instance.canAccess(module);

  static const _settleDelay = Duration(seconds: 4);

  void Function(String payload)? _onOpen;
  String? _waitingPayload;
  Future<void>? _ready;
  bool _listening = false;
  final List<StreamSubscription<void>> _subscriptions = [];
  Timer? _ordersTimer;
  Timer? _stockTimer;
  Future<void> _queue = Future.value();
  String? _lastPlan;
  int _nextStockId = 0;

  bool get canRemindOrders => canAccess(AppModule.events);
  bool get canAlertStock => canAccess(AppModule.availability);

  /// Starts once the signed-in shop is open. [onOpen] gets the tapped payload.
  Future<void> start(void Function(String payload) onOpen) async {
    if (!isSupported) return;
    _onOpen = onOpen;
    try {
      await _ensureReady();
      _listen();
      _deliverWaiting();
      await refresh();
    } catch (e) {
      debugPrint('[AppNotifications] start failed: $e');
    }
  }

  void detach(void Function(String payload) onOpen) {
    if (_onOpen == onOpen) _onOpen = null;
  }

  Future<void> _ensureReady() => _ready ??= () async {
    try {
      await gateway.initialize(_onTap);
      _waitingPayload ??= await gateway.launchPayload();
    } catch (_) {
      _ready = null;
      rethrow;
    }
  }();

  void _onTap(String payload) {
    _waitingPayload = payload;
    _deliverWaiting();
  }

  void _deliverWaiting() {
    final payload = _waitingPayload;
    final open = _onOpen;
    if (payload == null || open == null) return;
    _waitingPayload = null;
    if (payload == ordersPayload && !canRemindOrders) return;
    if (payload == stockPayload && !canAlertStock) return;
    open(payload);
  }

  void _listen() {
    if (_listening) return;
    final db = LocalDatabase.instance.db;
    _listening = true;
    WidgetsBinding.instance.addObserver(this);
    LanguageService.instance.addListener(_ordersChanged);
    _subscriptions.addAll([
      db
          .tableUpdates(TableUpdateQuery.onTable(db.eventOrderRecords))
          .listen((_) => _ordersChanged()),
      db
          .tableUpdates(
            TableUpdateQuery.onAllTables([
              db.productRecords,
              db.purchaseBatchRecords,
            ]),
          )
          .listen((_) => _stockChanged()),
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null) unawaited(stop());
      }),
    ]);
  }

  /// Signed out: nothing of this shop may appear on the phone any more.
  Future<void> stop() async {
    _listening = false;
    WidgetsBinding.instance.removeObserver(this);
    LanguageService.instance.removeListener(_ordersChanged);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _ordersTimer?.cancel();
    _stockTimer?.cancel();
    _waitingPayload = null;
    await _enqueue(() async {
      _lastPlan = null;
      await gateway.cancelAll();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  /// Brings reminders and the stock check up to date.
  Future<void> refresh() {
    _stockChanged();
    return _enqueue(_syncOrderReminders);
  }

  // Saves come in bursts (one sync writes many rows), so wait for quiet.
  void _ordersChanged() {
    _ordersTimer?.cancel();
    _ordersTimer = Timer(
      _settleDelay,
      () => unawaited(_enqueue(_syncOrderReminders)),
    );
  }

  void _stockChanged() {
    if (!_listening) return;
    _stockTimer?.cancel();
    _stockTimer = Timer(_settleDelay, () {
      // Half-downloaded batches look like missing stock.
      if (isSyncing()) {
        _stockChanged();
      } else {
        unawaited(_enqueue(checkStock));
      }
    });
  }

  /// Work queued under a widget test's fake clock would never finish.
  @visibleForTesting
  void resetQueue() => _queue = Future.value();

  Future<void> _enqueue(Future<void> Function() job) => _queue = _queue.then((
    _,
  ) async {
    try {
      await job();
    } catch (e) {
      debugPrint('[AppNotifications] $e');
    }
  });

  // ── Permission and settings ────────────────────────────────────────────

  Future<bool> isAllowed() async {
    if (!isSupported) return false;
    await _ensureReady();
    return gateway.isAllowed();
  }

  /// Asks the system. Returns false when the user must open phone settings.
  Future<bool> requestPermission() async {
    await _ensureReady();
    await NotificationSettings.markAsked();
    final allowed =
        await gateway.requestPermission() || await gateway.isAllowed();
    if (allowed) await refresh();
    return allowed;
  }

  Future<void> openSettings() => gateway.openSettings();

  Future<bool> shouldAsk() async =>
      isSupported &&
      (canRemindOrders || canAlertStock) &&
      !await NotificationSettings.wasAsked() &&
      !await isAllowed();

  Future<void> saveSettings(NotificationSettings settings) async {
    await settings.save();
    await refresh();
  }

  Future<void> sendTest() async {
    await _ensureReady();
    final loc = _loc;
    await gateway.showStock(
      NotificationRules.stockIdBase - 1,
      loc.notifications,
      loc.testNotificationBody,
    );
  }

  AppLocalizations get _loc =>
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  // ── Orders ─────────────────────────────────────────────────────────────

  Future<void> _syncOrderReminders() async {
    final settings = await NotificationSettings.load();
    final now = clock();
    // Android may deliver a due reminder late. Opening the app in between must
    // not cancel it, so reminders due in the last hours stay in the plan.
    final due =
        canRemindOrders && (settings.dayBefore || settings.sameDay)
        ? NotificationRules.planOrderReminders(
            orders: await _openOrders(),
            now: now.subtract(const Duration(hours: 2)),
            dayBefore: settings.dayBefore,
            sameDay: settings.sameDay,
            reminderMinutes: settings.reminderMinutes,
          )
        : const <OrderReminder>[];
    final plan = [
      for (final reminder in due)
        if (reminder.fireAt.isAfter(now)) reminder,
    ];
    final loc = _loc;
    final texts = [for (final reminder in plan) _orderText(loc, reminder)];
    final signature = [
      for (final reminder in due) reminder.id,
      for (var i = 0; i < plan.length; i++)
        '${plan[i].id}|${plan[i].fireAt.toUtc()}|${texts[i]}',
    ].join('\n');
    if (signature == _lastPlan) return;

    final ids = {for (final reminder in due) reminder.id};
    for (final id in await gateway.pendingIds()) {
      if (id < NotificationRules.stockIdBase && !ids.contains(id)) {
        await gateway.cancel(id);
      }
    }
    for (var i = 0; i < plan.length; i++) {
      final (title, body) = texts[i];
      await gateway.schedule(plan[i].id, plan[i].fireAt, title, body);
    }
    _lastPlan = signature;
  }

  Future<List<ReminderOrder>> _openOrders() async {
    final rows = await LocalDatabase.instance.db.loadOrdersToRemind();
    return [
      for (final row in rows)
        ReminderOrder(
          key: row.serverId ?? 'local_${row.id}',
          name: row.orderName.trim(),
          customer: row.customerName.trim(),
          createdAt: row.createdAt,
          dates: [
            OrderDate(row.eventDate),
            for (final item in row.subEvents)
              if (item.date != null) OrderDate(item.date!, item.name ?? ''),
          ],
        ),
    ];
  }

  // No amounts: a reminder can be read on the lock screen.
  (String, String) _orderText(AppLocalizations loc, OrderReminder reminder) {
    final when = reminder.kind == OrderReminderKind.dayBefore
        ? loc.orderTomorrow
        : loc.orderToday;
    final name = reminder.order.name;
    final time = reminder.time;
    return (
      name.isEmpty ? when : '$when: $name',
      [
        if (reminder.order.customer.isNotEmpty) reminder.order.customer,
        time == null
            ? DateFormat('d MMM').format(reminder.day)
            : DateFormat('d MMM, h:mm a').format(time),
        if (reminder.labels.isNotEmpty) reminder.labels.join(', '),
      ].join(' · '),
    );
  }

  // ── Stock ──────────────────────────────────────────────────────────────

  @visibleForTesting
  Future<void> checkStock() async {
    final owner = ownerId();
    if (owner == null || owner.isEmpty || !canAlertStock) return;
    if (!(await NotificationSettings.load()).lowStock) return;
    if (!await gateway.isAllowed()) return;
    final items = await LocalDatabase.instance.db.loadStockItems();
    // Empty during a sign-out or a full download.
    if (items.isEmpty) return;

    final check = NotificationRules.checkStock(
      items: items,
      previous: await NotificationSettings.loadStockLevels(owner),
    );
    await NotificationSettings.saveStockLevels(owner, check.levels);
    if (check.alerts.isEmpty) return;
    final (title, body) = _stockText(_loc, check.alerts);
    await gateway.showStock(
      NotificationRules.stockIdBase + (_nextStockId++ % 20),
      title,
      body,
    );
  }

  (String, String) _stockText(AppLocalizations loc, List<StockItem> alerts) {
    String left(StockItem item) => item.level == 2
        ? loc.outOfStock
        : loc.onlyStockLeft('${_quantity(item.stock)} ${item.unit}'.trim());

    if (alerts.length == 1) {
      final item = alerts.single;
      final title = item.level == 2 ? loc.outOfStock : loc.lowStock;
      return (
        '$title: ${item.name}',
        item.level == 2 ? loc.timeToRestock : left(item),
      );
    }
    const shown = 5;
    return (
      loc.productsNeedRestock(alerts.length),
      [
        for (final item in alerts.take(shown)) '${item.name} - ${left(item)}',
        if (alerts.length > shown) '+${alerts.length - shown}',
      ].join('\n'),
    );
  }

  static String _quantity(double value) =>
      NumberFormat('0.###').format(value);
}
