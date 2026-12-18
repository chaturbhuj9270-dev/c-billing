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

  group('billLineProductId', () {
    test('strips _batch_ suffix used by cart / bill line keys', () {
      expect(billLineProductId('local_42_batch_7'), 'local_42');
      expect(billLineProductId('abcServer_batch_99'), 'abcServer');
      expect(billLineProductId('plainId'), 'plainId');
      expect(billLineProductId(''), '');
    });

    test('batch-stripped id still matches catalog via productIdsMatch', () {
      final cartKey = 'local_5_batch_12';
      expect(productIdsMatch(billLineProductId(cartKey), 'local_5'), isTrue);
      expect(productIdsMatch(billLineProductId(cartKey), '5'), isTrue);
    });
  });
}
