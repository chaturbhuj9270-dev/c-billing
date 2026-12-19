// Stock and price shown on the barcode product list. The Stock screen totals
// batch quantityRemaining, while products.currentStock can stay 0 after a
// purchase. These helpers use the same batch source of truth. Feature:
// barcode-labels.
import 'dart:math' as math;

import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/product_id_matching.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../offline/entities/purchase_batch_entity.dart';

/// True when [batch] belongs to [product], including local/server id aliases
/// and the same name fallback the Stock screen uses.
bool barcodeBatchBelongsToProduct(
  ProductEntity product,
  PurchaseBatchEntity batch,
) {
  final keys = productLookupKeys(
    id: product.serverId ?? product.id.toString(),
    localId: product.id,
    serverId: product.serverId,
  );
  for (final key in keys) {
    if (batchBelongsToProduct(
      batchProductId: batch.productId,
      productId: key,
      productName: product.name,
      batchProductName: batch.productName,
      productCompanyName: product.companyName,
      batchCompanyName: batch.companyName,
    )) {
      return true;
    }
  }
  return false;
}

List<PurchaseBatchEntity> batchesForBarcodeProduct(
  ProductEntity product,
  List<PurchaseBatchEntity> batches,
) {
  return [
    for (final batch in batches)
      if (barcodeBatchBelongsToProduct(product, batch)) batch,
  ];
}

/// Quantity shown on the barcode product list.
///
/// When the product has batches, this is the sum of remaining batch quantity
/// (same as Stock). With no batches, fall back to [ProductEntity.currentStock].
double barcodeDisplayStock(
  ProductEntity product,
  List<PurchaseBatchEntity> productBatches,
) {
  if (productBatches.isEmpty) return product.currentStock;
  var total = 0.0;
  for (final batch in productBatches) {
    if (batch.quantityRemaining > 0) total += batch.quantityRemaining;
  }
  return total;
}

String barcodeStockQtyText(double stock) {
  if (stock == stock.roundToDouble()) return stock.toInt().toString();
  return stock.toStringAsFixed(2);
}

/// Selling price shown on the barcode product list. Batch selling prices win
/// when the product has batches, matching the Stock card price range.
String barcodeDisplayPrice(
  ProductEntity product,
  List<PurchaseBatchEntity> productBatches,
) {
  if (productBatches.isEmpty) return MoneyFormat.rupee(product.salesPrice);
  final prices = productBatches.map((b) => b.sellingPrice);
  final minPrice = prices.reduce(math.min);
  final maxPrice = prices.reduce(math.max);
  if (minPrice == maxPrice) return MoneyFormat.rupee(minPrice);
  return '${MoneyFormat.rupee(minPrice)} - ${MoneyFormat.rupee(maxPrice)}';
}

String barcodeDisplayCompany(
  ProductEntity product,
  List<PurchaseBatchEntity> productBatches,
) {
  final catalog = product.companyName.trim();
  if (catalog.isNotEmpty) return catalog;
  for (final batch in productBatches) {
    final name = batch.companyName.trim();
    if (name.isNotEmpty) return name;
  }
  return '';
}
