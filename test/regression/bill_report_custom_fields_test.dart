import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

void main() {
  group('BillReportCustomFields', () {
    test('column ids use custom_ prefix like purchase/stock reports', () {
      expect(BillReportCustomFields.columnIdFor('batch_lot'), 'custom_batch_lot');
      expect(BillReportCustomFields.isCustomColumnId('custom_batch_lot'), isTrue);
      expect(BillReportCustomFields.isCustomColumnId('product_name'), isFalse);
      expect(
        BillReportCustomFields.customFieldIdFrom('custom_batch_lot'),
        'batch_lot',
      );
    });

    test('missingReportColumns adds only new active custom fields', () {
      final active = [
        CustomColumn(id: 'color', name: 'Color', type: CustomColumnType.text),
        CustomColumn(id: 'size', name: 'Size', type: CustomColumnType.dropdown),
      ];
      final missing = BillReportCustomFields.missingReportColumns(
        existingIds: ['sr_no', 'product_name', 'custom_color'],
        activeCustomColumns: active,
      );
      expect(missing.map((e) => e.id).toList(), ['custom_size']);
      expect(missing.single.name, 'Size');
    });

    test('formatValue matches purchase-report style for types', () {
      expect(
        BillReportCustomFields.formatValue('true', CustomColumnType.boolean),
        'Yes',
      );
      expect(
        BillReportCustomFields.formatValue(false, CustomColumnType.boolean),
        'No',
      );
      expect(
        BillReportCustomFields.formatValue('12.5', CustomColumnType.decimal),
        '12.50',
      );
      expect(
        BillReportCustomFields.formatValue(
          '2026-03-15',
          CustomColumnType.date,
        ),
        '15 Mar 2026',
      );
      expect(
        BillReportCustomFields.formatValue(
          'a very long custom value here',
          CustomColumnType.text,
        ),
        'a very long cus...',
      );
    });

    test('resolveCell reads product customFields by custom id', () {
      final defs = [
        CustomColumn(
          id: 'warranty',
          name: 'Warranty',
          type: CustomColumnType.text,
        ),
        CustomColumn(
          id: 'fragile',
          name: 'Fragile',
          type: CustomColumnType.boolean,
        ),
      ];
      final fields = <String, dynamic>{
        'warranty': '12 months',
        'fragile': 'true',
      };

      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'custom_warranty',
          productCustomFields: fields,
          definitions: defs,
        ),
        '12 months',
      );
      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'custom_fragile',
          productCustomFields: fields,
          definitions: defs,
        ),
        'Yes',
      );
      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'custom_missing',
          productCustomFields: fields,
          definitions: defs,
        ),
        '-',
      );
      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'amount',
          productCustomFields: fields,
          definitions: defs,
        ),
        '-',
      );
    });
  });
}
