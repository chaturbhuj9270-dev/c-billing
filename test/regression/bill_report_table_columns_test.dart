import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_table_columns.dart';

void main() {
  group('BillReportTableColumns', () {
    test('all enabled settings columns appear as PDF headers (built-in + custom)',
        () {
      const columns = [
        (id: 'sr_no', name: 'Sr No', isVisible: true),
        (id: 'product_name', name: 'Product Name', isVisible: true),
        (id: 'hsn_code', name: 'HSN Code', isVisible: true),
        (id: 'company', name: 'Company', isVisible: true),
        (id: 'quantity', name: 'Quantity', isVisible: true),
        (id: 'unit', name: 'Unit', isVisible: true),
        (id: 'rate', name: 'Rate', isVisible: true),
        (id: 'discount', name: 'Discount', isVisible: true),
        (id: 'tax', name: 'Tax', isVisible: true),
        (id: 'amount', name: 'Amount', isVisible: true),
        (id: 'custom_batch', name: 'Batch', isVisible: true),
        (id: 'custom_hidden', name: 'Hidden', isVisible: false),
      ];

      final itemColumns = BillReportTableColumns.visibleItemColumns(columns);
      expect(itemColumns.map((c) => c.id).toList(), [
        'product_name',
        'hsn_code',
        'company',
        'quantity',
        'unit',
        'rate',
        'discount',
        'tax',
        'amount',
        'custom_batch',
      ]);
      expect(itemColumns.any((c) => c.id == 'custom_hidden'), isFalse);
      expect(itemColumns.any((c) => c.id == 'sr_no'), isFalse);

      final headers = BillReportTableColumns.buildHeaders(
        itemColumns,
        headerFor: (id, name) {
          switch (id) {
            case 'product_name':
              return 'Product';
            case 'hsn_code':
              return 'HSN';
            default:
              return name;
          }
        },
      );

      expect(headers.first, 'Sr');
      expect(headers.contains('Bill No'), isTrue);
      expect(headers.contains('Date'), isTrue);
      expect(headers.contains('Customer'), isTrue);
      expect(headers.contains('Product'), isTrue);
      expect(headers.contains('HSN'), isTrue);
      expect(headers.contains('Company'), isTrue);
      expect(headers.contains('Unit'), isTrue);
      expect(headers.contains('Discount'), isTrue);
      expect(headers.contains('Batch'), isTrue);
      expect(headers.contains('Hidden'), isFalse);
      expect(headers.sublist(headers.length - 3), [
        'Bill Total',
        'Paid',
        'Pending',
      ]);

      expect(
        BillReportTableColumns.headersContainAllEnabled(
          columns,
          headers,
          headerFor: (id, name) {
            switch (id) {
              case 'product_name':
                return 'Product';
              case 'hsn_code':
                return 'HSN';
              default:
                return name;
            }
          },
        ),
        isTrue,
      );
    });

    test('hidden built-ins are omitted from the report header row', () {
      const columns = [
        (id: 'sr_no', name: 'Sr No', isVisible: true),
        (id: 'product_name', name: 'Product Name', isVisible: true),
        (id: 'hsn_code', name: 'HSN Code', isVisible: false),
        (id: 'quantity', name: 'Quantity', isVisible: true),
        (id: 'rate', name: 'Rate', isVisible: true),
        (id: 'amount', name: 'Amount', isVisible: true),
      ];

      final headers = BillReportTableColumns.buildHeaders(
        BillReportTableColumns.visibleItemColumns(columns),
      );
      expect(headers, [
        'Sr',
        'Bill No',
        'Date',
        'Customer',
        'Product Name',
        'Quantity',
        'Rate',
        'Amount',
        'Bill Total',
        'Paid',
        'Pending',
      ]);
    });
  });
}
