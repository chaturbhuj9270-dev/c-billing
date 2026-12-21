import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/employee/domain/employee_token_points_policy.dart';

void main() {
  group('EmployeeTokenPointsPolicy', () {
    test('default rate is 1000 rupees for 1 point', () {
      expect(EmployeeTokenPointsPolicy.resolveAmount(null), 1000);
      expect(EmployeeTokenPointsPolicy.resolveTokenQty(null), 1);
      expect(
        EmployeeTokenPointsPolicy.pointsForSale(salesAmount: 3000),
        3,
      );
    });

    test('configured amount and token qty scale the points', () {
      expect(
        EmployeeTokenPointsPolicy.pointsForSale(
          salesAmount: 3000,
          amount: 1000,
          tokenQty: 1,
        ),
        3,
      );
      expect(
        EmployeeTokenPointsPolicy.pointsForSale(
          salesAmount: 3000,
          amount: 500,
          tokenQty: 1,
        ),
        6,
      );
      expect(
        EmployeeTokenPointsPolicy.pointsForSale(
          salesAmount: 3000,
          amount: 1000,
          tokenQty: 2,
        ),
        6,
      );
    });

    test('invalid rate falls back to the default and zero sales earn nothing', () {
      expect(
        EmployeeTokenPointsPolicy.pointsForSale(
          salesAmount: 1000,
          amount: 0,
          tokenQty: -1,
        ),
        1,
      );
      expect(EmployeeTokenPointsPolicy.pointsForSale(salesAmount: 0), 0);
    });
  });
}
