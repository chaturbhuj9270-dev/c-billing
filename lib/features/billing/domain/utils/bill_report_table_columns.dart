import 'package:c_billing/core/printing/pharmacy_print_columns.dart';

/// Pure helpers: Bill Report Settings visibility → PDF table headers/cells.
/// No Firestore / ledger I/O.
class BillReportTableColumns {
  BillReportTableColumns._();

  static const List<String> fixedLeadingHeaders = [
    'Sr',
    'Bill No',
    'Date',
    'Customer',
  ];

  static const String billTotalHeader = 'Bill Total';
  static const String paidHeader = 'Paid';
  static const String pendingHeader = 'Pending';

  /// Visible settings columns that become item-level PDF columns.
  /// [sr_no] is skipped — the report already has a leading Sr column.
  static List<({String id, String name})> visibleItemColumns(
    Iterable<({String id, String name, bool isVisible})> columns,
  ) {
    return columns
        .where((c) => c.isVisible && c.id != 'sr_no')
        .map((c) => (id: c.id, name: c.name))
        .toList(growable: false);
  }

  /// The sales report always shows the batch. The settings are shared with the
  /// printed bill, so the column is added here and the bill stays the same.
  static List<({String id, String name})> withBatch(
    List<({String id, String name})> itemColumns,
  ) {
    const batch = (id: PharmacyPrintColumns.batchNo, name: 'Batch');
    if (itemColumns.any((c) => c.id == batch.id)) return itemColumns;
    final product = itemColumns.indexWhere((c) => c.id == 'product_name');
    return [...itemColumns]..insert(product + 1, batch);
  }

  /// Full PDF header row for the bill report table.
  static List<String> buildHeaders(
    Iterable<({String id, String name})> itemColumns, {
    String Function(String id, String name)? headerFor,
  }) {
    final headers = <String>[...fixedLeadingHeaders];
    for (final col in itemColumns) {
      headers.add(headerFor != null ? headerFor(col.id, col.name) : col.name);
    }
    headers.addAll(const [billTotalHeader, paidHeader, pendingHeader]);
    return headers;
  }

  /// True when every enabled settings column (except sr_no) appears in [headers].
  static bool headersContainAllEnabled(
    Iterable<({String id, String name, bool isVisible})> columns,
    List<String> headers, {
    String Function(String id, String name)? headerFor,
  }) {
    final expected = buildHeaders(
      visibleItemColumns(columns),
      headerFor: headerFor,
    );
    if (headers.length != expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (headers[i] != expected[i]) return false;
    }
    return true;
  }
}
