import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/utils/bill_line_batch_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillLineBatchKey', () {
    test('productIdOf strips _batch_ suffix from cart keys', () {
      expect(BillLineBatchKey.productIdOf('prod_batch_9'), 'prod');
      expect(BillLineBatchKey.productIdOf('local_12_batch_3'), 'local_12');
      expect(BillLineBatchKey.productIdOf('plainProduct'), 'plainProduct');
    });

    test('batchTokenOf returns token after separator', () {
      expect(BillLineBatchKey.batchTokenOf('prod_batch_9'), '9');
      expect(BillLineBatchKey.batchTokenOf('plainProduct'), isNull);
    });
  });

  group('Billing pack sale qty and price', () {
    test('1 Box display qty converts to N base units', () {
      const n = 10;
      final baseQty = PackUnitConversion.displayToBaseQty(
        displayQty: 1,
        sellUnit: 'Box',
        baseUnit: 'Item',
        packUnit: 'Box',
        unitsPerPack: n,
      );
      expect(baseQty, n);
    });

    test('1 Box with packSalesPrice P stores per-base P/N and line total P', () {
      const packPrice = 250.0;
      const n = 10;
      final perBase = PackUnitConversion.sellPricePerBaseUnit(
        baseSalesPrice: 25,
        packSalesPrice: packPrice,
        sellingAsPack: true,
        unitsPerPack: n,
      );
      expect(perBase, packPrice / n);

      final baseQty = PackUnitConversion.displayToBaseQty(
        displayQty: 1,
        sellUnit: 'Box',
        baseUnit: 'Item',
        packUnit: 'Box',
        unitsPerPack: n,
      );
      expect(perBase * baseQty, packPrice);
    });

    test('hasPack is true for configured pack without settings gate', () {
      expect(
        PackUnitConversion.hasPack(packUnit: 'Box', unitsPerPack: 10),
        isTrue,
      );
    });
  });
}
