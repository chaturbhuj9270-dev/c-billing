import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/report_column_settings_sync.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_column_catalog.dart';
import 'package:c_billing/core/printing/bill_print_custom_columns.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';
import 'package:c_billing/core/services/product_settings_service.dart';

void main() {
  group('BillReportColumnCatalog minimal defaults', () {
    test('core defaults exclude company and pharmacy niche columns', () {
      final ids = BillReportColumnCatalog.coreDefaults
          .map((e) => e['id'] as String)
          .toSet();
      expect(ids.contains('company'), isFalse);
      expect(ids.contains('batch_no'), isFalse);
      expect(ids.contains('expiry'), isFalse);
      expect(ids.contains('mrp'), isFalse);
      expect(
        ids,
        containsAll([
          'sr_no',
          'product_name',
          'quantity',
          'hsn_code',
          'unit',
          'rate',
          'discount',
          'tax',
          'amount',
        ]),
      );
    });

    test('default visible set fits the 6-column cap', () {
      final visible = BillReportColumnCatalog.coreDefaults
          .where((c) => c['isVisible'] == true)
          .map((c) => c['id'] as String)
          .toList();
      expect(visible, [
        'sr_no',
        'product_name',
        'quantity',
        'rate',
        'tax',
        'amount',
      ]);
      expect(visible.length, BillPrintCustomColumns.maxVisibleColumns);
    });

    test('product_name and quantity are locked always-on', () {
      expect(
        BillReportColumnCatalog.isLockedAlwaysOn('product_name'),
        isTrue,
      );
      expect(BillReportColumnCatalog.isLockedAlwaysOn('quantity'), isTrue);
      expect(BillReportColumnCatalog.isLockedAlwaysOn('rate'), isFalse);
    });

    test('pharmacy columns only in pharmacy merge defaults', () {
      final general = BillReportColumnCatalog.defaultsForMerge(
        includePharmacy: false,
      );
      final pharmacy = BillReportColumnCatalog.defaultsForMerge(
        includePharmacy: true,
      );
      expect(
        general.any((c) => c['id'] == 'batch_no'),
        isFalse,
      );
      expect(
        pharmacy.map((c) => c['id']).toList(),
        containsAll(['batch_no', 'expiry', 'mrp']),
      );
      // Pharmacy rows stay hidden by default (force-include at print time).
      for (final id in ['batch_no', 'expiry', 'mrp']) {
        final col = pharmacy.firstWhere((c) => c['id'] == id);
        expect(col['isVisible'], isFalse);
      }
    });

    test('ensurePharmacyColumns appends missing ids only once', () {
      final base = BillReportColumnCatalog.coreDefaults
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final once = BillReportColumnCatalog.ensurePharmacyColumns(base);
      final twice = BillReportColumnCatalog.ensurePharmacyColumns(once);
      expect(
        once.where((c) => c['id'] == 'batch_no').length,
        1,
      );
      expect(twice.length, once.length);
    });
  });

  group('BillReportColumnCatalog reorder + order persistence', () {
    test('moveForReorderItem moves item for onReorderItem indices', () {
      final ids = ['a', 'b', 'c', 'd'];
      // Move index 0 -> insert at 2 (after adjustment semantics).
      expect(
        BillReportColumnCatalog.moveForReorderItem(
          ids,
          oldIndex: 0,
          newIndex: 2,
        ),
        ['b', 'c', 'a', 'd'],
      );
      expect(
        BillReportColumnCatalog.moveForReorderItem(
          ids,
          oldIndex: 3,
          newIndex: 1,
        ),
        ['a', 'd', 'b', 'c'],
      );
    });

    test('selectedFirstDisplayOrder puts visible before hidden', () {
      final items = [
        (id: 'a', vis: true),
        (id: 'b', vis: false),
        (id: 'c', vis: true),
        (id: 'd', vis: false),
        (id: 'e', vis: true),
      ];
      final display = BillReportColumnCatalog.selectedFirstDisplayOrder(
        items,
        (c) => c.vis,
      );
      expect(display.map((e) => e.id).toList(), ['a', 'c', 'e', 'b', 'd']);
    });

    test('persistAfterDisplayReorder updates visible print order', () {
      // Persisted interleaved; display = [a,c,e,b,d]. Move e before c.
      final items = [
        (id: 'a', vis: true),
        (id: 'b', vis: false),
        (id: 'c', vis: true),
        (id: 'd', vis: false),
        (id: 'e', vis: true),
      ];
      final next = BillReportColumnCatalog.persistAfterDisplayReorder(
        items,
        isVisible: (c) => c.vis,
        displayOldIndex: 2, // e
        displayNewIndex: 1, // before c
      );
      expect(next.map((e) => e.id).toList(), ['a', 'e', 'c', 'b', 'd']);
      expect(
        next.where((c) => c.vis).map((e) => e.id).toList(),
        ['a', 'e', 'c'],
        reason: 'print visible order follows remapped relative order',
      );
    });

    test('persistAfterDisplayReorder does not toggle visibility on cross-boundary',
        () {
      final items = [
        (id: 'a', vis: true),
        (id: 'b', vis: true),
        (id: 'h', vis: false),
      ];
      // Display [a,b,h]; drag h to index 1 (between visibles).
      final next = BillReportColumnCatalog.persistAfterDisplayReorder(
        items,
        isVisible: (c) => c.vis,
        displayOldIndex: 2,
        displayNewIndex: 1,
      );
      expect(next.where((c) => c.vis).map((e) => e.id).toList(), ['a', 'b']);
      expect(next.where((c) => !c.vis).map((e) => e.id).toList(), ['h']);
      expect(next.first.vis, isTrue);
      expect(next.last.vis, isFalse);
    });

    test('applySavedColumnOrder keeps user sequence after merge', () {
      final defaults = BillReportColumnCatalog.coreDefaults;
      final saved = [
        {
          'id': 'amount',
          'name': 'Amount',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'quantity',
          'name': 'Quantity',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'custom_color',
          'name': 'Color',
          'isDefault': false,
          'isVisible': true,
        },
      ];

      final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
        defaults: defaults,
        saved: saved,
      );
      final ordered = ReportColumnSettingsSync.applySavedColumnOrder(
        merged: merged,
        saved: saved,
      );

      expect(ordered.map((e) => e['id']).toList(), [
        'amount',
        'product_name',
        'quantity',
        'custom_color',
        // New core defaults not in saved appear after known order:
        'sr_no',
        'hsn_code',
        'unit',
        'rate',
        'discount',
        'tax',
      ]);
    });

    test('legacy company column survives merge when already saved', () {
      final saved = [
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'company',
          'name': 'Company',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'quantity',
          'name': 'Quantity',
          'isDefault': true,
          'isVisible': true,
        },
      ];
      final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
        defaults: BillReportColumnCatalog.coreDefaults,
        saved: saved,
      );
      final ordered = ReportColumnSettingsSync.applySavedColumnOrder(
        merged: merged,
        saved: saved,
      );
      expect(ordered.map((e) => e['id']), contains('company'));
      expect(
        ordered.indexWhere((e) => e['id'] == 'company'),
        lessThan(ordered.indexWhere((e) => e['id'] == 'quantity')),
      );
    });
  });

  group('cap + custom sync still hold with minimal catalog', () {
    test('canEnable still blocks a 7th with locked always-on columns', () {
      final columns = [
        for (final c in BillReportColumnCatalog.coreDefaults)
          (
            id: c['id'] as String,
            isVisible: c['isVisible'] as bool,
          ),
        (id: 'custom_color', isVisible: false),
      ];
      expect(BillPrintCustomColumns.visibleCount(columns), 6);
      expect(
        BillPrintCustomColumns.canEnable(columns, 'custom_color'),
        isFalse,
      );
      expect(
        BillPrintCustomColumns.canEnable(columns, 'discount'),
        isFalse,
      );
    });

    test('custom_* missingReportColumns still appends from product settings', () {
      final existing = BillReportColumnCatalog.coreDefaults
          .map((e) => e['id'] as String)
          .toList();
      final missing = BillReportCustomFields.missingReportColumns(
        existingIds: existing,
        activeCustomColumns: [
          CustomColumn(
            id: 'brand',
            name: 'Brand',
            type: CustomColumnType.text,
          ),
        ],
      );
      expect(missing.single.id, 'custom_brand');
      expect(missing.single.name, 'Brand');
    });

    test('forced pharmacy ids append when absent from settings list', () {
      const columns = [
        (id: 'product_name', name: 'Product Name', isVisible: true),
        (id: 'rate', name: 'Rate', isVisible: true),
      ];
      final table = BillPrintCustomColumns.visibleInvoiceTableColumns(
        columns,
        forceIncludeIds: const ['batch_no', 'expiry'],
        forceIncludeNames: const {
          'batch_no': 'Batch No',
          'expiry': 'Expiry',
        },
      );
      expect(table.map((c) => c.id).toList(), [
        'product_name',
        'rate',
        'batch_no',
        'expiry',
      ]);
      expect(table[2].name, 'Batch No');
    });
  });
}
