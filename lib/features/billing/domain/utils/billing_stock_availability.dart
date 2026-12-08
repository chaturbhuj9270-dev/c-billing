import '../../../../core/utils/product_id_matching.dart';

/// Minimal batch shape for pure stock math (tests + UI).
class BillingStockBatch {
  final String productId;
  final String productName;
  final String companyName;
  final double quantityRemaining;

  const BillingStockBatch({
    required this.productId,
    required this.productName,
    this.companyName = '',
    required this.quantityRemaining,
  });
}

/// Batches that belong to [productId] (id aliases and/or name fallback).
List<T> filterBatchesForProduct<T>({
  required Iterable<T> batches,
  required String productId,
  String? productName,
  String? productCompanyName,
  required String Function(T batch) batchProductId,
  required String Function(T batch) batchProductName,
  String Function(T batch)? batchCompanyName,
}) {
  return batches
      .where(
        (b) => batchBelongsToProduct(
          batchProductId: batchProductId(b),
          productId: productId,
          productName: productName,
          batchProductName: batchProductName(b),
          productCompanyName: productCompanyName,
          batchCompanyName: batchCompanyName?.call(b),
        ),
      )
      .toList();
}

/// Saleable qty for add-to-bill / max-stock gates.
///
/// Sums matching batch remaining qty first (Availability-aligned). Falls back
/// to [productCurrentStock] only when no matching batch rows are present in
/// [batches]. Returns 0 when available is empty — real OOS still blocks.
double resolveEffectiveSaleStock({
  required String productId,
  required double productCurrentStock,
  required Iterable<BillingStockBatch> batches,
  String? productName,
  String? productCompanyName,
}) {
  final matching = filterBatchesForProduct<BillingStockBatch>(
    batches: batches,
    productId: productId,
    productName: productName,
    productCompanyName: productCompanyName,
    batchProductId: (b) => b.productId,
    batchProductName: (b) => b.productName,
    batchCompanyName: (b) => b.companyName,
  );

  final batchStock = matching.fold<double>(
    0.0,
    (sum, b) =>
        sum + (b.quantityRemaining > 0 ? b.quantityRemaining : 0.0),
  );
  if (batchStock > 0) return batchStock;
  if (matching.isNotEmpty) return 0.0;
  return productCurrentStock > 0 ? productCurrentStock : 0.0;
}
