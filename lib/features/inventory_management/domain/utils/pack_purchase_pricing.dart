import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';

/// Pack / box purchase form helpers (UI convenience only).
///
/// Inventory, FIFO and [processPurchase] still receive **base-unit** qty/price.
/// Pack price ÷ items-in-pack uses [PackUnitConversion.toBaseUnitPrice] — no
/// parallel math. GST inclusive/exclusive continues through [PurchaseTaxCalculator].
class PackPurchasePricing {
  PackPurchasePricing._();

  /// Default when buying as pack/box: pack price already includes GST.
  static GstMode defaultGstModeForPackBuy() => GstMode.includeGst;

  /// "Exclude GST" toggle: OFF → inclusive (default); ON → exclusive.
  static GstMode gstModeFromExcludeToggle(bool excludeGst) {
    return excludeGst ? GstMode.excludeGst : GstMode.includeGst;
  }

  static bool excludeToggleFromGstMode(GstMode mode) {
    return mode == GstMode.excludeGst;
  }

  /// Per-item (base) purchase = pack purchase ÷ items in pack.
  static double basePurchaseFromPack({
    required double packPurchasePrice,
    required int unitsPerPack,
  }) {
    return PackUnitConversion.toBaseUnitPrice(packPurchasePrice, unitsPerPack);
  }

  /// Sale fields start empty on pack buy — never auto-fill from purchase cost.
  static bool shouldLeaveSalePricesEmpty({required bool buyAsPack}) =>
      buyAsPack;
}
