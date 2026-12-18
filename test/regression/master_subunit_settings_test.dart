import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/services/unit_family.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Master vs Subunit settings grouping', () {
    test('splitMasterAndSubunits puts packs under masters, stock under subunits',
        () {
      final split = UnitFamily.splitMasterAndSubunits(
        ['Kg', 'Strip', 'Tablet', 'Box', 'Item', 'Ltr', 'Yard', 'Stripe'],
        isPackContainer: (n) {
          final l = n.toLowerCase();
          return l == 'strip' || l == 'box';
        },
      );
      expect(split.masters, ['Strip', 'Box']);
      expect(split.subunits, ['Kg', 'Tablet', 'Item', 'Ltr', 'Yard', 'Stripe']);
    });

    test('pack-family aliases count as masters even without catalog flag', () {
      expect(
        UnitFamily.looksLikeMaster(
          'Carton',
          isPackContainer: (_) => false,
        ),
        isTrue,
      );
      expect(
        UnitFamily.looksLikeMaster(
          'Jar',
          isPackContainer: (_) => false,
        ),
        isTrue,
      );
      // User typo "Stripe" is not a pack alias — preserve as subunit until flagged.
      expect(
        UnitFamily.looksLikeMaster(
          'Stripe',
          isPackContainer: (_) => false,
        ),
        isFalse,
      );
    });

    test('custom pack flag wins so Bottle can be a master', () {
      final split = UnitFamily.splitMasterAndSubunits(
        ['Bottle', 'Tablet'],
        isPackContainer: (n) => n.toLowerCase() == 'bottle',
      );
      expect(split.masters, ['Bottle']);
      expect(split.subunits, ['Tablet']);
    });

    test('purchase copy uses Master / Subunit / auto price wording', () {
      expect(EnglishLocalization.masterUnitsTitle, 'Master units');
      expect(EnglishLocalization.subunitsTitle, 'Subunits');
      expect(EnglishLocalization.masterUnitPurchaseLabel, 'Master unit');
      expect(
        EnglishLocalization.subunitPurchaseLabel('Strip'),
        'Subunit (inside Strip)',
      );
      expect(
        EnglishLocalization.purchasePricePerPack('Strip'),
        'Purchase price / Strip',
      );
      expect(
        EnglishLocalization.purchasePricePerUnitAuto('Tablet'),
        'Purchase price / Tablet (auto)',
      );
      expect(
        EnglishLocalization.salePricePerPack('Strip'),
        'Sale price / Strip',
      );
      expect(
        EnglishLocalization.salePricePerUnitLoose('Tablet'),
        'Sale price / Tablet',
      );
    });
  });
}
