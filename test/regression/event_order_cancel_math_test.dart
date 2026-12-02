import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_cancel_math.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_math.dart';

void main() {
  group('EventOrderCancelMath.canCancel', () {
    test('open statuses can cancel; cancelled and converted cannot', () {
      expect(EventOrderCancelMath.canCancel(OrderStatus.pending), isTrue);
      expect(EventOrderCancelMath.canCancel(OrderStatus.confirmed), isTrue);
      expect(EventOrderCancelMath.canCancel(OrderStatus.inProgress), isTrue);
      expect(EventOrderCancelMath.canCancel(OrderStatus.delivered), isTrue);
      expect(EventOrderCancelMath.canCancel(OrderStatus.cancelled), isFalse);
      expect(
        EventOrderCancelMath.canCancel(OrderStatus.convertedToBill),
        isFalse,
      );
    });

    test('integer status follows the same rule', () {
      expect(
        EventOrderCancelMath.canCancelIndex(OrderStatus.confirmed.index),
        isTrue,
      );
      expect(
        EventOrderCancelMath.canCancelIndex(OrderStatus.cancelled.index),
        isFalse,
      );
      expect(EventOrderCancelMath.canCancelIndex(99), isFalse);
    });
  });

  group('reason', () {
    test('blank reasons are rejected', () {
      expect(EventOrderCancelMath.isReasonValid(null), isFalse);
      expect(EventOrderCancelMath.isReasonValid(''), isFalse);
      expect(EventOrderCancelMath.isReasonValid('   '), isFalse);
      expect(EventOrderCancelMath.isReasonValid('Customer cancelled'), isTrue);
    });
  });

  group('tryParseLocalId', () {
    test('parses local_N and numeric ids; leaves server UUIDs unresolved', () {
      expect(EventOrderCancelMath.tryParseLocalId('local_42'), 42);
      expect(EventOrderCancelMath.tryParseLocalId('17'), 17);
      // Synced domain ids are Firestore ids — must NOT become 0.
      expect(
        EventOrderCancelMath.tryParseLocalId(
          'a1b2c3d4-e5f6-7890-abcd-ef1234567890',
        ),
        isNull,
      );
      expect(EventOrderCancelMath.tryParseLocalId('local_'), isNull);
      expect(EventOrderCancelMath.tryParseLocalId(''), isNull);
    });
  });

  group('advance refund money model', () {
    test('refundable advance nets out prior credits', () {
      expect(
        EventOrderCancelMath.refundableAdvance(advanceAmount: 3000),
        3000,
      );
      expect(
        EventOrderCancelMath.refundableAdvance(
          advanceAmount: 3000,
          refundedAdvanceAmount: 1000,
        ),
        2000,
      );
      expect(
        EventOrderCancelMath.refundableAdvance(
          advanceAmount: 500,
          refundedAdvanceAmount: 500,
        ),
        0,
      );
    });

    test('ledger credit is negative advance when refunding, else zero', () {
      expect(
        EventOrderCancelMath.ledgerCreditDelta(
          refundableAdvance: 2500,
          refundAdvance: true,
        ),
        -2500,
      );
      expect(
        EventOrderCancelMath.ledgerCreditDelta(
          refundableAdvance: 2500,
          refundAdvance: false,
        ),
        0,
      );
      expect(
        EventOrderCancelMath.ledgerCreditDelta(
          refundableAdvance: 0,
          refundAdvance: true,
        ),
        0,
      );
    });

    test('cancelling removes open due from display pending math', () {
      expect(EventOrderCancelMath.openDueRemoved(7000), 7000);
      expect(EventOrderCancelMath.openDueRemoved(0.004), 0);

      // Cancelled orders leave EventOrderMath books (due + advance out).
      final open = EventOrder(
        id: '1',
        orderType: OrderType.event,
        customerName: 'A',
        customerContact: '9',
        orderName: 'Wedding',
        eventDate: DateTime(2026, 12, 20),
        eventCharges: 10000,
        totalAmount: 10000,
        advanceAmount: 3000,
        remainingAmount: 7000,
        status: OrderStatus.confirmed,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );
      final cancelled = open.copyWith(
        status: OrderStatus.cancelled,
        cancellationReason: 'Date changed',
        refundedAdvanceAmount: 3000,
      );
      final before = EventOrderMath.summarize([open]);
      final after = EventOrderMath.summarize([cancelled]);
      expect(before.due, 7000);
      expect(before.advance, 3000);
      expect(after.due, 0);
      expect(after.advance, 0);
      expect(after.count, 0);

      // Ledger credit of -3000 (separate from EventOrderMath) + due removed
      // clears the whole booking from the customer's combined pending.
      final displayPendingChange =
          -EventOrderCancelMath.openDueRemoved(open.remainingAmount) +
          EventOrderCancelMath.ledgerCreditDelta(
            refundableAdvance: open.advanceAmount,
            refundAdvance: true,
          );
      expect(displayPendingChange, -10000);
    });
  });
}
