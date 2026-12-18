import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_totals.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PaymentAmountInput', () {
    test('tryParse strips commas and rejects blank', () {
      expect(PaymentAmountInput.tryParse('1,234.50'), 1234.5);
      expect(PaymentAmountInput.tryParse(''), isNull);
      expect(PaymentAmountInput.tryParse('  '), isNull);
      expect(PaymentAmountInput.tryParse('abc'), isNull);
    });

    test('clampToMax never exceeds max; negatives → 0', () {
      expect(
        PaymentAmountInput.clampToMax(requested: 150, maxAmount: 100),
        100,
      );
      expect(
        PaymentAmountInput.clampToMax(requested: 50, maxAmount: 100),
        50,
      );
      expect(
        PaymentAmountInput.clampToMax(requested: -5, maxAmount: 100),
        0,
      );
      expect(
        PaymentAmountInput.clampToMax(requested: 10, maxAmount: -1),
        0,
      );
    });

    test('clampPaymentAmount treats tiny / empty as 0', () {
      expect(
        PaymentAmountInput.clampPaymentAmount(requested: 0, maxAmount: 100),
        0,
      );
      expect(
        PaymentAmountInput.clampPaymentAmount(requested: 0.005, maxAmount: 100),
        0,
      );
      expect(
        PaymentAmountInput.clampPaymentAmount(requested: 999, maxAmount: 100),
        100,
      );
    });

    test('liveClamp rewrites text only when exceeded', () {
      final over = PaymentAmountInput.liveClamp(
        rawText: '250',
        maxAmount: 100,
      );
      expect(over.exceeded, isTrue);
      expect(over.clamped, 100);
      expect(over.cappedDisplayText, '100.00');

      final ok = PaymentAmountInput.liveClamp(
        rawText: '40.5',
        maxAmount: 100,
      );
      expect(ok.exceeded, isFalse);
      expect(ok.clamped, 40.5);
      expect(ok.cappedDisplayText, isNull);
    });

    test('PurchaseCartTotals.clampPaymentAmount delegates to shared helper', () {
      expect(
        PurchaseCartTotals.clampPaymentAmount(
          requested: 999,
          amountDue: 100,
        ),
        PaymentAmountInput.clampPaymentAmount(
          requested: 999,
          maxAmount: 100,
        ),
      );
    });
  });
}
