import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_line_batch_key.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';

/// Builds the [BillItem] that [processBill] / FIFO consume.
///
/// Cart keys may be `<productId>_batch_<id>`; this strips the product id for
/// stock math while keeping the chosen batch (and product MRP / schedule) on
/// the line so print + preferred-batch deduction stay aligned.
class BillProcessableItem {
  BillProcessableItem._();

  static BillItem fromCartLine({
    required BillItem cartItem,
    List<PurchaseBatchEntity> batches = const [],
    List<Product> products = const [],
  }) {
    final key = cartItem.productId;
    final realProductId = BillLineBatchKey.productIdOf(key);
    final batchLocalId =
        cartItem.batchLocalId ?? BillLineBatchKey.batchLocalIdOf(key);

    PurchaseBatchEntity? batch;
    if (batchLocalId != null || BillLineBatchKey.batchTokenOf(key) != null) {
      batch = BillLineBatchKey.resolveBatch(
        key,
        batches,
        localIdOf: (b) => b.id,
        serverIdOf: (b) => b.serverId,
      );
      if (batch == null && batchLocalId != null) {
        for (final b in batches) {
          if (b.id == batchLocalId) {
            batch = b;
            break;
          }
        }
      }
    }

    Product? product;
    for (final p in products) {
      if (p.id == realProductId ||
          (p.id.startsWith('local_') &&
              realProductId.startsWith('local_') &&
              p.id == realProductId) ||
          (!realProductId.startsWith('local_') &&
              p.id == realProductId)) {
        product = p;
        break;
      }
      // Also match bare numeric local ids vs local_N
      if (realProductId.startsWith('local_')) {
        final n = int.tryParse(realProductId.substring(6));
        if (n != null && p.id == '$n') {
          product = p;
          break;
        }
      }
    }

    return BillItem.create(
      id: cartItem.id,
      billId: cartItem.billId,
      productId: realProductId,
      productName: cartItem.productName,
      companyName: cartItem.companyName,
      purchasePrice: cartItem.purchasePrice,
      sellingPrice: cartItem.sellingPrice,
      quantity: cartItem.quantity,
      returnedQuantity: cartItem.returnedQuantity,
      cgstPercent: cartItem.cgstPercent,
      sgstPercent: cartItem.sgstPercent,
      gstApplied: cartItem.gstApplied,
      hsnCode: cartItem.hsnCode,
      unit: cartItem.unit,
      sellUnit: cartItem.sellUnit,
      unitsPerPack: cartItem.unitsPerPack,
      innerUnit: cartItem.innerUnit,
      baseQtyPerInner: cartItem.baseQtyPerInner,
      employeeToken: cartItem.employeeToken,
      batchLocalId: batchLocalId ?? cartItem.batchLocalId,
      batchNumber: cartItem.batchNumber ??
          (batch?.batchNumber?.trim().isNotEmpty == true
              ? batch!.batchNumber
              : null),
      expiryDate: cartItem.expiryDate ??
          BillItem.formatExpiryDate(batch?.expiryDate),
      mrp: cartItem.mrp ?? product?.mrp,
      drugSchedule: cartItem.drugSchedule ?? product?.drugSchedule,
    );
  }
}
