import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/pack_purchase_pricing.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';

/// Resolves purchase qty/price into stock-unit inputs for tax + footer totals.
///
/// Pack buys: entered qty is packs. Prefer [packPurchasePrice] (₹/pack) when
/// set so invoice line = packs × ₹/pack exactly; [enteredUnitPrice] is the
/// derived ₹/stock-unit (FIFO). Alternate UOM buys: entered price is per
/// alternate unit and is converted via [alternateFactorToStock].
class PurchaseLineBasis {
  final double baseQty;
  final double baseUnitPrice;
  final bool buyingAsPack;
  final bool buyingAsAlternate;
  /// When set (pack buy with ₹/pack), invoice line uses this instead of
  /// baseQty × rounded baseUnitPrice.
  final double? packLineTotal;

  const PurchaseLineBasis({
    required this.baseQty,
    required this.baseUnitPrice,
    required this.buyingAsPack,
    required this.buyingAsAlternate,
    this.packLineTotal,
  });

  /// Pre-GST line (taxable / untaxed total).
  double get exclusiveLineTotal =>
      packLineTotal ?? (baseQty * baseUnitPrice);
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
    /// ₹ per pack when the shopkeeper typed Purchase / Box (source of truth).
    double? packPurchasePrice,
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
      final baseQty =
          PackUnitConversion.toBaseQuantity(enteredQty, n).toDouble();
      final hasPackPrice =
          packPurchasePrice != null && packPurchasePrice >= 0;
      final basePrice = hasPackPrice
          ? PackUnitConversion.toBaseUnitPrice(packPurchasePrice, n)
          : enteredUnitPrice;
      return PurchaseLineBasis(
        baseQty: baseQty,
        baseUnitPrice: basePrice,
        buyingAsPack: true,
        buyingAsAlternate: false,
        packLineTotal: hasPackPrice
            ? PackPurchasePricing.packInvoiceLineTotal(
                packQty: enteredQty,
                packPurchasePrice: packPurchasePrice,
              )
            : null,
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
    double? packPurchasePrice,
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
      packPurchasePrice: packPurchasePrice,
    );
    // Pack + ₹/pack: tax on packs × pack price (exact). Else base qty × base ₹.
    final usePackLine =
        basis.buyingAsPack &&
        packPurchasePrice != null &&
        packPurchasePrice >= 0;
    return PurchaseTaxCalculator.calculate(
      quantity: usePackLine ? enteredQty : basis.baseQty,
      purchasePrice:
          usePackLine ? packPurchasePrice : basis.baseUnitPrice,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      isInterstate: isInterstate,
      isGstApplied: isGstApplied,
      gstMode: gstMode,
      hsnCode: hsnCode,
    );
  }
}
