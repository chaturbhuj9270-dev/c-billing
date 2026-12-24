import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';

/// One sellable level between the master unit and the stock unit.
/// [factor] = stock (smallest) units inside one [unit].
class UnitLevel {
  final String unit;
  final int factor;

  /// Sale price set for one [unit]; null = smallest-unit price × [factor].
  final double? salesPrice;

  const UnitLevel(this.unit, this.factor, [this.salesPrice]);
}

/// Pack values the billing formulas should use for the chosen sell unit.
class SalePack {
  final String? packUnit;
  final int unitsPerPack;
  final double? packSalesPrice;

  const SalePack(this.packUnit, this.unitsPerPack, this.packSalesPrice);
}

/// Product fields for a unit chain (Bunch → Box → Bottle → ml).
///
/// Only the smallest unit is stock. [unitsPerPack] stays the full
/// smallest-unit count of one master, so FIFO, stock, tax and ledger maths are
/// the same as for a single-level pack.
class UnitChainFields {
  final String stockUnit;
  final int unitsPerPack;
  final String? innerUnit;
  final int? innerUnitsPerPack;
  final double? baseQtyPerInner;

  /// Levels below [innerUnit], stored in the product's `uomConversionsJson`.
  /// [innerUnit] has a row here too when it has its own sale price.
  final List<ProductUomConversion> levels;

  const UnitChainFields({
    required this.stockUnit,
    required this.unitsPerPack,
    this.innerUnit,
    this.innerUnitsPerPack,
    this.baseQtyPerInner,
    this.levels = const [],
  });

  /// Every level a product can be sold in below the master, inner unit first.
  List<ProductUomConversion> get allLevels => [
        if (innerUnit != null &&
            !levels.any((l) => UnitChain._same(l.unit, innerUnit)))
          ProductUomConversion(
            unit: innerUnit!,
            factorToStock: baseQtyPerInner!,
            isLevel: true,
          ),
        ...levels,
      ];
}

/// Pack fields to write on a product after a purchase.
typedef MergedPackFields = ({
  String? innerUnit,
  int? innerUnitsPerPack,
  double? baseQtyPerInner,
  String? defaultPurchaseUnit,
  String? defaultSalesUnit,
  String? uomConversionsJson,
});

/// Pure rules for nested units. No I/O, no stock or ledger writes.
class UnitChain {
  UnitChain._();

  /// Units below the master (unit, subunit, child unit).
  static const int maxChildren = 3;
  static const int _maxTotal = 999999999;

  /// Mid-unit names saved by the older "bottles in a box" switch.
  static const Set<String> _bottleNames = {'bottle', 'बोतल', 'बाटली'};

  static bool _same(String? a, String? b) =>
      (a ?? '').trim().toLowerCase() == (b ?? '').trim().toLowerCase();

  static double? _price(double? value) =>
      value != null && value > 0 ? value : null;

  static bool hasDuplicates(String master, Iterable<String> children) {
    final names = [master, ...children].map((e) => e.trim().toLowerCase());
    return names.toSet().length != names.length;
  }

  /// Null until every level has a whole quantity of 2 or more.
  static UnitChainFields? resolve(List<UnitChainStep> children) {
    if (children.isEmpty) return null;
    final factors = List<int>.filled(children.length, 1);
    var total = 1;
    for (var i = children.length - 1; i >= 0; i--) {
      final qty = children[i].qty;
      if (qty == null || qty < 2 || children[i].unit.trim().isEmpty) {
        return null;
      }
      factors[i] = total;
      total *= qty;
      if (total > _maxTotal) return null;
    }
    final nested = children.length > 1;
    return UnitChainFields(
      stockUnit: children.last.unit.trim(),
      unitsPerPack: total,
      innerUnit: nested ? children.first.unit.trim() : null,
      innerUnitsPerPack: nested ? children.first.qty : null,
      baseQtyPerInner: nested ? factors.first.toDouble() : null,
      levels: [
        for (var i = 0; i < children.length - 1; i++)
          if (i > 0 || _price(children[i].salesPrice) != null)
            ProductUomConversion(
              unit: children[i].unit.trim(),
              factorToStock: factors[i].toDouble(),
              salesPrice: _price(children[i].salesPrice),
              isLevel: true,
            ),
      ],
    );
  }

  /// "1 Bunch = 10 Box = 120 Bottle = 12000 ml"; just the names until complete.
  static String hint(String master, List<UnitChainStep> children) {
    if (resolve(children) == null) {
      return [master, for (final c in children) c.unit].join(' → ');
    }
    var running = 1;
    return [
      '1 $master',
      for (final c in children) '${running *= c.qty!} ${c.unit}',
    ].join(' = ');
  }

  /// Levels between master and stock unit, biggest first.
  static List<UnitLevel> midLevels({
    required String? stockUnit,
    required String? packUnit,
    required int unitsPerPack,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    String? uomConversionsJson,
  }) {
    if (!PackUnitConversion.hasPack(
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
    )) {
      return const [];
    }
    final out = <UnitLevel>[];
    final rows = [
      for (final c in ProductUomConversion.decode(uomConversionsJson))
        if (c.isLevel) c,
    ];
    double? priceOf(String unit) {
      for (final c in rows) {
        if (_same(c.unit, unit)) return _price(c.salesPrice);
      }
      return null;
    }

    void add(String unit, double factor) {
      final whole = factor.round();
      if (whole < 2 || (factor - whole).abs() > 1e-6) return;
      if (_same(unit, packUnit) || _same(unit, stockUnit)) return;
      if (out.any((l) => _same(l.unit, unit))) return;
      out.add(UnitLevel(unit.trim(), whole, priceOf(unit)));
    }

    if (PackUnitConversion.hasNestedPack(
      innerUnit: innerUnit,
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
    )) {
      add(innerUnit!, baseQtyPerInner!);
    }
    for (final c in rows) {
      add(c.unit, c.factorToStock);
    }
    return out;
  }

  static UnitLevel? levelFor(List<UnitLevel> mids, String? unit) {
    for (final l in mids) {
      if (_same(l.unit, unit)) return l;
    }
    return null;
  }

  /// A mid level is sold as its own small pack (1 Bottle = 100 ml) at its own
  /// price, or the loose price × its size when none is set; master and stock unit keep the product's values.
  static SalePack salePack({
    required String? sellUnit,
    required List<UnitLevel> mids,
    required String? packUnit,
    required int unitsPerPack,
    double? packSalesPrice,
  }) {
    final mid = levelFor(mids, sellUnit);
    return mid == null
        ? SalePack(packUnit, unitsPerPack, packSalesPrice)
        : SalePack(mid.unit, mid.factor, mid.salesPrice);
  }

  /// The chain saved on a product, or null when it has none (single-level pack
  /// or the older bottle switch, which keep their own form).
  static List<UnitChainStep>? fromProduct({
    required String? stockUnit,
    required String? packUnit,
    required int unitsPerPack,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    String? uomConversionsJson,
    List<UnitChainStep> catalogChildren = const [],
  }) {
    final base = stockUnit?.trim() ?? '';
    final mids = midLevels(
      stockUnit: stockUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
      uomConversionsJson: uomConversionsJson,
    );
    if (base.isEmpty || mids.isEmpty) return null;
    final names = [for (final m in mids) m.unit, base];
    final matchesCatalog = names.length == catalogChildren.length &&
        List.generate(
          names.length,
          (i) => _same(names[i], catalogChildren[i].unit),
        ).every((ok) => ok);
    if (mids.length == 1 &&
        !matchesCatalog &&
        _bottleNames.contains(mids.first.unit.toLowerCase())) {
      return null;
    }
    final steps = <UnitChainStep>[];
    var outer = unitsPerPack;
    for (final level in [...mids, UnitLevel(base, 1)]) {
      if (outer % level.factor != 0 || outer ~/ level.factor < 2) return null;
      steps.add(
        UnitChainStep(
          unit: level.unit,
          qty: outer ~/ level.factor,
          salesPrice: level.salesPrice,
        ),
      );
      outer = level.factor;
    }
    return steps;
  }

  /// Pack fields after a purchase. A purchase only states the pack, so other
  /// conversions and default units are kept while they still make sense.
  ///
  /// [levels] null = the form did not know about nested levels (edit purchase):
  /// keep the saved ones when they still divide the new pack size.
  /// [levelSalesPrices] then replaces their sale prices (null = no own price).
  static MergedPackFields mergeAfterPurchase({
    required String? oldStockUnit,
    required String? oldPackUnit,
    required String? oldInnerUnit,
    required double? oldBaseQtyPerInner,
    required String? oldDefaultPurchaseUnit,
    required String? oldDefaultSalesUnit,
    required String? oldUomConversionsJson,
    required String? stockUnit,
    required String? packUnit,
    required int unitsPerPack,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    List<ProductUomConversion>? levels,
    Map<String, double?> levelSalesPrices = const {},
    String? defaultSalesUnit,
  }) {
    final sameStock = _same(oldStockUnit, stockUnit);
    final old = sameStock
        ? ProductUomConversion.decode(oldUomConversionsJson)
        : const <ProductUomConversion>[];
    var inner = innerUnit;
    var innerCount = innerUnitsPerPack;
    var innerQty = baseQtyPerInner;
    var chain = levels ?? const <ProductUomConversion>[];
    if (levels == null && sameStock && _same(oldPackUnit, packUnit)) {
      final f = oldBaseQtyPerInner ?? 0;
      final count = f > 0 ? unitsPerPack / f : 0.0;
      if ((oldInnerUnit ?? '').trim().isNotEmpty &&
          count >= 1 &&
          (count - count.round()).abs() < 1e-6) {
        inner = oldInnerUnit;
        innerQty = f;
        innerCount = count.round();
        chain = old.where((c) => c.isLevel).toList();
        if (levelSalesPrices.isNotEmpty) {
          final below = [
            for (final c in chain)
              if (!_same(c.unit, inner)) c,
          ];
          final innerPrice = _price(levelSalesPrices[inner!.trim()]);
          chain = [
            if (innerPrice != null)
              ProductUomConversion(
                unit: inner.trim(),
                factorToStock: f,
                salesPrice: innerPrice,
                isLevel: true,
              ),
            for (final c in below)
              ProductUomConversion(
                unit: c.unit,
                factorToStock: c.factorToStock,
                salesPrice: _price(levelSalesPrices[c.unit]),
                purchasePrice: c.purchasePrice,
                isLevel: true,
              ),
          ];
        }
      }
    }
    final rows = [
      for (final c in old)
        if (!c.isLevel &&
            !_same(c.unit, packUnit) &&
            !_same(c.unit, inner) &&
            !chain.any((l) => _same(l.unit, c.unit)))
          c,
      ...chain,
    ];
    String? keep(String? unit) {
      final known = [stockUnit, packUnit, inner, for (final r in rows) r.unit];
      if ((unit ?? '').trim().isEmpty) return null;
      return known.any((k) => _same(k, unit)) ? unit!.trim() : null;
    }

    return (
      innerUnit: inner,
      innerUnitsPerPack: innerCount,
      baseQtyPerInner: innerQty,
      defaultPurchaseUnit: keep(oldDefaultPurchaseUnit),
      defaultSalesUnit: keep(oldDefaultSalesUnit) ?? defaultSalesUnit,
      uomConversionsJson: ProductUomConversion.encode(rows),
    );
  }
}
