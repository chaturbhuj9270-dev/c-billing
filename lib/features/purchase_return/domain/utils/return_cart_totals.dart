import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_line.dart';
import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';

/// Pure helpers for return-cart money / qty (no Firebase / Drift).
abstract final class ReturnCartTotals {
  static double returnTotal(Iterable<ReturnCartLine> lines) {
    var sum = 0.0;
    for (final line in lines) {
      sum += line.amount;
    }
    return sum;
  }

  /// Empty cart → 0 session credit display; with lines → return total.
  static double sessionReturnCredit({
    required double returnGrandTotal,
    required bool cartHasLines,
  }) {
    if (!cartHasLines) return 0;
    return returnGrandTotal.abs() <= SupplierLedgerMath.epsilon
        ? 0.0
        : returnGrandTotal;
  }

  /// Max ledger credit = min(return total, live pending payable).
  static double maxLedgerCredit({
    required double returnGrandTotal,
    required double pendingPayable,
  }) {
    final credit = returnGrandTotal.abs() <= SupplierLedgerMath.epsilon
        ? 0.0
        : returnGrandTotal;
    final pending = pendingPayable.abs() <= SupplierLedgerMath.epsilon
        ? 0.0
        : pendingPayable;
    return credit < pending ? credit : pending;
  }

  static double clampLedgerCredit({
    required double requested,
    required double returnGrandTotal,
    required double pendingPayable,
  }) {
    final max = maxLedgerCredit(
      returnGrandTotal: returnGrandTotal,
      pendingPayable: pendingPayable,
    );
    return PaymentAmountInput.clampPaymentAmount(
      requested: requested,
      maxAmount: max,
    );
  }

  /// Clamp return qty into (0, available] — 0 means invalid / clear.
  static double clampReturnQty({
    required double requested,
    required double availableQty,
  }) {
    if (requested <= 0) return 0;
    if (availableQty <= 0) return 0;
    if (requested > availableQty) return availableQty;
    return requested;
  }

  /// Exclusive batch COGS line total (same basis as stock ledger / dashboard
  /// P. Return). Never adds product GST on top of exclusive purchasePrice.
  static double exclusiveLineAmount({
    required double quantity,
    required double purchasePrice,
  }) {
    if (quantity <= 0) return 0;
    return quantity * purchasePrice;
  }
}
