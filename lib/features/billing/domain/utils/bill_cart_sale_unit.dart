import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/utils/qty.dart';

/// Result of switching a cart line's sell unit (Strip ↔ Tablet, Box ↔ base, …).
class BillCartSaleUnitResult {
  final String sellUnit;
  final double sellingPricePerBase;
  final double quantity;
  final int unitsPerPack;
  final String? innerUnit;
  final double? baseQtyPerInner;

  const BillCartSaleUnitResult({
    required this.sellUnit,
    required this.sellingPricePerBase,
    required this.quantity,
    required this.unitsPerPack,
    this.innerUnit,
    this.baseQtyPerInner,
  });

  double get lineTotal => sellingPricePerBase * quantity;
}

/// Pure cart sell-unit switch: resolves pack metadata, per-base price, and base qty.
///
/// Prefer [catalogUnitsPerPack] / [packSalesPrice] from the product catalog over
/// stale [itemUnitsPerPack] on the line (chips use catalog; a line stuck at
/// unitsPerPack=1 must not only rename the unit).
class BillCartSaleUnit {
  BillCartSaleUnit._();

  static BillCartSaleUnitResult apply({
    required double currentBaseQty,
    required String newSellUnit,
    required String? baseUnit,
    String? packUnit,
    required int itemUnitsPerPack,
    int? catalogUnitsPerPack,
    required double baseSalesPrice,
    double? packSalesPrice,
    String? innerUnit,
    double? baseQtyPerInner,
    required double maxStock,
  }) {
    final unitsPerPack = PackUnitConversion.normalizeUnitsPerPack(
      (catalogUnitsPerPack != null && catalogUnitsPerPack > 1)
          ? catalogUnitsPerPack
          : itemUnitsPerPack,
    );
    final resolvedInner = innerUnit;
    final resolvedBasePerInner = baseQtyPerInner;

    final sellingAsPack = PackUnitConversion.isSellingAsPack(
      sellUnit: newSellUnit,
      baseUnit: baseUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: resolvedInner,
    );
    final sellingAsInner = PackUnitConversion.isSellingAsInner(
      sellUnit: newSellUnit,
      baseUnit: baseUnit,
      innerUnit: resolvedInner,
      baseQtyPerInner: resolvedBasePerInner,
    );

    final perBase = PackUnitConversion.sellPricePerBaseUnit(
      baseSalesPrice: baseSalesPrice,
      packSalesPrice: packSalesPrice,
      sellingAsPack: sellingAsPack,
      unitsPerPack: unitsPerPack,
    );

    var qty = currentBaseQty;
    if (sellingAsPack) {
      final onePack = unitsPerPack.toDouble();
      if (qty < onePack - Qty.epsilon && maxStock >= onePack - Qty.epsilon) {
        qty = onePack;
      } else if (qty > maxStock) {
        qty = maxStock;
      }
    } else if (sellingAsInner) {
      final oneInner = resolvedBasePerInner ?? 1;
      if (qty < oneInner - Qty.epsilon && maxStock >= oneInner - Qty.epsilon) {
        qty = oneInner;
      } else if (qty > maxStock) {
        qty = maxStock;
      }
    } else if (newSellUnit.toLowerCase() == 'gm' ||
        newSellUnit.toLowerCase() == 'ml') {
      // leave fractional qty as-is
    } else {
      if (qty > maxStock) qty = maxStock;
      if (qty <= 0 && maxStock > 0) qty = maxStock < 1 ? maxStock : 1.0;
    }

    return BillCartSaleUnitResult(
      sellUnit: newSellUnit,
      sellingPricePerBase: perBase,
      quantity: qty,
      unitsPerPack: unitsPerPack,
      innerUnit: resolvedInner,
      baseQtyPerInner: resolvedBasePerInner,
    );
  }
}
