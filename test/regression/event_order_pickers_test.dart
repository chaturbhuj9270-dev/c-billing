// Feature: event-order-pickers - pure helpers behind the event / order screen
// customer + product pickers and quick add.
import 'package:flutter_test/flutter_test.dart';

import 'package:c_billing/features/event_order/domain/utils/event_order_quick_add_logic.dart';

void main() {
  group('isValidCustomerMobile', () {
    test('accepts exactly 10 digits', () {
      expect(isValidCustomerMobile('9876543210'), isTrue);
      expect(isValidCustomerMobile(' 9876543210 '), isTrue);
    });
    test('rejects empty, short, long and non digits', () {
      expect(isValidCustomerMobile(''), isFalse);
      expect(isValidCustomerMobile('98765'), isFalse);
      expect(isValidCustomerMobile('98765432101'), isFalse);
      expect(isValidCustomerMobile('98765abcde'), isFalse);
    });
  });

  group('prices', () {
    test('parsePositivePrice', () {
      expect(parsePositivePrice('120'), 120);
      expect(parsePositivePrice('99,5'), 99.5);
      expect(parsePositivePrice('0'), isNull);
      expect(parsePositivePrice('-4'), isNull);
      expect(parsePositivePrice('abc'), isNull);
      expect(parsePositivePrice(''), isNull);
    });
    test('parseOptionalPrice', () {
      expect(parseOptionalPrice(''), 0);
      expect(parseOptionalPrice('15'), 15);
      expect(parseOptionalPrice('-1'), isNull);
      expect(parseOptionalPrice('x'), isNull);
    });
  });

  group('initialCustomerFieldsOpen', () {
    test('new order with no customer stays picker-only', () {
      expect(initialCustomerFieldsOpen(customerId: null, name: ''), isFalse);
    });
    test('walk-in typed name opens the fields', () {
      expect(initialCustomerFieldsOpen(customerId: null, name: 'Ravi'), isTrue);
      expect(initialCustomerFieldsOpen(customerId: '', name: 'Ravi'), isTrue);
    });
    test('linked customer keeps fields collapsed', () {
      expect(
        initialCustomerFieldsOpen(customerId: 'local_4', name: 'Ravi'),
        isFalse,
      );
    });
  });

  test('customerSubtitle joins non-empty parts', () {
    expect(customerSubtitle(mobile: '9876543210', address: 'Pune'),
        '9876543210 • Pune');
    expect(customerSubtitle(mobile: '9876543210', address: ' '), '9876543210');
    expect(customerSubtitle(), '');
  });

  test('productNameKey ignores case and extra spaces', () {
    expect(productNameKey('  Red   Shirt '), productNameKey('red shirt'));
  });
}
