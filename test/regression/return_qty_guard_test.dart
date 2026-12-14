import 'package:flutter_test/flutter_test.dart';

import 'package:c_billing/features/billing/domain/utils/return_qty_guard.dart';

void main() {
  group('ReturnQtyGuard', () {
    const line = ReturnQtyBillLine(
      itemId: 'line-1',
      productId: 'p1',
      quantity: 10,
      returnedQuantity: 4,
    );

    test('allows return within remaining', () {
      expect(
        ReturnQtyGuard.validate(
          billLines: const [line],
          requests: const [
            ReturnQtyRequest(
              productId: 'p1',
              productName: 'Rice',
              returnQuantity: 6,
              itemId: 'line-1',
            ),
          ],
        ),
        isNull,
      );
    });

    test('rejects when requested qty exceeds remaining (retry)', () {
      final err = ReturnQtyGuard.validate(
        billLines: const [line],
        requests: const [
          ReturnQtyRequest(
            productId: 'p1',
            productName: 'Rice',
            returnQuantity: 7,
            itemId: 'line-1',
          ),
        ],
      );
      expect(err, isNotNull);
      expect(err!, contains('max returnable'));
      expect(err, contains('Rice'));
    });

    test('sums multiple requests against the same line', () {
      final err = ReturnQtyGuard.validate(
        billLines: const [line],
        requests: const [
          ReturnQtyRequest(
            productId: 'p1',
            productName: 'Rice',
            returnQuantity: 4,
            itemId: 'line-1',
          ),
          ReturnQtyRequest(
            productId: 'p1',
            productName: 'Rice',
            returnQuantity: 3,
            itemId: 'line-1',
          ),
        ],
      );
      expect(err, isNotNull);
    });

    test('ignores zero/empty return requests', () {
      expect(
        ReturnQtyGuard.validate(
          billLines: const [line],
          requests: const [
            ReturnQtyRequest(
              productId: 'p1',
              productName: 'Rice',
              returnQuantity: 0,
            ),
          ],
        ),
        isNull,
      );
    });
  });
}
