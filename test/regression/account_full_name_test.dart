// Regression guard: menus, My Profile and the welcome show the full name.
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the full name of the user is shown', () {
    const pick = AccessControlService.pickAccountName;
    final full = AccessControlService.fullName({
      'firstName': 'Asha',
      'middleName': 'Ramesh',
      'lastName': 'Patil',
    });
    expect(full, 'Asha Ramesh Patil');
    expect(pick('Asha', full), full);
    expect(pick('asha patil', full), full);
    expect(pick(null, full), full);
    expect(pick(' ', full), full);
    // A longer or different name was chosen on purpose.
    expect(pick('Asha Ramesh Patil Joshi', full), 'Asha Ramesh Patil Joshi');
    expect(pick('Ash', full), 'Ash');
    expect(pick('Ravi', 'Asha'), 'Ravi');
    expect(pick('Asha', null), 'Asha');
    expect(pick(null, null), '');
  });
}
