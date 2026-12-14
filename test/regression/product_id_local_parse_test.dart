import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseLocalProductId', () {
    test('strips local_ prefix before parsing', () {
      expect(parseLocalProductId('local_42'), 42);
      expect(parseLocalProductId('local_7'), 7);
    });

    test('accepts bare digit ids', () {
      expect(parseLocalProductId('15'), 15);
    });

    test('returns null for Firestore-style ids (int.tryParse alone would also fail on local_)', () {
      expect(int.tryParse('local_42'), isNull);
      expect(parseLocalProductId('abcServerId99'), isNull);
      expect(parseLocalProductId(''), isNull);
      expect(parseLocalProductId('local_'), isNull);
    });

    test('productIdsMatch still equates local_N and N', () {
      expect(productIdsMatch('local_3', '3'), isTrue);
      expect(productIdsMatch('3', 'local_3'), isTrue);
    });
  });
}
