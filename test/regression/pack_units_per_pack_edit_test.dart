import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pack units-per-pack edit safety', () {
    test('empty / 1 unitsPerPack does not count as buyingAsPack for totals', () {
      final empty = PurchaseLineTotal.resolve(
        enteredQty: 2,
        enteredUnitPrice: 40,
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: 1,
      );
      expect(empty.buyingAsPack, isFalse);
      expect(empty.baseQty, 2);
      expect(empty.exclusiveLineTotal, 80);
    });

    test('valid Ltr-per-Box still converts pack qty to base', () {
      final basis = PurchaseLineTotal.resolve(
        enteredQty: 2,
        enteredUnitPrice: 40,
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: 50,
      );
      expect(basis.buyingAsPack, isTrue);
      expect(basis.baseQty, 100);
      expect(basis.exclusiveLineTotal, 4000);
    });

    test('hasPack requires unitsPerPack > 1 so empty field is not a pack yet', () {
      expect(
        PackUnitConversion.hasPack(packUnit: 'Box', unitsPerPack: 1),
        isFalse,
      );
      expect(
        PackUnitConversion.hasPack(packUnit: 'Box', unitsPerPack: 50),
        isTrue,
      );
    });
  });

  group('Bill print / report unit column', () {
    test('displayUnitLabel prefers sellUnit (Box over Ltr)', () {
      const item = PrintBillItem(
        name: 'Oil',
        quantity: 50,
        rate: 40,
        amount: 2000,
        unit: 'Ltr',
        sellUnit: 'Box',
        unitsPerPack: 50,
      );
      expect(item.displayUnitLabel, 'Box');
      expect(item.displayQuantity, '1');
      expect(item.displayRate, 2000);
    });

    test('loose sell keeps base unit label and qty', () {
      const item = PrintBillItem(
        name: 'Oil',
        quantity: 2.5,
        rate: 40,
        amount: 100,
        unit: 'Ltr',
        sellUnit: 'Ltr',
        unitsPerPack: 50,
      );
      expect(item.displayUnitLabel, 'Ltr');
      expect(item.displayQuantity, '2.50');
      expect(item.displayRate, 40);
    });
  });
}
