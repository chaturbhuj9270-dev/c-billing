import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';

void main() {
  test('typed ExpenseEntity exposes category.displayName for GST tally mapping',
      () {
    final now = DateTime(2026, 12, 1);
    final e = ExpenseEntity(
      title: 'Electricity',
      category: ExpenseCategory.utilities,
      amount: 1000,
      expenseDate: now,
      createdAt: now,
      updatedAt: now,
    );
    // Must stay typed: calling displayName on a dynamic ExpenseCategory throws
    // NoSuchMethodError because the getter lives on an extension.
    expect(e.category.displayName, 'Utilities');

    final dynamic dyn = e;
    expect(
      () => (dyn.category as dynamic).displayName,
      throwsNoSuchMethodError,
    );
  });
}
