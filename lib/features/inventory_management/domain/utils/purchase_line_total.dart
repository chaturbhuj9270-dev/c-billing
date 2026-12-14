import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';

/// Resolves purchase qty/price into stock-unit inputs for tax + footer totals.
///
/// Pack buys: entered qty is packs, [enteredUnitPrice] is **per stock unit**
/// (same as the purchase page `_priceController`). Alternate UOM buys: entered
/// price is per alternate unit and is converted via [alternateFactorToStock].
class PurchaseLineBasis {
  final double baseQty;
  final double baseUnitPrice;
  final bool buyingAsPack;
  final bool buyingAsAlternate;

  const PurchaseLineBasis({
    required this.baseQty,
    required this.baseUnitPrice,
    required this.buyingAsPack,
    required this.buyingAsAlternate,
  });

  /// Pre-GST line (taxable / untaxed total).
  double get exclusiveLineTotal => baseQty * baseUnitPrice;
}

class PurchaseLineTotal {
  PurchaseLineTotal._();

  static PurchaseLineBasis resolve({
    required double enteredQty,
    required double enteredUnitPrice,
    required bool buyAsPack,
    String? packUnit,
    int unitsPerPack = 1,
    String? alternatePurchaseUnit,
    double alternateFactorToStock = 1,
  }) {
    final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
    final buyingAsPack =
        buyAsPack &&
        packUnit != null &&
        packUnit.trim().isNotEmpty &&
        n > 1;
    final buyingAsAlternate =
        !buyingAsPack &&
        alternatePurchaseUnit != null &&
        alternatePurchaseUnit.trim().isNotEmpty &&
        alternateFactorToStock > 0 &&
        alternateFactorToStock != 1;

    if (buyingAsPack) {
      return PurchaseLineBasis(
        baseQty: PackUnitConversion.toBaseQuantity(enteredQty, n).toDouble(),
        baseUnitPrice: enteredUnitPrice,
        buyingAsPack: true,
        buyingAsAlternate: false,
      );
    }
    if (buyingAsAlternate) {
      return PurchaseLineBasis(
        baseQty: enteredQty * alternateFactorToStock,
        baseUnitPrice: enteredUnitPrice / alternateFactorToStock,
        buyingAsPack: false,
        buyingAsAlternate: true,
      );
    }
    return PurchaseLineBasis(
      baseQty: enteredQty,
      baseUnitPrice: enteredUnitPrice,
      buyingAsPack: false,
      buyingAsAlternate: false,
    );
  }

  /// Footer / invoice grand total (includes GST when applied).
  static PurchaseTaxResult invoiceTotal({
    required double enteredQty,
    required double enteredUnitPrice,
    required bool buyAsPack,
    String? packUnit,
    int unitsPerPack = 1,
    String? alternatePurchaseUnit,
    double alternateFactorToStock = 1,
    double cgstPercent = 0,
    double sgstPercent = 0,
    bool isInterstate = false,
    bool isGstApplied = false,
    GstMode gstMode = GstMode.excludeGst,
    String? hsnCode,
  }) {
    final basis = resolve(
      enteredQty: enteredQty,
      enteredUnitPrice: enteredUnitPrice,
      buyAsPack: buyAsPack,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      alternatePurchaseUnit: alternatePurchaseUnit,
      alternateFactorToStock: alternateFactorToStock,
    );
    return PurchaseTaxCalculator.calculate(
      quantity: basis.baseQty,
      purchasePrice: basis.baseUnitPrice,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      isInterstate: isInterstate,
      isGstApplied: isGstApplied,
      gstMode: gstMode,
      hsnCode: hsnCode,
    );
  }
}
