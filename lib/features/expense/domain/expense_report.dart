import 'package:intl/intl.dart';

import '../../reports/domain/models/unified_report_kind.dart';
import '../offline/entities/expense_entity.dart';
import 'expense_math.dart';

/// Builds the printable / exportable expenses report from the expenses that
/// the screen is showing. Pure Dart: no database, no Firebase, no ledger.
///
/// The report is a read-only view of the shop's books (registry feature
/// `expense-books`): it never writes anything. Totals use [ExpenseMath], the
/// same math as the screen and the dashboard, so the three always agree.
abstract final class ExpenseReport {
  static final _dateFmt = DateFormat('dd MMM yyyy');
  static final _money = NumberFormat('#,##0.00');

  static const headers = [
    'Sr',
    'Date',
    'Title',
    'Category',
    'Paid to',
    'Payment',
    'Amount',
  ];

  /// [filterLabel] is the date filter text (e.g. "This Month"). [category] and
  /// [search] describe the other filters that are active on the screen.
  static UnifiedReportTable build(
    Iterable<ExpenseEntity> expenses, {
    required String filterLabel,
    ExpenseCategory? category,
    String search = '',
  }) {
    final active = expenses.where(ExpenseMath.isActive).toList()
      ..sort((a, b) {
        final byDate = b.expenseDate.compareTo(a.expenseDate);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });
    final figures = ExpenseMath.summarize(active);

    final rows = <List<String>>[];
    var sr = 0;
    for (final e in active) {
      sr++;
      rows.add([
        '$sr',
        _dateFmt.format(e.expenseDate),
        e.title,
        e.category.displayName,
        _orDash(e.vendorName),
        ExpenseMath.paymentLabel(e.paymentMethod),
        _rs(e.amount),
      ]);
    }

    if (active.isNotEmpty) {
      rows.add(_blank());
      rows.add(_line('TOTAL (${figures.count} expenses)', figures.total));

      final categories = figures.byCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (categories.length > 1) {
        rows.add(_blank());
        rows.add(_line('BY CATEGORY', null));
        for (final entry in categories) {
          rows.add(_line('  ${entry.key.displayName}', entry.value));
        }
      }

      final payments = figures.byPayment.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      rows.add(_blank());
      rows.add(_line('PAID VIA', null));
      for (final entry in payments) {
        rows.add(_line('  ${entry.key}', entry.value));
      }
    }

    final top = figures.topCategory;
    final summary = StringBuffer(
      'Expenses: ${figures.count} | Total: Rs ${_rs(figures.total)}',
    );
    if (top != null && figures.byCategory.length > 1) {
      summary.write(' | Top: ${top.displayName}');
    }

    return UnifiedReportTable(
      title: 'Expenses Report',
      filterDescription: describeFilters(
        filterLabel: filterLabel,
        category: category,
        search: search,
      ),
      headers: headers,
      rows: rows,
      summaryLine: summary.toString(),
    );
  }

  /// "This Month | Category: Rent | Search: "milk"".
  static String describeFilters({
    required String filterLabel,
    ExpenseCategory? category,
    String search = '',
  }) {
    final parts = <String>[filterLabel];
    if (category != null) parts.add('Category: ${category.displayName}');
    final q = search.trim();
    if (q.isNotEmpty) parts.add('Search: "$q"');
    return parts.join(' | ');
  }

  static String _rs(double v) => _money.format(v);

  static String _orDash(String? v) {
    final t = v?.trim() ?? '';
    return t.isEmpty ? '-' : t;
  }

  static List<String> _blank() => List<String>.filled(headers.length, '');

  /// A label in the Title column and an optional amount in the last column.
  static List<String> _line(String label, double? amount) => [
    '',
    '',
    label,
    '',
    '',
    '',
    amount == null ? '' : _rs(amount),
  ];
}
