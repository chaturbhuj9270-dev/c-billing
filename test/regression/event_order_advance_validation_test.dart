import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/event_service_charge.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_math.dart';

void main() {
  group('EventOrderMath advance ≤ total', () {
    test('equal advance is allowed', () {
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 1000,
          totalAmount: 1000,
        ),
        isTrue,
      );
    });

    test('advance below total is allowed', () {
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 400,
          totalAmount: 1000,
        ),
        isTrue,
      );
    });

    test('advance above total is rejected', () {
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 1000.01,
          totalAmount: 1000,
        ),
        isFalse,
      );
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 1500,
          totalAmount: 1000,
        ),
        isFalse,
      );
    });

    test('negative advance is rejected', () {
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: -1,
          totalAmount: 1000,
        ),
        isFalse,
      );
    });

    test('tiny float overage within epsilon is allowed', () {
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 1000.005,
          totalAmount: 1000,
        ),
        isTrue,
      );
    });

    test('clampAdvanceAmount never exceeds total', () {
      expect(
        EventOrderMath.clampAdvanceAmount(
          advanceAmount: 1500,
          totalAmount: 1000,
        ),
        1000,
      );
      expect(
        EventOrderMath.clampAdvanceAmount(
          advanceAmount: -5,
          totalAmount: 1000,
        ),
        0,
      );
      expect(
        EventOrderMath.clampAdvanceAmount(
          advanceAmount: 200,
          totalAmount: 0,
        ),
        0,
      );
    });

    test('remaining uses clamped advance so due is never negative', () {
      expect(
        EventOrderMath.computeRemainingAmount(
          totalAmount: 1000,
          advanceAmount: 1500,
        ),
        0,
      );
      expect(
        EventOrderMath.computeRemainingAmount(
          totalAmount: 1000,
          advanceAmount: 250,
        ),
        750,
      );
    });

    test('total includes named service charges when validating advance', () {
      final total = EventOrderMath.computeTotalAmount(
        orderType: OrderType.event,
        eventCharges: 5000,
        serviceCharges: const [
          EventServiceCharge(id: 'c1', description: 'Decor', amount: 2000),
          EventServiceCharge(id: 'c2', description: 'DJ', amount: 3000),
        ],
      );
      expect(total, 10000);
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 10000,
          totalAmount: total,
        ),
        isTrue,
      );
      expect(
        EventOrderMath.isAdvanceWithinTotal(
          advanceAmount: 10001,
          totalAmount: total,
        ),
        isFalse,
      );
    });
  });

  group('EventOrderMath qrAmountKinds', () {
    test('offers advance, pending and total when all positive', () {
      expect(
        EventOrderMath.qrAmountKinds(
          totalAmount: 1000,
          advanceAmount: 400,
          remainingAmount: 600,
        ),
        ['advance', 'pending', 'total'],
      );
    });

    test('omits zero slots', () {
      expect(
        EventOrderMath.qrAmountKinds(
          totalAmount: 1000,
          advanceAmount: 1000,
          remainingAmount: 0,
        ),
        ['advance', 'total'],
      );
      expect(
        EventOrderMath.qrAmountKinds(
          totalAmount: 0,
          advanceAmount: 0,
          remainingAmount: 0,
        ),
        isEmpty,
      );
    });
  });
}
