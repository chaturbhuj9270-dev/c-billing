import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

/// Maps Bill Print Settings columns → invoice print (table columns + compact lines).
/// Pure — no Firestore / ledger I/O. Values come from product customFields.
class BillPrintCustomColumns {
  BillPrintCustomColumns._();

  /// Max simultaneous visible toggles on Bill Print Settings (built-in + custom).
  /// Structural identity columns are still settings toggles and count toward this.
  static const int maxVisibleColumns = 6;

  /// How many settings columns are currently visible.
  static int visibleCount(
    Iterable<({String id, bool isVisible})> columns,
  ) =>
      columns.where((c) => c.isVisible).length;

  /// Whether [columnId] may be turned ON without exceeding [maxVisibleColumns].
  /// Already-visible columns stay allowed (toggle OFF / no-op). Turning OFF
  /// is always allowed by the caller — this only gates enable.
  static bool canEnable(
    Iterable<({String id, bool isVisible})> columns,
    String columnId,
  ) {
    for (final c in columns) {
      if (c.id == columnId && c.isVisible) return true;
    }
    return visibleCount(columns) < maxVisibleColumns;
  }

  /// Visible custom columns from settings, in settings order.
  static List<({String id, String name})> visibleFromSettings(
    Iterable<({String id, String name, bool isVisible})> columns,
  ) {
    return columns
        .where(
          (c) =>
              c.isVisible && BillReportCustomFields.isCustomColumnId(c.id),
        )
        .map((c) => (id: c.id, name: c.name))
        .toList(growable: false);
  }

  /// Ordered visible columns for Normal A4 / bill-table print (built-in + custom_*).
  /// [forceIncludeIds] keeps pharmacy Batch/Expiry/MRP when the shop is pharmacy
  /// even if the settings toggle is off (same behaviour as PharmacyPrintColumns).
  /// Forced ids missing from [columns] are appended (name from [forceIncludeNames]
  /// or the raw id) so pharmacy print still works when those rows are not seeded.
  static List<({String id, String name})> visibleInvoiceTableColumns(
    Iterable<({String id, String name, bool isVisible})> columns, {
    Iterable<String> forceIncludeIds = const [],
    Map<String, String> forceIncludeNames = const {},
  }) {
    final forced = forceIncludeIds.toSet();
    final out = <({String id, String name})>[];
    final seen = <String>{};
    for (final c in columns) {
      if (c.isVisible || forced.contains(c.id)) {
        out.add((id: c.id, name: c.name));
        seen.add(c.id);
      }
    }
    for (final id in forceIncludeIds) {
      if (seen.contains(id)) continue;
      out.add((id: id, name: forceIncludeNames[id] ?? id));
      seen.add(id);
    }
    return out;
  }

  /// Sub-lines under the item name (POS / thermal), e.g. `Color: Red`.
  /// Every enabled custom column prints (value or `-`) so Bill Print Settings
  /// toggles are visibly honored even when a product field is blank.
  static List<String> detailLines({
    required Iterable<({String id, String name})> visibleCustomColumns,
    required Map<String, dynamic> productCustomFields,
    required List<CustomColumn> definitions,
  }) {
    final lines = <String>[];
    for (final col in visibleCustomColumns) {
      final value = BillReportCustomFields.resolveCell(
        columnId: col.id,
        productCustomFields: productCustomFields,
        definitions: definitions,
        // Invoice sub-lines have room for full IMEI / serial values.
        maxTextLength: 64,
      );
      final trimmed = value.trim().isEmpty ? '-' : value.trim();
      final label = col.name.trim().isEmpty ? col.id : col.name.trim();
      lines.add('$label: $trimmed');
    }
    return lines;
  }

  /// Cell text for a custom_* invoice/report table column.
  static String tableCellValue({
    required String columnId,
    required Map<String, dynamic> productCustomFields,
    required List<CustomColumn> definitions,
    int maxTextLength = 32,
  }) {
    if (!BillReportCustomFields.isCustomColumnId(columnId)) return '-';
    final value = BillReportCustomFields.resolveCell(
      columnId: columnId,
      productCustomFields: productCustomFields,
      definitions: definitions,
      maxTextLength: maxTextLength,
    );
    final trimmed = value.trim();
    return trimmed.isEmpty ? '-' : trimmed;
  }

  /// True when settings have at least one enabled `custom_*` column.
  static bool anyVisible(
    Iterable<({String id, String name, bool isVisible})> columns,
  ) =>
      visibleFromSettings(columns).isNotEmpty;
}
