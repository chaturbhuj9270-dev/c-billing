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

  /// Clamp a typed payment to (0, due] for UI before commit.
  static double clampPaymentAmount({
    required double requested,
    required double amountDue,
  }) {
    if (requested <= SupplierLedgerMath.epsilon) return 0;
    if (requested > amountDue + SupplierLedgerMath.epsilon) {
      return amountDue < 0 ? 0 : amountDue;
    }
    return requested;
  }
}
