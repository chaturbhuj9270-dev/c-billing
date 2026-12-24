// Master / inner / subunit price for barcode labels. Read-only use of
// existing PackUnitConversion helpers. Feature: barcode-labels.
import '../../../../core/services/pack_unit_conversion.dart';

/// Which sell unit a barcode label is priced in.
enum BarcodeLabelPriceUnit { subunit, inner, master }

/// One chip on the barcode view: the real unit name plus its label price.
class BarcodeLabelUnitChoice {
  final BarcodeLabelPriceUnit kind;
  final String unitName;
  final double price;

  const BarcodeLabelUnitChoice({
    required this.kind,
    required this.unitName,
    required this.price,
  });
}

/// Existing barcode selling price: selected batch sellingPrice when > 0,
/// else product.salesPrice. Batch sellingPrice is per base unit.
double barcodeLabelSubunitPrice({
  required double productSalesPrice,
  double? batchSellingPrice,
}) {
  if (batchSellingPrice != null && batchSellingPrice > 0) {
    return batchSellingPrice;
  }
  if (productSalesPrice > 0) return productSalesPrice;
  return batchSellingPrice ?? productSalesPrice;
}

String barcodeLabelBaseUnitName({String? unit, String? packUnit}) {
  final base = unit?.trim();
  if (base != null && base.isNotEmpty) return base;
  return PackUnitConversion.suggestedBaseUnitForPack(packUnit) ?? 'pcs';
}

bool barcodeLabelOffersUnitChoice({String? packUnit, int? unitsPerPack}) {
  return PackUnitConversion.hasPack(
    packUnit: packUnit,
    unitsPerPack: unitsPerPack,
  );
}

/// Units the label can be priced in. Empty when the product has no pack, so
/// the barcode view shows no selector and keeps today's single price.
List<BarcodeLabelUnitChoice> barcodeLabelUnitChoices({
  String? packUnit,
  int? unitsPerPack,
  double? packSalesPrice,
  String? baseUnit,
  String? innerUnit,
  int? innerUnitsPerPack,
  double? baseQtyPerInner,
  double? innerSalesPrice,
  required double subunitPrice,
}) {
  if (!barcodeLabelOffersUnitChoice(
    packUnit: packUnit,
    unitsPerPack: unitsPerPack,
  )) {
    return const [];
  }

  final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
  final choices = <BarcodeLabelUnitChoice>[
    BarcodeLabelUnitChoice(
      kind: BarcodeLabelPriceUnit.subunit,
      unitName: barcodeLabelBaseUnitName(unit: baseUnit, packUnit: packUnit),
      price: subunitPrice,
    ),
  ];

  if (PackUnitConversion.hasNestedPack(
    innerUnit: innerUnit,
    innerUnitsPerPack: innerUnitsPerPack,
    baseQtyPerInner: baseQtyPerInner,
  )) {
    choices.add(
      BarcodeLabelUnitChoice(
        kind: BarcodeLabelPriceUnit.inner,
        unitName: innerUnit!.trim(),
        price: innerSalesPrice != null && innerSalesPrice > 0
            ? innerSalesPrice
            : PackUnitConversion.displayInnerSellPrice(
                baseSalesPrice: subunitPrice,
                baseQtyPerInner: baseQtyPerInner!,
              ),
      ),
    );
  }

  choices.add(
    BarcodeLabelUnitChoice(
      kind: BarcodeLabelPriceUnit.master,
      unitName: packUnit!.trim(),
      price: PackUnitConversion.displaySellPrice(
        baseSalesPrice: subunitPrice,
        packSalesPrice: packSalesPrice,
        sellingAsPack: true,
        unitsPerPack: n,
      ),
    ),
  );
  return choices;
}

/// Default is subunit so existing labels keep the same price amount until
/// the user picks master (or inner).
BarcodeLabelPriceUnit barcodeLabelDefaultUnit() =>
    BarcodeLabelPriceUnit.subunit;

BarcodeLabelUnitChoice barcodeLabelResolvedChoice({
  required List<BarcodeLabelUnitChoice> choices,
  required BarcodeLabelPriceUnit selected,
  required double subunitPrice,
  String? baseUnit,
  String? packUnit,
}) {
  if (choices.isEmpty) {
    return BarcodeLabelUnitChoice(
      kind: BarcodeLabelPriceUnit.subunit,
      unitName: barcodeLabelBaseUnitName(unit: baseUnit, packUnit: packUnit),
      price: subunitPrice,
    );
  }
  for (final choice in choices) {
    if (choice.kind == selected) return choice;
  }
  return choices.firstWhere(
    (c) => c.kind == BarcodeLabelPriceUnit.subunit,
    orElse: () => choices.first,
  );
}

/// MRP is a per-base catalog value. Show it only on the subunit / no-pack
/// label, matching today's includePrice / MRP rules.
bool barcodeLabelIncludeMrp({
  required bool hasPack,
  required BarcodeLabelPriceUnit selected,
}) {
  if (!hasPack) return true;
  return selected == BarcodeLabelPriceUnit.subunit;
}

/// Unit name appended on the sticker. Null when the product has no pack so
/// the printed price stays `Rs. <amount>`.
String? barcodeLabelPriceUnitName({
  required bool hasPack,
  required BarcodeLabelUnitChoice resolved,
}) {
  if (!hasPack) return null;
  final name = resolved.unitName.trim();
  return name.isEmpty ? null : name;
}
