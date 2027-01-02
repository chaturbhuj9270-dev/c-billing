import 'package:flutter/foundation.dart';

import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/features/purchase_return/domain/entities/purchase_return.dart';

import '../../offline/controllers/purchase_batch_offline_controller.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import '../../offline/entities/purchase_entity.dart';
import 'purchase_batch_gst_link.dart';

/// Batch numbers for the 'Batch' column of the reports. Only reads; a report
/// without them prints '-', so a failed read never stops a report.
class ReportBatchNumbers {
  ReportBatchNumbers(this._batches);

  final List<PurchaseBatchEntity> _batches;

  late final _byProductId = _group((b) => b.productId.trim());
  late final _byName = _group((b) => b.productName.trim().toLowerCase());

  /// Each number once, in the given order: "B-101, B-102". '-' without any.
  static String text(Iterable<String?> numbers) {
    final unique = {
      for (final n in numbers)
        if (n != null && n.trim().isNotEmpty) n.trim(),
    };
    return unique.isEmpty ? '-' : unique.join(', ');
  }

  /// Batches that still have stock, oldest purchase first.
  static Future<ReportBatchNumbers> inStock() => _load(includeConsumed: false);

  /// Sold out batches too.
  static Future<ReportBatchNumbers> all() => _load(includeConsumed: true);

  static Future<ReportBatchNumbers> _load({
    required bool includeConsumed,
  }) async {
    try {
      final batches = await PurchaseBatchOfflineController.instance
          .getAllBatches(includeConsumed: includeConsumed);
      return ReportBatchNumbers(batches);
    } catch (e) {
      debugPrint('[ReportBatchNumbers] batches not available: $e');
      return ReportBatchNumbers(const []);
    }
  }

  /// Purchase row id -> batch number. A purchase and its batch are saved
  /// together but without a link, so they are matched like on the purchase page.
  static Future<Map<int, String>> byPurchaseId(
    Iterable<PurchaseEntity> purchases,
  ) async {
    final loaded = await all();
    final numbers = {for (final b in loaded._batches) b.id: b.batchNumber};
    return {
      for (final MapEntry(key: batchId, value: purchase)
          in linkPurchasesToBatches(
            batches: loaded._batches,
            purchases: purchases,
          ).entries)
        purchase.id: text([numbers[batchId]]),
    };
  }

  Map<String, List<PurchaseBatchEntity>> _group(
    String Function(PurchaseBatchEntity batch) keyOf,
  ) {
    final groups = <String, List<PurchaseBatchEntity>>{};
    for (final b in _batches) {
      (groups[keyOf(b)] ??= []).add(b);
    }
    return groups;
  }

  /// Batch numbers of one product.
  String ofProduct({
    required String id,
    int? localId,
    required String name,
    String? company,
  }) {
    final candidates = {
      for (final key in productLookupKeys(id: id, localId: localId))
        ...?_byProductId[key],
      ...?_byName[name.trim().toLowerCase()],
    };
    return text([
      for (final b in candidates)
        if (batchBelongsToCatalogProduct(
          batchProductId: b.productId,
          batchProductName: b.productName,
          batchCompanyName: b.companyName,
          productId: id,
          localId: localId,
          productName: name,
          productCompanyName: company,
        ))
          b.batchNumber,
    ]);
  }

  /// Batch numbers of the goods sent back to a supplier.
  String ofReturn(Iterable<PurchaseReturnItem> items) => text([
    for (final item in items) _returnedBatch(item)?.batchNumber,
  ]);

  PurchaseBatchEntity? _returnedBatch(PurchaseReturnItem item) {
    final serverId = item.batchId.trim();
    if (serverId.isNotEmpty) {
      for (final b in _batches) {
        if (b.serverId == serverId) return b;
      }
    }
    // Row ids differ between devices, so the product must match as well.
    final name = item.productName.trim().toLowerCase();
    for (final b in _batches) {
      if (b.id == item.localBatchId &&
          b.productName.trim().toLowerCase() == name) {
        return b;
      }
    }
    return null;
  }
}
