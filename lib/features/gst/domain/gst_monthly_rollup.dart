/// Calendar-month helpers for GSTR-3B style set-off over a multi-month period.
///
/// GSTR-3B is filed monthly: output tax and ITC are set off per calendar
/// month, and unused ITC carries forward into the next month. A Quarter / FY /
/// custom range must therefore chain monthly set-offs instead of running one
/// set-off on the summed totals. Used by [GstTallyReportEngine] and
/// [GstSummaryEngine]. Pure Dart — no Drift, Firestore or ledger access.
library;

class GstMonthlyRollup {
  GstMonthlyRollup._();

  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Sortable calendar-month key (`year * 12 + month - 1`).
  static int monthKey(DateTime d) => d.year * 12 + (d.month - 1);

  /// First day of the month for [key].
  static DateTime monthStart(int key) => DateTime(key ~/ 12, key % 12 + 1, 1);

  /// True when [from] and [to] fall in the same calendar month, i.e. one
  /// GSTR-3B return. Such periods keep the single set-off path unchanged.
  static bool spansSingleMonth(DateTime from, DateTime to) =>
      monthKey(from) == monthKey(to);

  /// Chronological month keys present in [keys] (duplicates removed).
  static List<int> sortedMonthKeys(Iterable<int> keys) =>
      keys.toSet().toList()..sort();

  /// Short label like `Dec 2026`.
  static String monthLabel(int key) {
    final start = monthStart(key);
    return '${_monthNames[start.month - 1]} ${start.year}';
  }
}
