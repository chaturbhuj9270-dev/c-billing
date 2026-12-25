import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;

/// The phone's notification system, behind an interface so tests can fake it.
abstract class NotificationGateway {
  Future<void> initialize(void Function(String payload) onTap);

  /// Payload of the notification that opened the app, if any.
  Future<String?> launchPayload();
  Future<bool> isAllowed();
  Future<bool> requestPermission();
  Future<void> openSettings();
  Future<Set<int>> pendingIds();
  Future<void> schedule(int id, DateTime at, String title, String body);
  Future<void> showStock(int id, String title, String body);
  Future<void> cancel(int id);
  Future<void> cancelAll();
}

/// Payloads: which page a tap opens.
const String ordersPayload = 'orders';
const String stockPayload = 'stock';

class PluginNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _icon = 'ic_stat_notify';
  static const _color = Color(0xFF14532D);

  static const _orders = NotificationDetails(
    android: AndroidNotificationDetails(
      'order_reminders',
      'Order reminders',
      channelDescription: 'One day before and on the day of an order',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      icon: _icon,
      color: _color,
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(threadIdentifier: 'orders'),
  );
  static const _stock = NotificationDetails(
    android: AndroidNotificationDetails(
      'low_stock',
      'Low stock alerts',
      channelDescription: 'Products that are low or out of stock',
      icon: _icon,
      color: _color,
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(threadIdentifier: 'stock'),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  @override
  Future<void> initialize(void Function(String payload) onTap) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // Asked later, with an explanation first.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) onTap(payload);
      },
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse?.payload;
  }

  @override
  Future<bool> isAllowed() async =>
      defaultTargetPlatform == TargetPlatform.android
      ? await _android?.areNotificationsEnabled() ?? false
      : (await _ios?.checkPermissions())?.isEnabled ?? false;

  @override
  Future<bool> requestPermission() async =>
      defaultTargetPlatform == TargetPlatform.android
      ? await _android?.requestNotificationsPermission() ?? false
      : await _ios?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;

  @override
  Future<void> openSettings() async => openAppSettings();

  @override
  Future<Set<int>> pendingIds() async => {
    for (final request in await _plugin.pendingNotificationRequests())
      request.id,
  };

  @override
  Future<void> schedule(int id, DateTime at, String title, String body) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        // An absolute moment, so no time zone database is needed.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _orders,
        // Exact alarms need a special permission; a few minutes are fine here.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: ordersPayload,
      );

  @override
  Future<void> showStock(int id, String title, String body) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: _stock,
    payload: stockPayload,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
