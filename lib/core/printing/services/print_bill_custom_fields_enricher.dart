import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:c_billing/core/printing/bill_print_custom_columns.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/services/bill_report_settings_service.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';

/// Loads product `customFieldsJson` onto [PrintBillItem]s before invoice print.
/// Read-only local lookup — never writes ledger / pending.
class PrintBillCustomFieldsEnricher {
  PrintBillCustomFieldsEnricher._();

  /// Settings are normally on the phone already. On a weak connection the bill
  /// must not wait for the cloud copy.
  static const Duration _settingsWait = Duration(seconds: 2);

  /// Test hook: replaces product custom-field lookup.
  @visibleForTesting
  static Future<Map<String, dynamic>?> Function(String productId)? debugLookup;

  static Future<PrintBillData> apply(PrintBillData data) async {
    try {
      await BillReportSettingsService.instance
          .prepareForReportGeneration()
          .timeout(_settingsWait);
    } catch (e) {
      debugPrint('[PrintCustomFields] settings prepare failed: $e');
    }

    final settingsCols = BillReportSettingsService.instance.columns
        .map((c) => (id: c.id, name: c.name, isVisible: c.isVisible));
    if (!BillPrintCustomColumns.anyVisible(settingsCols)) {
      return data;
    }

    final productIds = <String>{};
    for (final item in data.items) {
      final id = item.productId?.trim();
      if (id != null && id.isNotEmpty) productIds.add(id);
    }
    if (productIds.isEmpty) return data;

    final fieldsByProduct = <String, Map<String, dynamic>>{};
    await Future.wait(productIds.map((productId) async {
      try {
        final fields = await (debugLookup?.call(productId) ??
                _lookup(productId))
            .timeout(const Duration(seconds: 3));
        if (fields != null && fields.isNotEmpty) {
          fieldsByProduct[productId] = fields;
        }
      } catch (e) {
        debugPrint(
          '[PrintCustomFields] load failed for $productId: $e',
        );
      }
    }));
    if (fieldsByProduct.isEmpty) return data;

    final enriched = data.items.map((item) {
      final id = item.productId?.trim();
      if (id == null || id.isEmpty) return item;
      final fields = fieldsByProduct[id];
      if (fields == null || fields.isEmpty) return item;
      return item.withCustomFields(fields);
    }).toList(growable: false);

    return data.withItems(enriched);
  }

  static Future<Map<String, dynamic>?> _lookup(String productId) async {
    final product =
        await ProductOfflineController.instance.getProductByServerId(productId);
    if (product == null) return null;
    final raw = product.customFieldsJson;
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return null;
  }
}
