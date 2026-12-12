import 'dart:convert';

import '../product_settings_service.dart';
import 'invoice_text_parser.dart';

/// Maps unrecognized bill labels into [ProductSettingsService] custom columns
/// and builds `customFieldsJson` for product create (same id scheme as reports).
class InvoiceCustomFields {
  /// Ensure each extra label has an active text [CustomColumn]; return
  /// field-id → value map suitable for [ProductEntity.customFieldsJson].
  static Future<Map<String, String>> ensureColumnsAndValues(
    Map<String, String> extraFields, {
    ProductSettingsService? settings,
  }) async {
    if (extraFields.isEmpty) return {};
    final service = settings ?? ProductSettingsService.instance;
    if (service.customColumns.isEmpty) {
      await service.init();
    }

    final values = <String, String>{};
    for (final entry in extraFields.entries) {
      final label = entry.key.trim();
      final value = entry.value.trim();
      if (label.isEmpty || value.isEmpty) continue;

      final id = InvoiceTextParser.slugifyFieldKey(label);
      CustomColumn? existing;
      for (final c in service.customColumns) {
        if (c.id == id ||
            c.name.toLowerCase().trim() == label.toLowerCase()) {
          existing = c;
          break;
        }
      }

      if (existing == null) {
        await service.addColumn(
          CustomColumn(
            id: id,
            name: _titleCase(label),
            type: CustomColumnType.text,
          ),
        );
        values[id] = value;
      } else {
        values[existing.id] = value;
      }
    }
    return values;
  }

  static String encodeCustomFieldsJson(Map<String, String> values) {
    if (values.isEmpty) return '{}';
    return jsonEncode(values);
  }

  static String _titleCase(String label) {
    return label
        .split(RegExp(r'[\s_]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }
}
