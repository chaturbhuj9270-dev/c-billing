import 'package:intl/intl.dart';

import 'package:c_billing/core/services/product_settings_service.dart';

/// Product custom-field columns for bill reports — same `custom_<id>` scheme as
/// purchase/stock report settings. Pure helpers (no Firestore / ledger I/O).
class BillReportCustomFields {
  BillReportCustomFields._();

  static const String idPrefix = 'custom_';
  static final DateFormat _defaultDateFmt = DateFormat('dd MMM yyyy');

  static String columnIdFor(String customFieldId) => '$idPrefix$customFieldId';

  static bool isCustomColumnId(String columnId) =>
      columnId.startsWith(idPrefix);

  static String customFieldIdFrom(String columnId) =>
      columnId.replaceFirst(idPrefix, '');

  /// Active product custom columns that are not already in [existingIds].
  static List<({String id, String name})> missingReportColumns({
    required Iterable<String> existingIds,
    required List<CustomColumn> activeCustomColumns,
  }) {
    final existing = existingIds.toSet();
    final out = <({String id, String name})>[];
    for (final custom in activeCustomColumns) {
      final id = columnIdFor(custom.id);
      if (!existing.contains(id)) {
        out.add((id: id, name: custom.name));
      }
    }
    return out;
  }

  static String formatValue(
    dynamic value,
    CustomColumnType type, {
    DateFormat? dateFmt,
  }) {
    if (value == null) return '-';

    switch (type) {
      case CustomColumnType.date:
        try {
          final date = DateTime.parse(value.toString());
          return (dateFmt ?? _defaultDateFmt).format(date);
        } catch (_) {
          return value.toString();
        }
      case CustomColumnType.boolean:
        return value == true || value == 'true' ? 'Yes' : 'No';
      case CustomColumnType.decimal:
        final n = double.tryParse(value.toString());
        return n?.toStringAsFixed(2) ?? value.toString();
      case CustomColumnType.number:
      case CustomColumnType.text:
      case CustomColumnType.dropdown:
        final str = value.toString();
        return str.length > 15 ? '${str.substring(0, 15)}...' : str;
    }
  }

  /// Resolves a `custom_*` column cell from the product's customFields map.
  static String resolveCell({
    required String columnId,
    required Map<String, dynamic> productCustomFields,
    required List<CustomColumn> definitions,
    DateFormat? dateFmt,
  }) {
    if (!isCustomColumnId(columnId)) return '-';
    final customId = customFieldIdFrom(columnId);
    final value = productCustomFields[customId];
    if (value == null) return '-';

    final colDef = definitions.firstWhere(
      (c) => c.id == customId,
      orElse: () => CustomColumn(
        id: customId,
        name: '',
        type: CustomColumnType.text,
      ),
    );
    return formatValue(value, colDef.type, dateFmt: dateFmt);
  }
}
