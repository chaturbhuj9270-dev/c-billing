import '../../offline/entities/purchase_batch_entity.dart';
import '../../offline/entities/purchase_entity.dart';

/// Heuristic link from a FIFO [PurchaseBatchEntity] to its invoice
/// [PurchaseEntity] (no FK exists; both are created together in processPurchase).
///
/// Matching uses productId + quantity (not unit price — inclusive GST stores
/// exclusive COGS on the batch). Closest [PurchaseEntity.createdAt] wins.
PurchaseEntity? findLinkedPurchaseForBatch({
  required Iterable<PurchaseEntity> purchases,
  required PurchaseBatchEntity batch,
}) {
  final productId = batch.productId.trim();
  if (productId.isEmpty) return null;

  final qty = batch.quantityPurchased;
  final supplierId = batch.supplierId?.trim();
  final candidates = <PurchaseEntity>[];

  for (final p in purchases) {
    if (p.syncStatus == PurchaseSyncStatus.deleted) continue;
    if (p.productId.trim() != productId) continue;
    if ((p.quantity - qty).abs() > 0.0001) continue;
    if (supplierId != null &&
        supplierId.isNotEmpty &&
        (p.supplierId?.trim().isNotEmpty ?? false) &&
        p.supplierId!.trim() != supplierId) {
      continue;
    }
    candidates.add(p);
  }

  if (candidates.isEmpty) return null;
  if (candidates.length == 1) return candidates.first;

  final anchor = batch.createdAt;
  candidates.sort((a, b) {
    final da = a.createdAt.difference(anchor).abs();
    final db = b.createdAt.difference(anchor).abs();
    final byTime = da.compareTo(db);
    if (byTime != 0) return byTime;
    return b.id.compareTo(a.id);
  });
  return candidates.first;
}

/// Links each batch to at most one invoice. Closest createdAt wins, and a
/// purchase already used by an earlier batch is not reused.
Map<int, PurchaseEntity> linkPurchasesToBatches({
  required Iterable<PurchaseBatchEntity> batches,
  required Iterable<PurchaseEntity> purchases,
}) {
  // Grouped by product (order kept), so each batch checks only its own
  // product's purchases instead of the whole history.
  final unused = <String, List<PurchaseEntity>>{};
  for (final purchase in purchases) {
    if (purchase.syncStatus == PurchaseSyncStatus.deleted) continue;
    (unused[purchase.productId.trim()] ??= []).add(purchase);
  }
  final ordered = batches.toList()
    ..sort((a, b) {
      final byCreated = a.createdAt.compareTo(b.createdAt);
      return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
    });
  final linked = <int, PurchaseEntity>{};
  for (final batch in ordered) {
    final productPurchases = unused[batch.productId.trim()];
    if (productPurchases == null) continue;
    final match = findLinkedPurchaseForBatch(
      purchases: productPurchases,
      batch: batch,
    );
    if (match == null) continue;
    linked[batch.id] = match;
    productPurchases.remove(match);
  }
  return linked;
}

/// Invoice grand totals keyed by batch local id, for purchase-page display.
Map<int, double> invoiceTotalsByBatchId({
  required Iterable<PurchaseBatchEntity> batches,
  required Iterable<PurchaseEntity> purchases,
}) {
  final linked = linkPurchasesToBatches(
    batches: batches,
    purchases: purchases,
  );
  return {
    for (final entry in linked.entries)
      entry.key: entry.value.displayTotalAmount,
  };
}
