/// Educational unit families for Purchase Settings (UX only — not hard locks).
///
/// Shopkeepers see suggested hierarchies when enabling / adding units.
/// Free custom names always remain allowed.
enum UnitFamilyKind {
  mass,
  volume,
  length,
  count,
  pack,
  other,
}

class UnitFamily {
  UnitFamily._();

  /// Display order in settings.
  static const List<UnitFamilyKind> orderedKinds = [
    UnitFamilyKind.mass,
    UnitFamilyKind.volume,
    UnitFamilyKind.length,
    UnitFamilyKind.count,
    UnitFamilyKind.pack,
    UnitFamilyKind.other,
  ];

  /// Suggested hierarchy examples (educational only).
  static const Map<UnitFamilyKind, List<String>> hierarchyExamples = {
    UnitFamilyKind.mass: ['Kg', 'Gram', 'mg'],
    UnitFamilyKind.volume: ['Liter', 'ml'],
    UnitFamilyKind.length: ['Meter', 'ft', 'inches', 'cm'],
    UnitFamilyKind.count: ['Item', 'Pcs', 'Qty', 'Tablet'],
    UnitFamilyKind.pack: ['Strip', 'Bag', 'Box', 'Dozen', 'Carton', 'Jar'],
    UnitFamilyKind.other: [],
  };

  static String hierarchyArrowText(UnitFamilyKind kind) {
    final parts = hierarchyExamples[kind];
    if (parts == null || parts.isEmpty) return '';
    return parts.join(' → ');
  }

  static UnitFamilyKind classify(String name, {bool isPackContainer = false}) {
    if (isPackContainer) return UnitFamilyKind.pack;
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return UnitFamilyKind.other;

    if (_massAliases.contains(n)) return UnitFamilyKind.mass;
    if (_volumeAliases.contains(n)) return UnitFamilyKind.volume;
    if (_lengthAliases.contains(n)) return UnitFamilyKind.length;
    if (_packAliases.contains(n)) return UnitFamilyKind.pack;
    if (_countAliases.contains(n)) return UnitFamilyKind.count;
    return UnitFamilyKind.other;
  }

  /// Groups [names] by family. Pack-flagged names go under pack even if the
  /// name alone would classify as count (e.g. custom "Bottle" marked pack).
  ///
  /// Kept for catalog education / tests. Purchase Settings primary UX uses
  /// [splitMasterAndSubunits] (Master vs Subunit) instead of six families.
  static Map<UnitFamilyKind, List<String>> groupNames(
    Iterable<String> names, {
    bool Function(String name)? isPackContainer,
  }) {
    final out = <UnitFamilyKind, List<String>>{
      for (final k in UnitFamilyKind.values) k: <String>[],
    };
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final pack = isPackContainer?.call(name) ?? false;
      final kind = classify(name, isPackContainer: pack);
      final list = out[kind]!;
      if (!list.any((e) => e.toLowerCase() == name.toLowerCase())) {
        list.add(name);
      }
    }
    return out;
  }

  /// True when [name] should appear under Master units in settings:
  /// pack-container flag, or pack-family alias (Strip/Box/Carton…).
  static bool looksLikeMaster(
    String name, {
    required bool Function(String name) isPackContainer,
  }) {
    final t = name.trim();
    if (t.isEmpty) return false;
    if (isPackContainer(t)) return true;
    return classify(t) == UnitFamilyKind.pack;
  }

  /// Purchase Settings primary grouping: Master (pack) vs Subunit (stock).
  /// Preserves first-seen casing; no duplicates (case-insensitive).
  static ({List<String> masters, List<String> subunits}) splitMasterAndSubunits(
    Iterable<String> names, {
    required bool Function(String name) isPackContainer,
  }) {
    final masters = <String>[];
    final subunits = <String>[];
    void addUnique(List<String> list, String name) {
      if (!list.any((e) => e.toLowerCase() == name.toLowerCase())) {
        list.add(name);
      }
    }

    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      if (looksLikeMaster(name, isPackContainer: isPackContainer)) {
        addUnique(masters, name);
      } else {
        addUnique(subunits, name);
      }
    }
    return (masters: masters, subunits: subunits);
  }

  static const Set<String> _massAliases = {
    'kg',
    'kilogram',
    'kilograms',
    'gram',
    'grams',
    'gm',
    'g',
    'mg',
    'milligram',
    'milligrams',
  };

  static const Set<String> _volumeAliases = {
    'ltr',
    'liter',
    'litre',
    'liters',
    'litres',
    'l',
    'ml',
    'milliliter',
    'millilitre',
    'milliliters',
    'millilitres',
  };

  static const Set<String> _lengthAliases = {
    'meter',
    'metre',
    'meters',
    'metres',
    'm',
    'feet',
    'foot',
    'ft',
    'inch',
    'inches',
    'in',
    'cm',
    'centimeter',
    'centimetre',
    'centimeters',
    'centimetres',
  };

  static const Set<String> _countAliases = {
    'item',
    'items',
    'qty',
    'quantity',
    'pcs',
    'pc',
    'piece',
    'pieces',
    'tablet',
    'tablets',
    'nos',
    'no',
  };

  static const Set<String> _packAliases = {
    'strip',
    'strips',
    'bag',
    'bags',
    'box',
    'boxes',
    'dozen',
    'dozens',
    'carton',
    'cartons',
    'jar',
    'jars',
    'case',
    'cases',
    'packet',
    'packets',
    'pack',
    'packs',
  };
}
