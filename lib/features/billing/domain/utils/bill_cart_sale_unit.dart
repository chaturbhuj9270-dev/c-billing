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
///
/// Qty always starts at **1 of the new sell unit** (1 Box → N base; Item → 1),
/// matching [BatchSelectionSheet] unit chips — never leave pack base qty after
/// switching to subunit (that showed 10×₹250 when Item was selected).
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
      // A middle unit (Pack of Box → Pack → Ampoule) comes in as its own pack.
      sellingAsPack: PackUnitConversion.isSellingAsPack(
        sellUnit: newSellUnit,
        baseUnit: baseUnit,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
      ),
      unitsPerPack: unitsPerPack,
    );

    // Match BatchSelectionSheet: every unit chip starts qty at 1 of that unit.
    // Keeping pack base qty (e.g. 10) after Box→Item made 10×₹250 look like a
    // "master" total while Item was selected.
    double qty;
    if (sellingAsPack) {
      final onePack = unitsPerPack.toDouble();
      qty = maxStock >= onePack - Qty.epsilon
          ? onePack
          : (maxStock > 0 ? maxStock : 0.0);
    } else if (sellingAsInner) {
      final oneInner = (resolvedBasePerInner ?? 1).toDouble();
      qty = maxStock >= oneInner - Qty.epsilon
          ? oneInner
          : (maxStock > 0 ? maxStock : 0.0);
    } else if (newSellUnit.toLowerCase() != baseUnit?.trim().toLowerCase() &&
        (newSellUnit.toLowerCase() == 'gm' ||
            newSellUnit.toLowerCase() == 'ml')) {
      // gm/ml quick chips set absolute qty themselves; preserve if already set.
      qty = currentBaseQty;
      if (qty > maxStock) qty = maxStock;
    } else {
      qty = maxStock <= 0
          ? 0.0
          : (maxStock < 1 - Qty.epsilon ? maxStock : 1.0);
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
