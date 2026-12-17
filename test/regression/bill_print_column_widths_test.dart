import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/printing/bill_print_column_widths.dart';

void main() {
  group('BillPrintColumnWidths', () {
    test('product_name is wider than numeric columns', () {
      expect(
        BillPrintColumnWidths.flexWeight('product_name'),
        greaterThan(BillPrintColumnWidths.flexWeight('quantity')),
      );
      expect(
        BillPrintColumnWidths.flexWeight('product_name'),
        greaterThan(BillPrintColumnWidths.flexWeight('rate')),
      );
      expect(
        BillPrintColumnWidths.flexWeight('product_name'),
        greaterThan(BillPrintColumnWidths.flexWeight('sr_no')),
      );
    });

    test('custom_* get medium flex between product and short numeric', () {
      final custom = BillPrintColumnWidths.flexWeight('custom_color');
      expect(custom, greaterThan(BillPrintColumnWidths.flexWeight('quantity')));
      expect(
        custom,
        lessThan(BillPrintColumnWidths.flexWeight('product_name')),
      );
    });

    test('normalizedFlexWeights sum to 1 for 1–6 columns', () {
      final sets = [
        ['product_name'],
        ['product_name', 'quantity'],
        ['sr_no', 'product_name', 'quantity', 'rate', 'tax', 'amount'],
        [
          'product_name',
          'quantity',
          'rate',
          'amount',
          'custom_color',
          'custom_serial',
        ],
      ];
      for (final ids in sets) {
        final norms = BillPrintColumnWidths.normalizedFlexWeights(ids);
        expect(norms.length, ids.length);
        final sum = norms.fold<double>(0, (a, b) => a + b);
        expect(sum, closeTo(1.0, 1e-9), reason: 'ids=$ids');
        expect(norms.every((w) => w > 0), isTrue);
      }
    });

    test('flexByIndex covers every visible column index', () {
      const ids = ['product_name', 'quantity', 'custom_x', 'amount'];
      final map = BillPrintColumnWidths.flexByIndex(ids);
      expect(map.keys.toList(), [0, 1, 2, 3]);
      expect(map[0], BillPrintColumnWidths.flexWeight('product_name'));
      expect(map[2], BillPrintColumnWidths.flexWeight('custom_x'));
    });

    test('empty column list yields empty normalized weights', () {
      expect(BillPrintColumnWidths.normalizedFlexWeights([]), isEmpty);
      expect(BillPrintColumnWidths.flexByIndex([]), isEmpty);
    });
  });
}
