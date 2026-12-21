import 'package:shared_preferences/shared_preferences.dart';

import '../../../employee/domain/employee_token_points_policy.dart';

/// Device bill-settings for employee tokens.
///
/// Uses the existing unscoped toggle key so shops that already enabled tokens
/// keep that choice. Amount and token qty default to 1000 and 1.
class EmployeeTokenSettings {
  static const String enableKey = 'bill_enable_employee_token';
  static const String amountKey = 'bill_employee_token_amount';
  static const String tokenQtyKey = 'bill_employee_token_qty';

  final bool enabled;
  final double amount;
  final double tokenQty;

  const EmployeeTokenSettings({
    required this.enabled,
    required this.amount,
    required this.tokenQty,
  });

  static const EmployeeTokenSettings defaults = EmployeeTokenSettings(
    enabled: false,
    amount: EmployeeTokenPointsPolicy.defaultAmount,
    tokenQty: EmployeeTokenPointsPolicy.defaultTokenQty,
  );

  double pointsForSale(double salesAmount) =>
      EmployeeTokenPointsPolicy.pointsForSale(
        salesAmount: salesAmount,
        amount: amount,
        tokenQty: tokenQty,
      );

  static Future<EmployeeTokenSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return EmployeeTokenSettings(
      enabled: prefs.getBool(enableKey) ?? false,
      amount: EmployeeTokenPointsPolicy.resolveAmount(prefs.get(amountKey)),
      tokenQty: EmployeeTokenPointsPolicy.resolveTokenQty(prefs.get(tokenQtyKey)),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enableKey, enabled);
    await prefs.setDouble(
      amountKey,
      EmployeeTokenPointsPolicy.resolveAmount(amount),
    );
    await prefs.setDouble(
      tokenQtyKey,
      EmployeeTokenPointsPolicy.resolveTokenQty(tokenQty),
    );
  }
}
