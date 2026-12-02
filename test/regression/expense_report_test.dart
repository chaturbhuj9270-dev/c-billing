import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/expense/domain/expense_math.dart';
import 'package:c_billing/features/expense/domain/expense_report.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/reports/data/services/unified_report_export_service.dart';
import 'package:c_billing/features/reports/domain/models/unified_report_kind.dart';

ExpenseEntity _expense({
  String title = 'Item',
  double amount = 100,
  ExpenseCategory category = ExpenseCategory.other,
  String? payment = 'Cash',
  String? vendor,
  DateTime? date,
  ExpenseSyncStatus status = ExpenseSyncStatus.newRecord,
}) {
  final d = date ?? DateTime(2026, 11, 20, 10);
  return ExpenseEntity(
    title: title,
    amount: amount,
    category: category,
    paymentMethod: payment,
    vendorName: vendor,
    expenseDate: d,
    syncStatus: status,
    createdAt: d,
    updatedAt: d,
  );
}

double _num(String s) => double.parse(s.replaceAll(',', ''));

void main() {
  final sample = [
    _expense(
      title: 'Shop rent',
      amount: 5000,
      category: ExpenseCategory.rent,
      payment: 'UPI',
      vendor: 'Landlord',
      date: DateTime(2026, 11, 1),
    ),
    _expense(
      title: 'Electricity',
      amount: 1250.5,
      category: ExpenseCategory.utilities,
      date: DateTime(2026, 11, 15),
    ),
    _expense(
      title: 'Water',
      amount: 249.5,
      category: ExpenseCategory.utilities,
      payment: null,
      date: DateTime(2026, 11, 20),
    ),
  ];

  group('ExpenseReport.build', () {
    test('lists expenses newest first with a serial number', () {
      final t = ExpenseReport.build(sample, filterLabel: 'This Month');
      expect(t.headers, ExpenseReport.headers);
      expect(t.rows[0][0], '1');
      expect(t.rows[0][2], 'Water');
      expect(t.rows[1][2], 'Electricity');
      expect(t.rows[2][2], 'Shop rent');
      expect(t.rows[2][4], 'Landlord');
      // Missing payee shows a dash; missing payment groups as Other.
      expect(t.rows[0][4], '-');
      expect(t.rows[0][5], 'Other');
      for (final r in t.rows) {
        expect(r.length, ExpenseReport.headers.length);
      }
    });

    test('total, category and payment sections add up to the screen total', () {
      final t = ExpenseReport.build(sample, filterLabel: 'This Month');
      final figures = ExpenseMath.summarize(sample);
      expect(figures.total, 6500);

      final total = t.rows.firstWhere((r) => r[2].startsWith('TOTAL'));
      expect(_num(total[6]), figures.total);
      expect(total[2], contains('3 expenses'));

      final catIdx = t.rows.indexWhere((r) => r[2] == 'BY CATEGORY');
      final payIdx = t.rows.indexWhere((r) => r[2] == 'PAID VIA');
      expect(catIdx, greaterThan(0));
      expect(payIdx, greaterThan(catIdx));

      double sum(Iterable<List<String>> rows) =>
          rows.fold(0.0, (a, r) => a + _num(r[6]));
      expect(sum(t.rows.sublist(catIdx + 1, payIdx - 1)), figures.total);
      expect(sum(t.rows.sublist(payIdx + 1)), figures.total);
      // Biggest category first.
      expect(t.rows[catIdx + 1][2].trim(), ExpenseCategory.rent.displayName);
      expect(t.summaryLine, contains('Total: Rs 6,500.00'));
      expect(t.summaryLine, contains('Top: ${ExpenseCategory.rent.displayName}'));
    });

    test('deleted expenses are left out', () {
      final t = ExpenseReport.build([
        ...sample,
        _expense(
          title: 'Removed',
          amount: 999,
          status: ExpenseSyncStatus.deleted,
        ),
      ], filterLabel: 'All');
      expect(t.rows.any((r) => r[2] == 'Removed'), isFalse);
      expect(t.summaryLine, contains('Expenses: 3'));
      expect(t.summaryLine, contains('6,500.00'));
    });

    test('empty selection gives an empty table (no totals block)', () {
      final t = ExpenseReport.build(const [], filterLabel: 'This Month');
      expect(t.isEmpty, isTrue);
      expect(t.summaryLine, contains('Expenses: 0'));
    });

    test('filter description mentions category and search', () {
      expect(
        ExpenseReport.describeFilters(filterLabel: 'This Month'),
        'This Month',
      );
      expect(
        ExpenseReport.describeFilters(
          filterLabel: 'All',
          category: ExpenseCategory.rent,
          search: '  shop ',
        ),
        'All | Category: ${ExpenseCategory.rent.displayName} | Search: "shop"',
      );
    });

    test('a single category skips the category breakdown', () {
      final t = ExpenseReport.build([
        _expense(amount: 10, category: ExpenseCategory.rent),
        _expense(amount: 20, category: ExpenseCategory.rent),
      ], filterLabel: 'All');
      expect(t.rows.any((r) => r[2] == 'BY CATEGORY'), isFalse);
      expect(t.rows.any((r) => r[2] == 'PAID VIA'), isTrue);
    });
  });

  group('export', () {
    test('Excel (CSV) and PDF are produced from the report table', () async {
      final t = ExpenseReport.build(sample, filterLabel: 'This Month');

      final csv = await UnifiedReportExportService.instance.export(
        table: t,
        format: UnifiedExportFormat.excel,
      );
      final text = utf8.decode(csv.bytes);
      expect(text, contains('Shop rent'));
      expect(text, contains('TOTAL (3 expenses)'));
      expect(csv.fileName, endsWith('.csv'));

      final pdf = await UnifiedReportExportService.instance.export(
        table: t,
        format: UnifiedExportFormat.pdf,
      );
      expect(String.fromCharCodes(pdf.bytes.take(4)), '%PDF');
      expect(pdf.fileName, endsWith('.pdf'));
    });
  });
}
