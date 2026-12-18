import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_line.dart';
import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';

/// Pure cart money helpers (no Firebase / Drift).
abstract final class PurchaseCartTotals {
  static double grandTotal(Iterable<PurchaseCartLine> lines) {
    var sum = 0.0;
    for (final line in lines) {
      sum += line.lineTotal;
    }
    return sum;
  }

  /// Prior supplier pending + cart grand total.
  ///
  /// Use for checkout / payment when the cart has lines. For empty-cart UI,
  /// prefer [sessionAmountDue] so Amount due shows ₹0 until products are added.
  static double amountDue({
    required double previousPendingPayable,
    required double cartGrandTotal,
  }) {
    final pending =
        previousPendingPayable.abs() <= SupplierLedgerMath.epsilon
            ? 0.0
            : previousPendingPayable;
    final grand =
        cartGrandTotal.abs() <= SupplierLedgerMath.epsilon ? 0.0 : cartGrandTotal;
    return pending + grand;
  }

  /// Display / pay-sheet due for the current cart session.
  /// Empty cart → 0 (previous pending stays visible as its own row).
  /// With lines → [amountDue] (previous + cart grand).
  static double sessionAmountDue({
    required double previousPendingPayable,
    required double cartGrandTotal,
    required bool cartHasLines,
  }) {
    if (!cartHasLines) return 0;
    return amountDue(
      previousPendingPayable: previousPendingPayable,
      cartGrandTotal: cartGrandTotal,
    );
  }

  /// Clamp a typed payment to (0, due] for UI before commit.
  /// Delegates to [PaymentAmountInput.clampPaymentAmount] (app-wide policy).
  static double clampPaymentAmount({
    required double requested,
    required double amountDue,
  }) {
    return PaymentAmountInput.clampPaymentAmount(
      requested: requested,
      maxAmount: amountDue,
    );
  }
}
