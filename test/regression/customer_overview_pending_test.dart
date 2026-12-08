import 'package:c_billing/features/customer/domain/customer_overview_pending.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('overview pending sums only positive balances (dashboard parity)', () {
    // Example from user report shape: credits netted with dues look like
    // ₹-3,300 even though customers still owe collectible amounts.
    final customers = [
      {'currentPendingAmount': 5000.0},
      {'currentPendingAmount': -8300.0},
      {'currentPendingAmount': 0.0},
      {'currentPendingAmount': 1200.0},
      {'currentPendingAmount': -200.0},
      {'currentPendingAmount': null},
    ];

    expect(sumCustomerOverviewPending(customers), 6200.0);
    // Signed net would be wrong for "Pending Amount":
    expect(
      customers.fold<double>(
        0,
        (t, c) => t + ((c['currentPendingAmount'] as num?)?.toDouble() ?? 0),
      ),
      -2300.0,
    );
  });

  test('zero and missing pending contribute nothing', () {
    expect(sumCustomerOverviewPending(const []), 0.0);
    expect(
      sumCustomerOverviewPending([
        {'currentPendingAmount': 0},
        {'name': 'no field'},
      ]),
      0.0,
    );
  });

  test('sumPositivePendingAmounts mirrors map helper', () {
    expect(sumPositivePendingAmounts([100, -50, 25.5, 0]), 125.5);
  });
}
