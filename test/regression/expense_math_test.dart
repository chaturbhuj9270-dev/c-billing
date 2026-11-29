import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:c_billing/features/expense/domain/expense_math.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';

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

void main() {
  group('summarize', () {
    test('total, count, category and payment breakdown add up', () {
      final f = ExpenseMath.summarize([
        _expense(amount: 5000, category: ExpenseCategory.rent, payment: 'UPI'),
        _expense(amount: 800, category: ExpenseCategory.utilities),
        _expense(amount: 200, category: ExpenseCategory.utilities),
      ]);
      expect(f.count, 3);
      expect(f.total, 6000);
      expect(f.byCategory[ExpenseCategory.rent], 5000);
      expect(f.byCategory[ExpenseCategory.utilities], 1000);
      expect(f.byPayment['UPI'], 5000);
      expect(f.byPayment['Cash'], 1000);
      expect(f.byCategory.values.fold<double>(0, (t, v) => t + v), f.total);
      expect(f.byPayment.values.fold<double>(0, (t, v) => t + v), f.total);
      expect(f.topCategory, ExpenseCategory.rent);
    });

    test('deleted expenses never count', () {
      final f = ExpenseMath.summarize([
        _expense(amount: 100),
        _expense(amount: 900, status: ExpenseSyncStatus.deleted),
      ]);
      expect(f.count, 1);
      expect(f.total, 100);
    });

    test('period filter is by expense date, inclusive at both ends', () {
      final start = DateTime(2026, 11, 1);
      final end = DateTime(2026, 11, 30, 23, 59, 59);
      final f = ExpenseMath.summarize(
        [
          _expense(amount: 1, date: DateTime(2026, 11, 1)),
          _expense(amount: 2, date: DateTime(2026, 11, 30, 23, 59, 59)),
          _expense(amount: 4, date: DateTime(2026, 10, 31, 23, 59)),
          _expense(amount: 8, date: DateTime(2026, 12, 1)),
        ],
        start: start,
        end: end,
      );
      expect(f.total, 3);
      expect(f.count, 2);
    });

    test('no period means every active expense', () {
      final f = ExpenseMath.summarize([
        _expense(amount: 1, date: DateTime(2020, 1, 1)),
        _expense(amount: 2, date: DateTime(2026, 11, 1)),
      ]);
      expect(f.total, 3);
    });

    test('empty input is all zero and has no top category', () {
      final f = ExpenseMath.summarize(const []);
      expect(f.total, 0);
      expect(f.count, 0);
      expect(f.topCategory, isNull);
    });
  });

  group('paymentLabel', () {
    test('missing method is Other, casing and spacing are merged', () {
      expect(ExpenseMath.paymentLabel(null), 'Other');
      expect(ExpenseMath.paymentLabel('   '), 'Other');
      expect(ExpenseMath.paymentLabel('cash'), 'Cash');
      expect(ExpenseMath.paymentLabel(' UPI '), 'UPI');
      expect(ExpenseMath.paymentLabel('bank transfer'), 'Bank Transfer');
    });

    test('an unknown method keeps its own label', () {
      expect(ExpenseMath.paymentLabel('Wallet'), 'Wallet');
    });

    test('old rows without a method still add up in the breakdown', () {
      final f = ExpenseMath.summarize([
        _expense(amount: 100, payment: null),
        _expense(amount: 50, payment: 'Other'),
      ]);
      expect(f.byPayment['Other'], 150);
    });
  });

  group('profit after expenses', () {
    test('subtracts expenses and can go negative', () {
      expect(ExpenseMath.profitAfterExpenses(10000, 4000), 6000);
      expect(ExpenseMath.profitAfterExpenses(1000, 4000), -3000);
      expect(ExpenseMath.profitAfterExpenses(0, 0), 0);
    });
  });

  group('quick-pick suggestions', () {
    test('vendors are most used first, merged case-insensitively', () {
      final list = ExpenseMath.recentVendors([
        _expense(vendor: 'State Electricity Board'),
        _expense(vendor: 'Raju Transport'),
        _expense(vendor: 'raju transport'),
        _expense(vendor: '  '),
        _expense(vendor: null),
        _expense(vendor: 'Gone', status: ExpenseSyncStatus.deleted),
      ]);
      expect(list, ['Raju Transport', 'State Electricity Board']);
    });

    test('titles are limited to the chosen category and capped', () {
      final expenses = [
        _expense(title: 'Electricity', category: ExpenseCategory.utilities),
        _expense(title: 'Electricity', category: ExpenseCategory.utilities),
        _expense(title: 'Water', category: ExpenseCategory.utilities),
        _expense(title: 'Shop rent', category: ExpenseCategory.rent),
      ];
      expect(
        ExpenseMath.recentTitles(expenses, ExpenseCategory.utilities),
        ['Electricity', 'Water'],
      );
      expect(
        ExpenseMath.recentTitles(expenses, ExpenseCategory.utilities, limit: 1),
        ['Electricity'],
      );
      expect(ExpenseMath.recentTitles(expenses, ExpenseCategory.salary), isEmpty);
    });
  });

  group('DashboardSummary expenses', () {
    test('survive copyWith, json and equality', () {
      final base = DashboardSummary(
        profit: 10000,
        totalExpenses: 4000,
        expenseCount: 7,
        lastUpdated: DateTime(2026, 11, 29),
      );
      expect(base.copyWith().totalExpenses, 4000);
      expect(base.copyWith(expenseCount: 9).expenseCount, 9);
      final back = DashboardSummary.fromJson(base.toJson());
      expect(back.totalExpenses, 4000);
      expect(back.expenseCount, 7);
      expect(base == base.copyWith(totalExpenses: 1), isFalse);
      // Profit keeps its meaning: expenses are never folded into it.
      expect(back.profit, 10000);
    });

    test('an old cached summary without expenses reads as zero', () {
      final json = DashboardSummary(lastUpdated: DateTime(2026, 11, 29))
          .toJson()
        ..remove('totalExpenses')
        ..remove('expenseCount');
      final back = DashboardSummary.fromJson(json);
      expect(back.totalExpenses, 0);
      expect(back.expenseCount, 0);
    });
  });
}
