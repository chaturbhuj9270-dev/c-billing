import '../offline/entities/expense_entity.dart';

/// Totals of a set of expenses.
class ExpenseFigures {
  final double total;
  final int count;

  /// Amount per category (only categories that have spending).
  final Map<ExpenseCategory, double> byCategory;

  /// Amount per payment method label (see [ExpenseMath.paymentLabel]).
  final Map<String, double> byPayment;

  const ExpenseFigures({
    this.total = 0,
    this.count = 0,
    this.byCategory = const {},
    this.byPayment = const {},
  });

  static const empty = ExpenseFigures();

  /// Category with the highest spending, or null when there is none.
  ExpenseCategory? get topCategory {
    ExpenseCategory? top;
    var best = 0.0;
    byCategory.forEach((category, amount) {
      if (amount > best) {
        best = amount;
        top = category;
      }
    });
    return top;
  }
}

/// Pure calculations for shop expenses. No database or Firebase.
///
/// Money model (registry feature `expense-books`): an expense is the shop's own
/// spending, not a customer's, so it is never written to a customer ledger. It
/// reaches the books through the dashboard (Expenses and Profit after expenses)
/// and the expenses report; the expenses screen shows where the money went
/// (category and paid-via breakdown).
abstract final class ExpenseMath {
  /// Soft-deleted expenses never count.
  static bool isActive(ExpenseEntity expense) =>
      expense.syncStatus != ExpenseSyncStatus.deleted;

  /// Label used to group payment methods. Old expenses without a method are
  /// grouped as 'Other'; casing and spacing differences are merged.
  static String paymentLabel(String? method) {
    final trimmed = method?.trim() ?? '';
    if (trimmed.isEmpty) return 'Other';
    const known = ['Cash', 'UPI', 'Bank Transfer', 'Card', 'Cheque', 'Other'];
    for (final label in known) {
      if (label.toLowerCase() == trimmed.toLowerCase()) return label;
    }
    return trimmed;
  }

  /// Totals over the active expenses dated inside [start]..[end] (null bounds
  /// mean unbounded).
  static ExpenseFigures summarize(
    Iterable<ExpenseEntity> expenses, {
    DateTime? start,
    DateTime? end,
  }) {
    var total = 0.0;
    var count = 0;
    final byCategory = <ExpenseCategory, double>{};
    final byPayment = <String, double>{};
    for (final expense in expenses) {
      if (!isActive(expense)) continue;
      if (start != null && expense.expenseDate.isBefore(start)) continue;
      if (end != null && expense.expenseDate.isAfter(end)) continue;
      total += expense.amount;
      count++;
      byCategory[expense.category] =
          (byCategory[expense.category] ?? 0) + expense.amount;
      final label = paymentLabel(expense.paymentMethod);
      byPayment[label] = (byPayment[label] ?? 0) + expense.amount;
    }
    return ExpenseFigures(
      total: total,
      count: count,
      byCategory: byCategory,
      byPayment: byPayment,
    );
  }

  /// Profit left after the shop's expenses. Can be negative.
  static double profitAfterExpenses(double profit, double expenses) =>
      profit - expenses;

  /// Payees used before, most used first (case-insensitive, trimmed), for the
  /// quick-pick chips on the add-expense sheet.
  static List<String> recentVendors(
    Iterable<ExpenseEntity> expenses, {
    int limit = 8,
  }) {
    return _mostUsed(
      expenses.where(isActive).map((e) => e.vendorName),
      limit,
    );
  }

  /// Titles used before in [category], most used first, for quick-pick chips.
  static List<String> recentTitles(
    Iterable<ExpenseEntity> expenses,
    ExpenseCategory category, {
    int limit = 6,
  }) {
    return _mostUsed(
      expenses.where(isActive).where((e) => e.category == category).map(
        (e) => e.title,
      ),
      limit,
    );
  }

  static List<String> _mostUsed(Iterable<String?> values, int limit) {
    final counts = <String, int>{};
    final display = <String, String>{};
    final firstSeen = <String, int>{};
    var index = 0;
    for (final value in values) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) continue;
      final key = text.toLowerCase();
      counts[key] = (counts[key] ?? 0) + 1;
      display.putIfAbsent(key, () => text);
      firstSeen.putIfAbsent(key, () => index++);
    }
    final keys = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : firstSeen[a]!.compareTo(firstSeen[b]!);
      });
    return keys.take(limit).map((k) => display[k]!).toList();
  }
}
