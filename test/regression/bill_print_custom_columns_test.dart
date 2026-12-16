import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/printing/bill_print_custom_columns.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

void main() {
  group('BillPrintCustomColumns settings → invoice lines', () {
    final defs = [
      CustomColumn(id: 'color', name: 'Color', type: CustomColumnType.text),
      CustomColumn(
        id: 'serial',
        name: 'Serial Number',
        type: CustomColumnType.text,
      ),
      CustomColumn(
        id: 'imei',
        name: 'IMEI Number',
        type: CustomColumnType.text,
      ),
      CustomColumn(id: 'brand', name: 'Brand', type: CustomColumnType.text),
    ];

    const settings = [
      (id: 'rate', name: 'Rate', isVisible: true),
      (id: 'discount', name: 'Discount', isVisible: false),
      (id: 'tax', name: 'Tax', isVisible: true),
      (id: 'amount', name: 'Amount', isVisible: true),
      (id: 'custom_brand', name: 'Brand', isVisible: false),
      (id: 'custom_color', name: 'Color', isVisible: true),
      (id: 'custom_serial', name: 'Serial Number', isVisible: true),
      (id: 'custom_imei', name: 'IMEI Number', isVisible: true),
    ];

    test('visibleFromSettings keeps only enabled custom_* columns', () {
      final visible = BillPrintCustomColumns.visibleFromSettings(settings);
      expect(visible.map((e) => e.id).toList(), [
        'custom_color',
        'custom_serial',
        'custom_imei',
      ]);
      expect(
        visible.any((e) => e.id == 'custom_brand'),
        isFalse,
        reason: 'disabled Brand must not print',
      );
      expect(
        visible.any((e) => e.id == 'rate'),
        isFalse,
        reason: 'built-ins are handled by existing column toggles',
      );
    });

    test('detailLines render enabled fields with values under particulars', () {
      final visible = BillPrintCustomColumns.visibleFromSettings(settings);
      final lines = BillPrintCustomColumns.detailLines(
        visibleCustomColumns: visible,
        productCustomFields: {
          'color': 'Red',
          'serial': 'SN-998877',
          'imei': '123456789012345',
          'brand': 'HiddenBrand',
        },
        definitions: defs,
      );

      expect(lines, [
        'Color: Red',
        'Serial Number: SN-998877',
        'IMEI Number: 123456789012345',
      ]);
      expect(
        lines.any((l) => l.contains('Brand')),
        isFalse,
        reason: 'Brand toggle is OFF',
      );
    });

    test('detailLines show enabled blanks as - and ignore disabled columns', () {
      final visible = BillPrintCustomColumns.visibleFromSettings(settings);
      final lines = BillPrintCustomColumns.detailLines(
        visibleCustomColumns: visible,
        productCustomFields: {
          'color': 'Blue',
          'brand': 'ShouldNotShow',
        },
        definitions: defs,
      );
      expect(lines, [
        'Color: Blue',
        'Serial Number: -',
        'IMEI Number: -',
      ]);
      expect(
        lines.any((l) => l.contains('Brand')),
        isFalse,
      );
    });

    test('anyVisible is false when no custom_* toggles are on', () {
      expect(
        BillPrintCustomColumns.anyVisible(const [
          (id: 'rate', name: 'Rate', isVisible: true),
          (id: 'custom_color', name: 'Color', isVisible: false),
        ]),
        isFalse,
      );
    });

    test('invoice resolve keeps long serial/IMEI (not report 15-char clip)', () {
      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'custom_imei',
          productCustomFields: {'imei': '12345678901234567890'},
          definitions: defs,
          maxTextLength: 64,
        ),
        '12345678901234567890',
      );
      expect(
        BillReportCustomFields.resolveCell(
          columnId: 'custom_imei',
          productCustomFields: {'imei': '12345678901234567890'},
          definitions: defs,
        ),
        '123456789012345...',
      );
    });
  });

  group('BillPrintCustomColumns invoice table columns (built-in + custom)', () {
    test('visibleInvoiceTableColumns includes enabled customs as columns', () {
      const columns = [
        (id: 'sr_no', name: 'Sr No', isVisible: true),
        (id: 'product_name', name: 'Product Name', isVisible: true),
        (id: 'quantity', name: 'Quantity', isVisible: true),
        (id: 'rate', name: 'Rate', isVisible: true),
        (id: 'tax', name: 'Tax', isVisible: false),
        (id: 'amount', name: 'Amount', isVisible: true),
        (id: 'custom_color', name: 'Color', isVisible: true),
        (id: 'custom_brand', name: 'Brand', isVisible: false),
      ];

      final table = BillPrintCustomColumns.visibleInvoiceTableColumns(columns);
      expect(table.map((c) => c.id).toList(), [
        'sr_no',
        'product_name',
        'quantity',
        'rate',
        'amount',
        'custom_color',
      ]);
      expect(table.any((c) => c.id == 'custom_brand'), isFalse);
      expect(table.any((c) => c.id == 'tax'), isFalse);
    });

    test('forceIncludeIds keeps pharmacy columns even when toggle is off', () {
      const columns = [
        (id: 'product_name', name: 'Product Name', isVisible: true),
        (id: 'batch_no', name: 'Batch No', isVisible: false),
        (id: 'rate', name: 'Rate', isVisible: true),
      ];
      final table = BillPrintCustomColumns.visibleInvoiceTableColumns(
        columns,
        forceIncludeIds: const ['batch_no'],
      );
      expect(table.map((c) => c.id).toList(), [
        'product_name',
        'batch_no',
        'rate',
      ]);
    });

    test('tableCellValue resolves custom_* for invoice table cells', () {
      final defs = [
        CustomColumn(id: 'color', name: 'Color', type: CustomColumnType.text),
      ];
      expect(
        BillPrintCustomColumns.tableCellValue(
          columnId: 'custom_color',
          productCustomFields: {'color': 'Green'},
          definitions: defs,
        ),
        'Green',
      );
      expect(
        BillPrintCustomColumns.tableCellValue(
          columnId: 'custom_color',
          productCustomFields: const {},
          definitions: defs,
        ),
        '-',
      );
      expect(
        BillPrintCustomColumns.tableCellValue(
          columnId: 'rate',
          productCustomFields: const {},
          definitions: defs,
        ),
        '-',
      );
    });
  });

  group('BillPrintCustomColumns 6-column cap', () {
    test('maxVisibleColumns is 6', () {
      expect(BillPrintCustomColumns.maxVisibleColumns, 6);
    });

    test('canEnable blocks a 7th toggle across built-in + custom', () {
      const sixOn = [
        (id: 'sr_no', isVisible: true),
        (id: 'product_name', isVisible: true),
        (id: 'quantity', isVisible: true),
        (id: 'rate', isVisible: true),
        (id: 'tax', isVisible: true),
        (id: 'amount', isVisible: true),
        (id: 'custom_color', isVisible: false),
        (id: 'discount', isVisible: false),
      ];
      expect(BillPrintCustomColumns.visibleCount(sixOn), 6);
      expect(
        BillPrintCustomColumns.canEnable(sixOn, 'custom_color'),
        isFalse,
        reason: '7th enable must be blocked',
      );
      expect(
        BillPrintCustomColumns.canEnable(sixOn, 'discount'),
        isFalse,
      );
      // Already-on stays allowed (no-op / keep).
      expect(BillPrintCustomColumns.canEnable(sixOn, 'rate'), isTrue);
    });

    test('canEnable allows after turning one off', () {
      const fiveOn = [
        (id: 'sr_no', isVisible: true),
        (id: 'product_name', isVisible: true),
        (id: 'quantity', isVisible: true),
        (id: 'rate', isVisible: true),
        (id: 'tax', isVisible: true),
        (id: 'amount', isVisible: false),
        (id: 'custom_color', isVisible: false),
      ];
      expect(BillPrintCustomColumns.visibleCount(fiveOn), 5);
      expect(
        BillPrintCustomColumns.canEnable(fiveOn, 'custom_color'),
        isTrue,
      );
      expect(BillPrintCustomColumns.canEnable(fiveOn, 'amount'), isTrue);
    });
  });
}
