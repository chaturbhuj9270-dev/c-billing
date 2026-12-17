import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/utils/money_format.dart';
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

  /// Display-only base unit price (always 2 dp). Invoice / FIFO still use the
  /// full double via [packPurchasePrice] / [basePurchaseFromPack] — never
  /// re-parse this string for pack line totals (that caused ₹699.60).
  static String formatBasePurchasePrice(double baseUnitPrice) {
    return MoneyFormat.amount(baseUnitPrice);
  }

  /// Invoice / footer line for pack buy: packs × ₹/pack (exact), not
  /// packs × unitsPerPack × round(₹/pack ÷ units, 2).
  static double packInvoiceLineTotal({
    required double packQty,
    required double packPurchasePrice,
  }) {
    return packQty * packPurchasePrice;
  }

  /// Sale fields start empty on pack buy — never auto-fill from purchase cost.
  static bool shouldLeaveSalePricesEmpty({required bool buyAsPack}) =>
      buyAsPack;

  /// Resolve Add Purchase pack mode when product master is misconfigured
  /// (e.g. [stockUnit] = Strip with no packUnit) or pack metadata is present.
  ///
  /// Returns null when the caller should keep non-pack / alternate-UOM paths.
  static PackBuySelection? resolvePackBuySelection({
    required String? stockUnit,
    required String? packUnit,
    required int unitsPerPack,
    required String preferredPurchaseUnit,
    required bool packUnitAvailable,
    required bool Function(String? unit) isPackContainer,
    required String? Function(String? pack) suggestedBaseUnit,
    required String fallbackStockUnit,
  }) {
    final pack = packUnit?.trim();
    final stock = stockUnit?.trim();
    final preferred = preferredPurchaseUnit.trim();
    final hasPackMeta = pack != null &&
        pack.isNotEmpty &&
        unitsPerPack > 1 &&
        preferred.toLowerCase() == pack.toLowerCase();

    if (hasPackMeta) {
      final base = (stock != null &&
              stock.isNotEmpty &&
              !isPackContainer(stock))
          ? stock
          : (suggestedBaseUnit(pack) ?? fallbackStockUnit);
      return PackBuySelection(
        purchasePackUnit: pack,
        stockUnit: base,
        unitsPerPackText: unitsPerPack > 1 ? '$unitsPerPack' : '',
        packUnitWasAvailable: packUnitAvailable,
      );
    }

    // Product.unit mistakenly set to Strip/Bag/Box — still open pack UI.
    if (stock != null && stock.isNotEmpty && isPackContainer(stock)) {
      return PackBuySelection(
        purchasePackUnit: stock,
        stockUnit: suggestedBaseUnit(stock) ?? fallbackStockUnit,
        unitsPerPackText: unitsPerPack > 1 ? '$unitsPerPack' : '',
        packUnitWasAvailable: true,
      );
    }

    if (preferred.isNotEmpty &&
        isPackContainer(preferred) &&
        (stock == null ||
            stock.isEmpty ||
            preferred.toLowerCase() != stock.toLowerCase())) {
      return PackBuySelection(
        purchasePackUnit: preferred,
        stockUnit: (stock != null &&
                stock.isNotEmpty &&
                !isPackContainer(stock))
            ? stock
            : (suggestedBaseUnit(preferred) ?? fallbackStockUnit),
        unitsPerPackText: unitsPerPack > 1 ? '$unitsPerPack' : '',
        packUnitWasAvailable: packUnitAvailable,
      );
    }

    return null;
  }

  /// Seed Edit Purchase pack/master–subunit fields from batch (base) + product.
  ///
  /// Returns null when the product is not a pack (caller keeps flat edit UI).
  static EditPackPurchaseSeed? seedEditPackForm({
    required double baseQty,
    required double basePurchasePrice,
    required double batchSellingPrice,
    required String? productStockUnit,
    required String? productPackUnit,
    required int productUnitsPerPack,
    required double? productPackSalesPrice,
    required double productSalesPrice,
    required bool Function(String? unit) isPackContainer,
    required String? Function(String? pack) suggestedBaseUnit,
    required String fallbackStockUnit,
  }) {
    final n = PackUnitConversion.normalizeUnitsPerPack(productUnitsPerPack);
    final sel = resolvePackBuySelection(
      stockUnit: productStockUnit,
      packUnit: productPackUnit,
      unitsPerPack: n,
      preferredPurchaseUnit: (productPackUnit != null &&
              productPackUnit.trim().isNotEmpty)
          ? productPackUnit.trim()
          : (productStockUnit ?? ''),
      packUnitAvailable: true,
      isPackContainer: isPackContainer,
      suggestedBaseUnit: suggestedBaseUnit,
      fallbackStockUnit: fallbackStockUnit,
    );
    final hasConfiguredPack = PackUnitConversion.hasPack(
      packUnit: productPackUnit,
      unitsPerPack: n,
    );
    if (!hasConfiguredPack && sel == null) return null;

    final packUnit = (hasConfiguredPack
            ? productPackUnit!.trim()
            : sel!.purchasePackUnit)
        .trim();
    final stockUnit = (hasConfiguredPack
            ? (productStockUnit != null &&
                    productStockUnit.trim().isNotEmpty &&
                    !isPackContainer(productStockUnit)
                ? productStockUnit.trim()
                : (suggestedBaseUnit(packUnit) ?? fallbackStockUnit))
            : sel!.stockUnit)
        .trim();
    final units = hasConfiguredPack
        ? n
        : PackUnitConversion.normalizeUnitsPerPack(
            int.tryParse(sel!.unitsPerPackText),
          );
    if (units <= 1 || packUnit.isEmpty) return null;

    final packQty = PackUnitConversion.toPackQuantity(baseQty, units);
    final packPurchase =
        PackUnitConversion.toPackUnitPrice(basePurchasePrice, units);
    final packSale = (productPackSalesPrice != null && productPackSalesPrice > 0)
        ? productPackSalesPrice
        : PackUnitConversion.toPackUnitPrice(
            productSalesPrice > 0 ? productSalesPrice : batchSellingPrice,
            units,
          );
    final unitSale = productSalesPrice > 0
        ? productSalesPrice
        : (batchSellingPrice > 0 ? batchSellingPrice : 0.0);

    return EditPackPurchaseSeed(
      packUnit: packUnit,
      stockUnit: stockUnit,
      unitsPerPack: units,
      packQty: packQty,
      packPurchasePrice: packPurchase,
      basePurchasePrice: basePurchasePrice,
      packSalesPrice: packSale,
      unitSalesPrice: unitSale,
    );
  }

  /// Pack-form edit → FIFO base qty/price + product sale stamps.
  static EditPackPurchaseSave? resolveEditPackSave({
    required double packQty,
    required double packPurchasePrice,
    required double packSalesPrice,
    required double unitSalesPrice,
    required int unitsPerPack,
    required String packUnit,
    required String stockUnit,
  }) {
    final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
    final pack = packUnit.trim();
    final stock = stockUnit.trim();
    if (n <= 1 || pack.isEmpty || packQty <= 0 || packPurchasePrice < 0) {
      return null;
    }
    return EditPackPurchaseSave(
      baseQty: PackUnitConversion.toBaseQuantity(packQty, n),
      basePurchasePrice:
          PackUnitConversion.toBaseUnitPrice(packPurchasePrice, n),
      unitSalesPrice: unitSalesPrice < 0 ? 0 : unitSalesPrice,
      packSalesPrice: packSalesPrice < 0 ? 0 : packSalesPrice,
      unitsPerPack: n,
      packUnit: pack,
      stockUnit: stock.isNotEmpty ? stock : 'pcs',
    );
  }
}

/// Result of [PackPurchasePricing.resolvePackBuySelection].
class PackBuySelection {
  final String purchasePackUnit;
  final String stockUnit;
  final String unitsPerPackText;
  final bool packUnitWasAvailable;

  const PackBuySelection({
    required this.purchasePackUnit,
    required this.stockUnit,
    required this.unitsPerPackText,
    required this.packUnitWasAvailable,
  });
}

/// Seed values for Edit Purchase when the product/batch is a pack buy
/// (Strip→Tablet, Bag→Kg). FIFO still stores base qty / base unit cost.
class EditPackPurchaseSeed {
  final String packUnit;
  final String stockUnit;
  final int unitsPerPack;
  final double packQty;
  final double packPurchasePrice;
  final double basePurchasePrice;
  final double packSalesPrice;
  final double unitSalesPrice;

  const EditPackPurchaseSeed({
    required this.packUnit,
    required this.stockUnit,
    required this.unitsPerPack,
    required this.packQty,
    required this.packPurchasePrice,
    required this.basePurchasePrice,
    required this.packSalesPrice,
    required this.unitSalesPrice,
  });
}

/// Convert Edit Purchase pack-form fields back to FIFO base qty/price.
class EditPackPurchaseSave {
  final double baseQty;
  final double basePurchasePrice;
  final double unitSalesPrice;
  final double packSalesPrice;
  final int unitsPerPack;
  final String packUnit;
  final String stockUnit;

  const EditPackPurchaseSave({
    required this.baseQty,
    required this.basePurchasePrice,
    required this.unitSalesPrice,
    required this.packSalesPrice,
    required this.unitsPerPack,
    required this.packUnit,
    required this.stockUnit,
  });
}
