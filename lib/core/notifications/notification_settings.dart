import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Notification choices of this phone. Never synced to other devices.
class NotificationSettings {
  const NotificationSettings({
    this.dayBefore = true,
    this.sameDay = true,
    this.lowStock = true,
    this.reminderMinutes = 9 * 60,
  });

  final bool dayBefore;
  final bool sameDay;
  final bool lowStock;

  /// Minutes after midnight.
  final int reminderMinutes;

  static const _dayBefore = 'notifications_day_before';
  static const _sameDay = 'notifications_same_day';
  static const _lowStock = 'notifications_low_stock';
  static const _minutes = 'notifications_reminder_minutes';
  static const _asked = 'notifications_asked';
  static const _levels = 'notifications_stock_levels_';

  NotificationSettings copyWith({
    bool? dayBefore,
    bool? sameDay,
    bool? lowStock,
    int? reminderMinutes,
  }) => NotificationSettings(
    dayBefore: dayBefore ?? this.dayBefore,
    sameDay: sameDay ?? this.sameDay,
    lowStock: lowStock ?? this.lowStock,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
  );

  static Future<NotificationSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return NotificationSettings(
      dayBefore: prefs.getBool(_dayBefore) ?? true,
      sameDay: prefs.getBool(_sameDay) ?? true,
      lowStock: prefs.getBool(_lowStock) ?? true,
      reminderMinutes: prefs.getInt(_minutes) ?? 9 * 60,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dayBefore, dayBefore);
    await prefs.setBool(_sameDay, sameDay);
    await prefs.setBool(_lowStock, lowStock);
    await prefs.setInt(_minutes, reminderMinutes);
  }

  static Future<bool> wasAsked() async =>
      (await SharedPreferences.getInstance()).getBool(_asked) ?? false;

  static Future<void> markAsked() async =>
      (await SharedPreferences.getInstance()).setBool(_asked, true);

  /// Stock levels of the last check, or null before the first one.
  static Future<Map<String, int>?> loadStockLevels(String ownerId) async {
    final raw = (await SharedPreferences.getInstance()).getString(
      '$_levels$ownerId',
    );
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).map(
        (key, value) => MapEntry('$key', (value as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveStockLevels(
    String ownerId,
    Map<String, int> levels,
  ) async => (await SharedPreferences.getInstance()).setString(
    '$_levels$ownerId',
    jsonEncode(levels),
  );
}
