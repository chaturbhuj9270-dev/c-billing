import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/employee/domain/employee_login_limit_policy.dart';

void main() {
  group('EmployeeLoginLimitPolicy', () {
    test('missing or invalid registration limit defaults to one login', () {
      expect(EmployeeLoginLimitPolicy.resolveLimit(null), 1);
      expect(EmployeeLoginLimitPolicy.resolveLimit(''), 1);
      expect(EmployeeLoginLimitPolicy.resolveLimit(0), 1);
      expect(EmployeeLoginLimitPolicy.resolveLimit(-2), 1);
      expect(EmployeeLoginLimitPolicy.defaultLimit, 1);
    });

    test('backend limit is used when it is at least one', () {
      expect(EmployeeLoginLimitPolicy.resolveLimit(1), 1);
      expect(EmployeeLoginLimitPolicy.resolveLimit(3), 3);
      expect(EmployeeLoginLimitPolicy.resolveLimit(2.0), 2);
    });

    test('one active employee fills the default seat', () {
      expect(
        EmployeeLoginLimitPolicy.canGrantLogin(
          activeEmployeeCount: 0,
          limit: 1,
        ),
        isTrue,
      );
      expect(
        EmployeeLoginLimitPolicy.canGrantLogin(
          activeEmployeeCount: 1,
          limit: 1,
        ),
        isFalse,
      );
    });

    test('inactive employees do not use a seat', () {
      expect(
        EmployeeLoginLimitPolicy.activeCount([true, false, false]),
        1,
      );
      expect(
        EmployeeLoginLimitPolicy.canGrantLogin(
          activeEmployeeCount: EmployeeLoginLimitPolicy.activeCount([
            false,
            false,
          ]),
          limit: 1,
        ),
        isTrue,
      );
    });

    test('shops already above a lowered limit cannot add or reactivate', () {
      expect(
        EmployeeLoginLimitPolicy.canGrantLogin(
          activeEmployeeCount: 2,
          limit: 1,
        ),
        isFalse,
      );
    });
  });
}
