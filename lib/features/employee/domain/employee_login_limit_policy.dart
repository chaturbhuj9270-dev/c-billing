/// Shop employee-login seats.
///
/// New owner accounts start with one employee login. Support raises
/// `users/{ownerId}.employeeLoginLimit` from the backend. Missing or invalid
/// values stay at [defaultLimit]. Inactive employees do not use a seat.
abstract final class EmployeeLoginLimitPolicy {
  static const int defaultLimit = 1;
  static const String field = 'employeeLoginLimit';

  static int resolveLimit(Object? raw) {
    final parsed = raw is num ? raw.toInt() : int.tryParse('$raw');
    if (parsed == null || parsed < 1) return defaultLimit;
    return parsed;
  }

  static int activeCount(Iterable<bool> activeFlags) =>
      activeFlags.where((active) => active).length;

  static bool canGrantLogin({
    required int activeEmployeeCount,
    required int limit,
  }) =>
      activeEmployeeCount < resolveLimit(limit);
}

class EmployeeLoginLimitException implements Exception {
  final int limit;
  final int activeCount;

  const EmployeeLoginLimitException({
    required this.limit,
    required this.activeCount,
  });

  @override
  String toString() =>
      'Employee login limit reached ($activeCount/$limit). Contact support to add another employee.';
}
