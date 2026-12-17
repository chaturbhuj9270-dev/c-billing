import 'package:c_billing/core/services/unit_family.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UnitFamily educational groupings', () {
    test('classifies mass / volume / length hierarchies', () {
      expect(UnitFamily.classify('Kg'), UnitFamilyKind.mass);
      expect(UnitFamily.classify('Grams'), UnitFamilyKind.mass);
      expect(UnitFamily.classify('mg'), UnitFamilyKind.mass);
      expect(UnitFamily.classify('Ltr'), UnitFamilyKind.volume);
      expect(UnitFamily.classify('ml'), UnitFamilyKind.volume);
      expect(UnitFamily.classify('Meter'), UnitFamilyKind.length);
      expect(UnitFamily.classify('Feet'), UnitFamilyKind.length);
      expect(UnitFamily.classify('inches'), UnitFamilyKind.length);
      expect(UnitFamily.classify('cm'), UnitFamilyKind.length);
    });

    test('pack flag wins over name-based count classification', () {
      expect(UnitFamily.classify('Bottle'), UnitFamilyKind.other);
      expect(
        UnitFamily.classify('Bottle', isPackContainer: true),
        UnitFamilyKind.pack,
      );
      expect(UnitFamily.classify('Box'), UnitFamilyKind.pack);
      expect(UnitFamily.classify('Carton'), UnitFamilyKind.pack);
      expect(UnitFamily.classify('Jar'), UnitFamilyKind.pack);
    });

    test('hierarchy examples match shopkeeper education copy', () {
      expect(
        UnitFamily.hierarchyArrowText(UnitFamilyKind.mass),
        'Kg → Gram → mg',
      );
      expect(
        UnitFamily.hierarchyArrowText(UnitFamilyKind.volume),
        'Liter → ml',
      );
      expect(
        UnitFamily.hierarchyArrowText(UnitFamilyKind.length),
        'Meter → ft → inches → cm',
      );
    });

    test('groupNames puts catalog chips into families without duplicates', () {
      final grouped = UnitFamily.groupNames(
        ['Kg', 'kg', 'Ltr', 'Box', 'Item', 'Yard'],
        isPackContainer: (n) => n.toLowerCase() == 'box',
      );
      expect(grouped[UnitFamilyKind.mass], ['Kg']);
      expect(grouped[UnitFamilyKind.volume], ['Ltr']);
      expect(grouped[UnitFamilyKind.pack], ['Box']);
      expect(grouped[UnitFamilyKind.count], ['Item']);
      expect(grouped[UnitFamilyKind.other], ['Yard']);
    });

    test('settings must not treat builtInUnits list as the only chip source', () {
      // Educational groupNames still classifies free custom names; Purchase
      // Settings primary UX uses splitMasterAndSubunits (Master vs Subunit).
      final customOnly = UnitFamily.groupNames(
        ['Carton', 'Jar', 'MyUnit'],
        isPackContainer: (n) {
          final l = n.toLowerCase();
          return l == 'carton' || l == 'jar';
        },
      );
      expect(customOnly[UnitFamilyKind.pack], ['Carton', 'Jar']);
      expect(customOnly[UnitFamilyKind.other], ['MyUnit']);
      expect(customOnly[UnitFamilyKind.mass], isEmpty);

      final roles = UnitFamily.splitMasterAndSubunits(
        ['Carton', 'Jar', 'MyUnit'],
        isPackContainer: (n) {
          final l = n.toLowerCase();
          return l == 'carton' || l == 'jar';
        },
      );
      expect(roles.masters, ['Carton', 'Jar']);
      expect(roles.subunits, ['MyUnit']);
    });
  });
}
