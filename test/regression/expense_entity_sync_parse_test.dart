// Regression guard: expense remote import accepts Timestamp or ISO updatedAt.
// Feature: realtime-sync / expense-books.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromJson accepts Firestore Timestamp updatedAt (cross-device pull)', () {
    final when = DateTime(2026, 3, 15, 10, 30);
    final later = when.add(const Duration(hours: 1));
    final expense = ExpenseEntity.fromJson({
      'id': 'exp-1',
      'title': 'Rent',
      'category': ExpenseCategory.rent.index,
      'amount': 1000,
      'expenseDate': when.toIso8601String(),
      'createdAt': Timestamp.fromDate(when),
      'updatedAt': Timestamp.fromDate(later),
    });

    expect(expense.serverId, 'exp-1');
    expect(expense.updatedAt, later);
    expect(expense.syncStatus, ExpenseSyncStatus.synced);
  });

  test('fromJson still accepts ISO-8601 updatedAt', () {
    final when = DateTime(2026, 3, 15, 12);
    final expense = ExpenseEntity.fromJson({
      'id': 'exp-2',
      'title': 'Power',
      'category': ExpenseCategory.utilities.index,
      'amount': 50,
      'expenseDate': when.toIso8601String(),
      'createdAt': when.toIso8601String(),
      'updatedAt': when.toIso8601String(),
    });

    expect(expense.updatedAt, when);
  });
}
