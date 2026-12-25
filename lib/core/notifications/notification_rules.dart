/// What to remind about and when. Pure: no database, plugin or clock.
library;

enum OrderReminderKind { dayBefore, sameDay }

/// One dated part of an open order: the order itself or a schedule item.
class OrderDate {
  const OrderDate(this.at, [this.label = '']);

  /// Midnight means that no time was set.
  final DateTime at;

  /// Schedule item name; empty for the order itself.
  final String label;
}

class ReminderOrder {
  const ReminderOrder({
    required this.key,
    required this.name,
    required this.customer,
    required this.dates,
    this.createdAt,
  });

  final DateTime? createdAt;
  final String key;
  final String name;
  final String customer;
  final List<OrderDate> dates;
}

class OrderReminder {
  const OrderReminder({
    required this.id,
    required this.fireAt,
    required this.kind,
    required this.order,
    required this.day,
    required this.labels,
    this.time,
  });

  final int id;
  final DateTime fireAt;
  final OrderReminderKind kind;
  final ReminderOrder order;
  final DateTime day;

  /// Schedule items of that day.
  final List<String> labels;

  /// Earliest time set for that day.
  final DateTime? time;
}

class StockItem {
  const StockItem({
    required this.key,
    required this.name,
    required this.stock,
    this.unit = '',
    this.minLevel,
    this.oldKey,
  });

  final String key;

  /// Key used before the product got its server id.
  final String? oldKey;
  final String name;
  final double stock;
  final String unit;
  final int? minLevel;

  /// 0 enough, 1 low, 2 out of stock.
  int get level => stock <= 0.0001
      ? 2
      : stock <= (minLevel ?? NotificationRules.defaultMinStock)
      ? 1
      : 0;
}

class StockCheck {
  const StockCheck({required this.alerts, required this.levels});

  /// Products that just became low or ran out, most urgent first.
  final List<StockItem> alerts;

  /// Levels to remember for the next check.
  final Map<String, int> levels;
}

abstract final class NotificationRules {
  /// Same fallback as the Stock page and the dashboard.
  static const int defaultMinStock = 10;

  /// iOS keeps at most 64 scheduled notifications.
  static const int maxReminders = 60;

  /// Order reminder ids are below this, stock alert ids start here.
  static const int stockIdBase = 0x40000000;

  static List<OrderReminder> planOrderReminders({
    required Iterable<ReminderOrder> orders,
    required DateTime now,
    required bool dayBefore,
    required bool sameDay,
    required int reminderMinutes,
  }) {
    final plan = <OrderReminder>[];
    for (final order in orders) {
      final byDay = <DateTime, List<OrderDate>>{};
      for (final date in order.dates) {
        final day = DateTime(date.at.year, date.at.month, date.at.day);
        (byDay[day] ??= []).add(date);
      }
      byDay.forEach((day, parts) {
        DateTime? time;
        for (final part in parts) {
          final untimed = part.at.hour == 0 && part.at.minute == 0;
          if (!untimed && (time == null || part.at.isBefore(time))) {
            time = part.at;
          }
        }
        void add(OrderReminderKind kind, DateTime fireAt) {
          if (!fireAt.isAfter(now)) return;
          plan.add(
            OrderReminder(
              id: _stableId('${order.key}|${day.toIso8601String()}|$kind'),
              fireAt: fireAt,
              kind: kind,
              order: order,
              day: day,
              time: time,
              labels: [
                for (final part in parts)
                  if (part.label.trim().isNotEmpty) part.label.trim(),
              ],
            ),
          );
        }

        if (dayBefore) {
          add(
            OrderReminderKind.dayBefore,
            DateTime(day.year, day.month, day.day - 1, 0, reminderMinutes),
          );
        }
        if (sameDay) {
          final usual = DateTime(
            day.year,
            day.month,
            day.day,
            0,
            reminderMinutes,
          );
          // An early order would already be over at the usual time, and one
          // taken later that day would have missed it.
          final takenLater = order.createdAt?.isAfter(usual) ?? false;
          add(
            OrderReminderKind.sameDay,
            time != null && (takenLater || !time.isAfter(usual))
                ? time.subtract(const Duration(hours: 1))
                : usual,
          );
        }
      });
    }
    plan.sort((a, b) {
      final byTime = a.fireAt.compareTo(b.fireAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    final used = <int>{};
    return [
      for (final reminder in plan)
        if (used.length < maxReminders && used.add(reminder.id)) reminder,
    ];
  }

  /// Alerts only when a product gets worse than at the last check, so one low
  /// product is not reported again on every sale. [previous] is null on the
  /// first check: that one reports everything that is low now, once.
  /// Products not seen before are only remembered.
  static StockCheck checkStock({
    required Iterable<StockItem> items,
    required Map<String, int>? previous,
  }) {
    final alerts = <StockItem>[];
    final levels = <String, int>{};
    for (final item in items) {
      final level = item.level;
      levels[item.key] = level;
      if (previous == null) {
        if (level == 1) alerts.add(item);
        continue;
      }
      final before = previous[item.key] ?? previous[item.oldKey];
      if (before != null && level > before) alerts.add(item);
    }
    alerts.sort((a, b) {
      final byLevel = b.level.compareTo(a.level);
      return byLevel != 0 ? byLevel : a.stock.compareTo(b.stock);
    });
    return StockCheck(alerts: alerts, levels: levels);
  }

  /// Same id after every app start (String.hashCode does not promise that).
  static int _stableId(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash % stockIdBase;
  }
}
