import '../../features/billing/domain/entities/bill_tax_settings.dart';
import '../../features/inventory_management/domain/utils/purchase_tax_calculator.dart';

/// Pure-Dart GST inclusive/exclusive resolution & COGS helpers.
///
/// Single source of truth shared by Purchase, Billing/Sale, and the upcoming
/// GST module (GSTR-1 / GSTR-2B / ITC / GSTR-3B).
class GstModeResolver {
  GstModeResolver._();

  /// Resolves the default purchase GST mode:
  /// product override (when non-null) > shop default.
  static GstMode resolvePurchaseMode({
    required bool? productInclusive,
    required bool shopDefaultInclusive,
  }) {
    final inclusive = productInclusive ?? shopDefaultInclusive;
    return inclusive ? GstMode.includeGst : GstMode.excludeGst;
  }

  /// Resolves the default sale GST mode:
  /// product override (when non-null) > shop default.
  static GstMode resolveSaleMode({
    required bool? productInclusive,
    required bool shopDefaultInclusive,
  }) {
    final inclusive = productInclusive ?? shopDefaultInclusive;
    return inclusive ? GstMode.includeGst : GstMode.excludeGst;
  }

  /// Resolves the unit cost stored on FIFO `PurchaseBatchEntity.purchasePrice`.
  ///
  /// - When GST is NOT applied, or GST is Exclusive: batch cost is
  ///   [enteredUnitPrice] (already tax-exclusive).
  /// - When GST IS applied and Inclusive:
  ///   - If [useExclusiveCogsForInclusive] is true (standard ITC accounting),
  ///     returns the extracted tax-exclusive unit base (`tax.taxableValue / quantity`)
  ///     so profit is not understated by claimable input tax credit.
  ///   - Otherwise (non-ITC / composition shop), returns [enteredUnitPrice].
  static double resolvePurchaseBatchUnitCost({
    required double enteredUnitPrice,
    required double quantity,
    required PurchaseTaxResult tax,
    required bool useExclusiveCogsForInclusive,
  }) {
    if (!tax.isGstApplied || !tax.isTaxInclusive) {
      return enteredUnitPrice;
    }
    if (!useExclusiveCogsForInclusive || quantity <= 0) {
      return enteredUnitPrice;
    }
    return tax.taxableValue / quantity;
  }
}
