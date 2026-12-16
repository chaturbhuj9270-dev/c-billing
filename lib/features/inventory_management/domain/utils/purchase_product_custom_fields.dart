import 'dart:convert';

import 'package:c_billing/core/services/product_settings_service.dart';

/// Collect / encode product custom fields shown on Add/Edit Purchase.
///
/// Pure — no Firestore, Drift, or ledger I/O. Values persist on the product
/// via [ProductOfflineController] (`customFieldsJson`), not on the batch.
class PurchaseProductCustomFields {
  PurchaseProductCustomFields._();

  /// Reads typed form state into a sparse map (empty values omitted).
  static Map<String, dynamic> collect({
    required List<CustomColumn> columns,
    required Map<String, String> textValues,
    required Map<String, dynamic> fieldValues,
  }) {
    final out = <String, dynamic>{};
    for (final column in columns) {
      String? value;
      switch (column.type) {
        case CustomColumnType.text:
        case CustomColumnType.number:
        case CustomColumnType.decimal:
          value = textValues[column.id]?.trim();
          break;
        case CustomColumnType.boolean:
          value = (fieldValues[column.id] ?? false).toString();
          break;
        case CustomColumnType.dropdown:
        case CustomColumnType.date:
          value = fieldValues[column.id]?.toString();
          break;
      }
      if (value != null && value.isNotEmpty) {
        out[column.id] = value;
      }
    }
    return out;
  }

  /// Add-product style: omit JSON when nothing was entered.
  static String? encodeJsonOrNull(Map<String, dynamic> fields) {
    if (fields.isEmpty) return null;
    return jsonEncode(fields);
  }

  /// Edit/update style: always write a JSON object so cleared fields are removed.
  static String encodeJsonForUpdate(Map<String, dynamic> fields) {
    return jsonEncode(fields);
  }

  /// Seed text inputs from stored product JSON (empty string when unset).
  static String textSeed({
    required CustomColumn column,
    required Map<String, dynamic> existing,
  }) {
    final raw = existing[column.id];
    if (raw == null) return column.defaultValue ?? '';
    final s = raw.toString();
    return s;
  }

  /// Seed non-text field values (bool / dropdown / date).
  static dynamic fieldSeed({
    required CustomColumn column,
    required Map<String, dynamic> existing,
  }) {
    if (existing.containsKey(column.id)) {
      final raw = existing[column.id];
      if (column.type == CustomColumnType.boolean) {
        return raw == true || raw == 'true';
      }
      return raw?.toString();
    }
    if (column.type == CustomColumnType.boolean) {
      return column.defaultValue == 'true';
    }
    if (column.type == CustomColumnType.dropdown) {
      return column.defaultValue ??
          ((column.dropdownOptions?.isNotEmpty ?? false)
              ? column.dropdownOptions!.first
              : null);
    }
    return column.defaultValue;
  }

  static Map<String, dynamic> parseJson(String? customFieldsJson) {
    if (customFieldsJson == null || customFieldsJson.isEmpty) return {};
    try {
      final decoded = jsonDecode(customFieldsJson);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return {};
  }
}
