import 'package:c_billing/core/services/unit_catalog_service.dart';

/// What a purchase taught us about a product's units when goods are bought in
/// one unit and sold in another (1.5 Kg of cable = 100 Meter, also sold in
/// Feet).
///
/// Stock, FIFO, bills and ledgers only ever use the stock (sold) unit. This is
/// saved on the product so the next purchase and the billing screen know the
/// other units.
class PurchaseUnitLink {
  /// Unit on the supplier's bill (Kg). Null = bought in the sold unit.
  final String? purchaseUnit;

  /// Stock units received for one [purchaseUnit] (1 Kg = 66.67 Meter).
  final double factorToStock;
  final double? purchasePrice;

  /// Second unit the product is sold in (Feet), or null for none.
  final ProductUomConversion? saleUnit;

  const PurchaseUnitLink({
    this.purchaseUnit,
    this.factorToStock = 1,
    this.purchasePrice,
    this.saleUnit,
  });

  static bool _same(String? a, String? b) =>
      (a ?? '').trim().toLowerCase() == (b ?? '').trim().toLowerCase();

  /// Product unit settings after this purchase. Nested pack levels and other
  /// alternate units are kept while the stock unit stays the same.
  ({String? defaultPurchaseUnit, String? uomConversionsJson}) applyTo({
    required String? oldStockUnit,
    required String stockUnit,
    required String? defaultPurchaseUnit,
    required String? uomConversionsJson,
  }) {
    final bought = purchaseUnit?.trim() ?? '';
    final hasPurchase =
        bought.isNotEmpty && !_same(bought, stockUnit) && factorToStock > 0;
    final sale = saleUnit;
    final sameStock =
        (oldStockUnit ?? '').trim().isEmpty || _same(oldStockUnit, stockUnit);
    final rows = <ProductUomConversion>[
      for (final c in ProductUomConversion.decode(uomConversionsJson))
        if (c.isLevel ||
            (sameStock &&
                !c.isSaleUnit &&
                !(hasPurchase && _same(c.unit, bought)) &&
                !_same(c.unit, sale?.unit)))
          c,
      if (hasPurchase && !_same(bought, sale?.unit))
        ProductUomConversion(
          unit: bought,
          factorToStock: factorToStock,
          purchasePrice: purchasePrice,
        ),
      if (sale != null && !_same(sale.unit, stockUnit))
        ProductUomConversion(
          unit: sale.unit.trim(),
          factorToStock: sale.factorToStock,
          salesPrice: sale.salesPrice,
          purchasePrice: hasPurchase && _same(bought, sale.unit)
              ? purchasePrice
              : null,
          isSaleUnit: true,
        ),
    ];
    return (
      defaultPurchaseUnit: hasPurchase
          ? bought
          : (sameStock ? defaultPurchaseUnit : null),
      uomConversionsJson: ProductUomConversion.encode(rows),
    );
  }

  /// Fixed sizes, grouped by what they measure (length, weight, volume).
  static const List<Map<String, double>> _knownSizes = [
    {
      'meter': 1,
      'metre': 1,
      'm': 1,
      'feet': 0.3048,
      'foot': 0.3048,
      'ft': 0.3048,
      'inches': 0.0254,
      'inch': 0.0254,
      'cm': 0.01,
      'mm': 0.001,
      'yard': 0.9144,
    },
    {'kg': 1, 'grams': 0.001, 'gram': 0.001, 'gm': 0.001, 'mg': 0.000001},
    {'ltr': 1, 'litre': 1, 'liter': 1, 'ml': 0.001},
  ];

  /// How many [to] are in one [from] when that never changes
  /// (1 Meter = 3.28084 Feet). Null when only the shopkeeper knows (Kg → Meter).
  static double? knownFactor(String? from, String? to) {
    final a = (from ?? '').trim().toLowerCase();
    final b = (to ?? '').trim().toLowerCase();
    for (final sizes in _knownSizes) {
      final x = sizes[a], y = sizes[b];
      if (x != null && y != null) return x / y;
    }
    return null;
  }

  /// Plain number for a text field, at most [places] decimals.
  static String trimNumber(double value, [int places = 5]) {
    final s = value.toStringAsFixed(places);
    return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
  }
}
