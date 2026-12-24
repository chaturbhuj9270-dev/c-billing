import 'package:c_billing/core/services/unit_catalog_service.dart';

/// Pack ↔ base unit conversion for bulk buy / loose sell
/// (e.g. Strip→Tablet, Bag→Kg, Box→Pcs) and product alternate UOMs
/// (e.g. buy Kg, stock/sell Meter).
///
/// Inventory, FIFO batches, and stock ledgers always use **base units**.
/// Pack qty is a UI / purchase-entry convenience only.
class PackUnitConversion {
  PackUnitConversion._();

  static const int defaultUnitsPerPack = 1;

  /// Built-in pack containers (also marked in [UnitCatalogService]).
  /// Kept for offline / pre-init fallback.
  static const List<String> knownPackUnits = ['Strip', 'Bag', 'Box', 'Dozen'];

  /// True when [unit] is a pack/container UOM (catalog or built-in fallback).
  static bool isKnownPackUnit(String? unit) {
    return UnitCatalogService.instance.isPackContainer(unit);
  }

  /// True when the product can be bought/sold as a pack.
  static bool hasPack({String? packUnit, int? unitsPerPack}) {
    final n = unitsPerPack ?? defaultUnitsPerPack;
    return n > 1 && packUnit != null && packUnit.trim().isNotEmpty;
  }

  /// True when outer pack contains an inner unit (Box → Bottle → Ltr/ml).
  /// Single-level packs (Strip→Tablet) leave these unset → false.
  static bool hasNestedPack({
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
  }) {
    final inner = innerUnit?.trim();
    final count = innerUnitsPerPack ?? 0;
    final qty = baseQtyPerInner ?? 0;
    return inner != null && inner.isNotEmpty && count > 0 && qty > 0;
  }

  /// Effective base units in one outer pack from nested factors.
  /// Example: 12 Bottle × 1 Ltr → 12; 12 × 500 ml (base=ml) → 6000.
  static int effectiveBaseUnitsPerPack({
    required int innerUnitsPerPack,
    required double baseQtyPerInner,
  }) {
    if (innerUnitsPerPack < 1 || baseQtyPerInner <= 0) {
      return defaultUnitsPerPack;
    }
    final v = (innerUnitsPerPack * baseQtyPerInner).round();
    return v < 1 ? defaultUnitsPerPack : v;
  }

  /// Resolve [unitsPerPack] for FIFO: nested → computed; else typed/single-level.
  static int resolveUnitsPerPack({
    int? unitsPerPack,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
  }) {
    if (hasNestedPack(
      innerUnit: innerUnit,
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
    )) {
      return effectiveBaseUnitsPerPack(
        innerUnitsPerPack: innerUnitsPerPack!,
        baseQtyPerInner: baseQtyPerInner!,
      );
    }
    return normalizeUnitsPerPack(unitsPerPack);
  }

  /// Convert a bottle size (value + ml/Ltr) into stock [baseUnit] quantity.
  /// Examples: 500 ml → 0.5 when stock is Ltr; 500 when stock is ml;
  /// 1 Ltr → 1 (Ltr stock) or 1000 (ml stock).
  static double baseQtyPerInnerFromSize({
    required double sizeValue,
    required String sizeUnit,
    required String? stockUnit,
  }) {
    if (sizeValue <= 0) return 0;
    final size = sizeUnit.trim().toLowerCase();
    final stock = stockUnit?.trim().toLowerCase() ?? '';
    double inMl;
    if (size == 'ml') {
      inMl = sizeValue;
    } else if (size == 'ltr' || size == 'l' || size == 'liter' || size == 'litre') {
      inMl = sizeValue * 1000;
    } else {
      // Non-volume inner (e.g. Pcs): treat size as already in stock units.
      return sizeValue;
    }
    if (stock == 'ml') return inMl;
    if (stock == 'ltr' || stock == 'l' || stock == 'liter' || stock == 'litre') {
      return inMl / 1000;
    }
    // Stock is not volume — keep the numeric size as base qty.
    return sizeValue;
  }

  /// Live purchase hint: "1 Box = 12 Bottle × 1 Ltr = 12 Ltr stock".
  static String nestedPackHint({
    required String? packUnit,
    required String? innerUnit,
    required int innerUnitsPerPack,
    required double baseQtyPerInner,
    required String? baseUnit,
    String? bottleSizeLabel,
  }) {
    final pack = (packUnit ?? 'pack').trim();
    final inner = (innerUnit ?? 'unit').trim();
    final base = (baseUnit ?? 'unit').trim();
    final effective = effectiveBaseUnitsPerPack(
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
    );
    final sizePart = (bottleSizeLabel != null && bottleSizeLabel.trim().isNotEmpty)
        ? bottleSizeLabel.trim()
        : _formatQtyLabel(baseQtyPerInner, base);
    final effectiveText = effective == effective.toDouble()
        ? '$effective'
        : effective.toStringAsFixed(2);
    return '1 $pack = $innerUnitsPerPack $inner × $sizePart = $effectiveText $base stock';
  }

  static String _formatQtyLabel(double qty, String unit) {
    final q = qty == qty.roundToDouble()
        ? qty.toInt().toString()
        : qty.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return '$q $unit';
  }

  static int normalizeUnitsPerPack(int? unitsPerPack) {
    final n = unitsPerPack ?? defaultUnitsPerPack;
    return n < 1 ? defaultUnitsPerPack : n;
  }

  /// Packs → base units (stock scale). Supports fractional packs.
  static double toBaseQuantity(num packOrBaseQty, int unitsPerPack) {
    final n = normalizeUnitsPerPack(unitsPerPack);
    if (n <= 1) return packOrBaseQty.toDouble();
    return packOrBaseQty.toDouble() * n;
  }

  /// Base units → pack display qty.
  static double toPackQuantity(num baseQty, int unitsPerPack) {
    final n = normalizeUnitsPerPack(unitsPerPack);
    if (n <= 1) return baseQty.toDouble();
    return baseQty / n;
  }

  /// Price entered per pack → price per base unit (FIFO / product cost).
  static double toBaseUnitPrice(num packPrice, int unitsPerPack) {
    final n = normalizeUnitsPerPack(unitsPerPack);
    if (n <= 1) return packPrice.toDouble();
    return packPrice / n;
  }

  /// Price per base → price for one pack (billing UI).
  static double toPackUnitPrice(num basePrice, int unitsPerPack) {
    final n = normalizeUnitsPerPack(unitsPerPack);
    if (n <= 1) return basePrice.toDouble();
    return (basePrice * n).toDouble();
  }

  /// Whether [sellUnit] refers to the pack (not base / not kg-gm).
  static bool isSellingAsPack({
    required String? sellUnit,
    required String? baseUnit,
    required String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
  }) {
    if (!hasPack(packUnit: packUnit, unitsPerPack: unitsPerPack)) return false;
    final sell = sellUnit?.trim().toLowerCase();
    final pack = packUnit!.trim().toLowerCase();
    if (sell == null || sell.isEmpty) return false;
    // Mid unit (Bottle) is not the outer pack.
    final inner = innerUnit?.trim().toLowerCase();
    if (inner != null && inner.isNotEmpty && sell == inner) return false;
    if (sell == pack) return true;
    final base = baseUnit?.trim().toLowerCase();
    return sell != base && sell == pack;
  }

  /// Whether [sellUnit] is the nested mid unit (e.g. Bottle).
  static bool isSellingAsInner({
    required String? sellUnit,
    required String? baseUnit,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    final sell = sellUnit?.trim().toLowerCase();
    final inner = innerUnit?.trim().toLowerCase();
    if (sell == null || sell.isEmpty || inner == null || inner.isEmpty) {
      return false;
    }
    if (sell != inner) return false;
    final base = baseUnit?.trim().toLowerCase();
    if (base != null && base.isNotEmpty && sell == base) return false;
    final qty = baseQtyPerInner ?? 0;
    return qty > 0;
  }

  /// Convert a UI quantity in [sellUnit] into base-unit quantity for stock.
  static double displayToBaseQty({
    required double displayQty,
    required String? sellUnit,
    required String? baseUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    final sell = sellUnit?.trim().toLowerCase();
    final base = baseUnit?.trim().toLowerCase();

    // Mass / volume sub-units (existing behaviour).
    if (sell == 'gm' && base == 'kg') return displayQty / 1000;
    if (sell == 'ml' && base == 'ltr') return displayQty / 1000;

    if (isSellingAsInner(
      sellUnit: sellUnit,
      baseUnit: baseUnit,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
    )) {
      return displayQty * (baseQtyPerInner ?? 1);
    }

    if (isSellingAsPack(
      sellUnit: sellUnit,
      baseUnit: baseUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
    )) {
      return displayQty * normalizeUnitsPerPack(unitsPerPack);
    }
    return displayQty;
  }

  /// Convert base qty to UI display qty for [sellUnit].
  static double baseToDisplayQty({
    required double baseQty,
    required String? sellUnit,
    required String? baseUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    final sell = sellUnit?.trim().toLowerCase();
    final base = baseUnit?.trim().toLowerCase();

    if (sell == 'gm' && base == 'kg') return baseQty * 1000;
    if (sell == 'ml' && base == 'ltr') return baseQty * 1000;

    if (isSellingAsInner(
      sellUnit: sellUnit,
      baseUnit: baseUnit,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
    )) {
      final f = baseQtyPerInner ?? 1;
      if (f <= 0) return baseQty;
      return baseQty / f;
    }

    if (isSellingAsPack(
      sellUnit: sellUnit,
      baseUnit: baseUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
    )) {
      return toPackQuantity(baseQty, normalizeUnitsPerPack(unitsPerPack));
    }
    return baseQty;
  }

  /// Max sellable in display unit from base stock.
  static double maxStockInDisplayUnit({
    required num baseStock,
    required String? sellUnit,
    required String? baseUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    return baseToDisplayQty(
      baseQty: baseStock.toDouble(),
      sellUnit: sellUnit,
      baseUnit: baseUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
    );
  }

  /// Effective **per-base** sell price for bill lines / FIFO revenue.
  /// Pack sale uses [packSalesPrice] ÷ unitsPerPack (not base×N), so strip
  /// and tablet can have independent list prices.
  static double sellPricePerBaseUnit({
    required double baseSalesPrice,
    double? packSalesPrice,
    required bool sellingAsPack,
    int? unitsPerPack,
  }) {
    final n = normalizeUnitsPerPack(unitsPerPack);
    if (sellingAsPack && packSalesPrice != null && packSalesPrice > 0 && n > 1) {
      return packSalesPrice / n;
    }
    return baseSalesPrice;
  }

  /// Price shown in UI for the selected sell unit (pack or base).
  static double displaySellPrice({
    required double baseSalesPrice,
    double? packSalesPrice,
    required bool sellingAsPack,
    int? unitsPerPack,
  }) {
    if (sellingAsPack) {
      final n = normalizeUnitsPerPack(unitsPerPack);
      if (packSalesPrice != null && packSalesPrice > 0) return packSalesPrice;
      return toPackUnitPrice(baseSalesPrice, n);
    }
    return baseSalesPrice;
  }

  /// Suggested stock unit when buying a pack (Bag→Kg, Strip→Tablet).
  /// Prefers catalog [UnitDefinition.defaultSubUnit], then built-in map.
  static String? suggestedBaseUnitForPack(String? packUnit) {
    final fromCatalog =
        UnitCatalogService.instance.defaultSubUnitFor(packUnit);
    if (fromCatalog != null && fromCatalog.trim().isNotEmpty) {
      return fromCatalog.trim();
    }
    switch ((packUnit ?? '').trim().toLowerCase()) {
      case 'bag':
        return 'Kg';
      case 'strip':
        return 'Tablet';
      case 'box':
      case 'dozen':
        return 'Pcs';
      default:
        return null;
    }
  }

  /// Example content for one pack, e.g. "50 Kg" or "10 Tablet".
  static String unitsPerPackExample({
    required String? packUnit,
    required String? baseUnit,
  }) {
    final pack = (packUnit ?? 'pack').trim();
    final base = (baseUnit ?? suggestedBaseUnitForPack(pack) ?? 'unit').trim();
    if (pack.toLowerCase() == 'bag') return 'e.g. 50 $base';
    if (pack.toLowerCase() == 'strip') return 'e.g. 10 $base';
    return 'e.g. 10 $base';
  }

  /// Invoice / ledger total when buying packs at a **per-base** rate.
  /// Example: 2 Bag × 50 Kg × ₹40/Kg = ₹4000.
  static double packPurchaseTotal({
    required num packQty,
    required int unitsPerPack,
    required num pricePerBaseUnit,
  }) {
    return toBaseQuantity(packQty, unitsPerPack) * pricePerBaseUnit.toDouble();
  }

  /// How many stock units equal one of [transactionUnit].
  /// Order: identical to stock → 1; inner mid-unit → baseQtyPerInner;
  /// pack → unitsPerPack; conversion table; kg↔gm / ltr↔ml subunits; else 1.
  static double factorToStock({
    required String? transactionUnit,
    required String? stockUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
    List<ProductUomConversion> conversions = const [],
  }) {
    final tx = transactionUnit?.trim().toLowerCase();
    final stock = stockUnit?.trim().toLowerCase();
    if (tx == null || tx.isEmpty) return 1;
    if (stock != null && stock.isNotEmpty && tx == stock) return 1;

    if (isSellingAsInner(
      sellUnit: transactionUnit,
      baseUnit: stockUnit,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
    )) {
      return baseQtyPerInner!;
    }

    if (isSellingAsPack(
      sellUnit: transactionUnit,
      baseUnit: stockUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
    )) {
      return normalizeUnitsPerPack(unitsPerPack).toDouble();
    }

    for (final c in conversions) {
      if (c.unit.trim().toLowerCase() == tx && c.factorToStock > 0) {
        return c.factorToStock;
      }
    }

    // Fixed mass / volume subunits relative to stock.
    if (tx == 'gm' && stock == 'kg') return 0.001;
    if (tx == 'kg' && stock == 'gm') return 1000;
    if (tx == 'ml' && stock == 'ltr') return 0.001;
    if (tx == 'ltr' && stock == 'ml') return 1000;

    return 1;
  }

  /// Transaction qty in [transactionUnit] → stock qty.
  static double toStockQuantity({
    required num transactionQty,
    required String? transactionUnit,
    required String? stockUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
    List<ProductUomConversion> conversions = const [],
  }) {
    final factor = factorToStock(
      transactionUnit: transactionUnit,
      stockUnit: stockUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
      conversions: conversions,
    );
    return transactionQty.toDouble() * factor;
  }

  /// Price entered per transaction UOM → price per stock unit.
  static double toStockUnitPrice({
    required num pricePerTransactionUnit,
    required String? transactionUnit,
    required String? stockUnit,
    String? packUnit,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
    List<ProductUomConversion> conversions = const [],
  }) {
    final factor = factorToStock(
      transactionUnit: transactionUnit,
      stockUnit: stockUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
      conversions: conversions,
    );
    if (factor <= 0) return pricePerTransactionUnit.toDouble();
    return pricePerTransactionUnit / factor;
  }

  /// UI price for one mid unit (Bottle) from per-base list price.
  static double displayInnerSellPrice({
    required double baseSalesPrice,
    required double baseQtyPerInner,
  }) {
    if (baseQtyPerInner <= 0) return baseSalesPrice;
    return baseSalesPrice * baseQtyPerInner;
  }

  /// The product's own default sales unit, else the child (stock) unit.
  /// The master unit is picked only when it alone has a price, so a child unit
  /// is never sold at zero by default.
  static String resolveDefaultSalesUnit({
    String? defaultSalesUnit,
    String? stockUnit,
    String? packUnit,
    int? unitsPerPack,
    double? stockUnitPrice,
    double? packSalesPrice,
  }) {
    final preferred = defaultSalesUnit?.trim();
    if (preferred != null && preferred.isNotEmpty) return preferred;
    if ((stockUnitPrice ?? 0) <= 0 &&
        (packSalesPrice ?? 0) > 0 &&
        hasPack(packUnit: packUnit, unitsPerPack: unitsPerPack)) {
      return packUnit!.trim();
    }
    final stock = stockUnit?.trim();
    if (stock != null && stock.isNotEmpty) return stock;
    return 'pcs';
  }

  /// Prefer product default purchase unit, else pack when configured, else stock.
  static String resolveDefaultPurchaseUnit({
    String? defaultPurchaseUnit,
    String? stockUnit,
    String? packUnit,
    int? unitsPerPack,
  }) {
    final preferred = defaultPurchaseUnit?.trim();
    if (preferred != null && preferred.isNotEmpty) return preferred;
    if (hasPack(packUnit: packUnit, unitsPerPack: unitsPerPack)) {
      return packUnit!.trim();
    }
    final stock = stockUnit?.trim();
    if (stock != null && stock.isNotEmpty) return stock;
    return 'pcs';
  }

  /// Human-readable stock: "150 Tablet (15 Strip)".
  static String formatStockLabel({
    required num baseStock,
    String? baseUnit,
    String? packUnit,
    int? unitsPerPack,
  }) {
    final baseLabel = (baseUnit != null && baseUnit.trim().isNotEmpty)
        ? baseUnit.trim()
        : 'pcs';
    final stock = baseStock.toDouble();
    final stockText = stock == stock.roundToDouble()
        ? stock.toInt().toString()
        : stock.toStringAsFixed(2);
    if (!hasPack(packUnit: packUnit, unitsPerPack: unitsPerPack)) {
      return '$stockText $baseLabel';
    }
    final n = normalizeUnitsPerPack(unitsPerPack);
    final packs = (stock / n).floor();
    final loose = stock - (packs * n);
    final packLabel = packUnit!.trim();
    if (loose.abs() < 1e-9) {
      return '$stockText $baseLabel ($packs $packLabel)';
    }
    final looseText = loose == loose.roundToDouble()
        ? loose.toInt().toString()
        : loose.toStringAsFixed(2);
    return '$stockText $baseLabel ($packs $packLabel + $looseText)';
  }
}
