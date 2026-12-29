import 'package:flutter/foundation.dart';
import '../utils/product_id_matching.dart';
import '../../features/inventory_management/data/services/fifo_inventory_service.dart';
import '../../features/inventory_management/offline/controllers/purchase_offline_controller.dart';
import '../../features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import '../../features/inventory_management/offline/entities/purchase_batch_entity.dart';
import '../../features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import '../../features/product/offline/controllers/product_offline_controller.dart';
import '../../features/billing/offline/controllers/bill_offline_controller.dart';
import '../../features/billing/offline/entities/bill_entity.dart';
import '../../features/billing/domain/entities/bill_item.dart';
import '../../features/billing/domain/entities/bill_extra_charge.dart';
import '../../features/billing/domain/entities/bill_tax_settings.dart';
import '../../features/billing/domain/entities/bill_service_charge.dart';
import '../../features/billing/domain/utils/bill_ledger_description.dart';
import '../../features/billing/domain/utils/return_qty_guard.dart';
import '../../features/billing/domain/utils/return_settlement.dart';
import '../../features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import '../services/dashboard_refresh_service.dart';
import '../services/gst_mode_resolver.dart';
import '../services/gst_settings_service.dart';

// Ties product, purchase, bill, and FIFO stock updates together for UI pages.
class InventoryIntegrationService {
  static InventoryIntegrationService? _instance;

  final FifoInventoryService _fifoService;
  final PurchaseOfflineController _purchaseController;
  final PurchaseBatchOfflineController _batchController;
  final ProductOfflineController _productController;
  final BillOfflineController _billController;

  InventoryIntegrationService._({
    required FifoInventoryService fifoService,
    required PurchaseOfflineController purchaseController,
    required PurchaseBatchOfflineController batchController,
    required ProductOfflineController productController,
    required BillOfflineController billController,
  }) : _fifoService = fifoService,
       _purchaseController = purchaseController,
       _batchController = batchController,
       _productController = productController,
       _billController = billController;

  static InventoryIntegrationService get instance {
    _instance ??= InventoryIntegrationService._(
      fifoService: FifoInventoryService.instance,
      purchaseController: PurchaseOfflineController.instance,
      batchController: PurchaseBatchOfflineController.instance,
      productController: ProductOfflineController.instance,
      billController: BillOfflineController.instance,
    );
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  /// Stamp purchase GST onto the product only when it currently has no rates,
  /// so manually set product GST is never overwritten.
  @visibleForTesting
  static bool shouldStampProductGst({
    required double productCgstPercent,
    required double productSgstPercent,
    required bool isGstApplied,
    required double cgstPercent,
    required double sgstPercent,
  }) {
    if (!isGstApplied) return false;
    if (cgstPercent <= 0 && sgstPercent <= 0) return false;
    return productCgstPercent <= 0 && productSgstPercent <= 0;
  }

  // Creates purchase, FIFO batch, ledger, and product stock/price updates.
  // [purchasePrice] stays exclusive COGS for FIFO/batch; GST snapshot → PurchaseEntity only.
  Future<IntegratedPurchaseResult> processPurchase({
    required String productId,
    required String productName,
    String? supplierId,
    String? supplierName,
    String? companyId,
    String? companyName,
    String modelName = '',
    String category = '',
    required double quantity,
    String unit = 'pcs',
    required double purchasePrice,
    required double salesPrice,
    String? batchNumber,
    DateTime? productionDate,
    DateTime? expiryDate,
    int? warrantyMonths,
    String? notes,
    bool isGstApplied = false,
    bool isInterstate = false,
    double cgstPercent = 0,
    double sgstPercent = 0,
    double otherTaxPercent = 0,
    String otherTaxName = '',
    GstMode gstMode = GstMode.excludeGst,
    String? hsnCode,
    String? supplierGstin,
    bool claimItc = true,
    PurchaseTaxResult? taxSnapshot,
  }) async {
    try {
      debugPrint(
        '[Integration] Processing purchase: $productName, qty: $quantity',
      );

      // 1. Create PurchaseEntity (invoice + optional GST/ITC snapshot)
      final purchaseEntity = await _purchaseController.addPurchase(
        productId: productId,
        productName: productName,
        supplierId: supplierId,
        supplierName: supplierName,
        companyId: companyId,
        companyName: companyName ?? '',
        quantity: quantity,
        unit: unit,
        purchasePrice: purchasePrice,
        salesPrice: salesPrice,
        productionDate: productionDate,
        expiryDate: expiryDate,
        warrantyMonths: warrantyMonths,
        notes: notes,
        isGstApplied: isGstApplied,
        isInterstate: isInterstate,
        cgstPercent: cgstPercent,
        sgstPercent: sgstPercent,
        otherTaxPercent: otherTaxPercent,
        otherTaxName: otherTaxName,
        gstMode: gstMode,
        hsnCode: hsnCode,
        supplierGstin: supplierGstin,
        claimItc: claimItc,
        taxSnapshot: taxSnapshot,
      );
      debugPrint('[Integration] PurchaseEntity created: ${purchaseEntity.id}');

      // 2. Create PurchaseBatch + StockLedger via FIFO.
      // For inclusive GST purchases, store exclusive base as COGS when shop
      // claims ITC (standard GST accounting); otherwise store entered price.
      final resolvedTax =
          taxSnapshot ??
          PurchaseTaxCalculator.calculate(
            quantity: quantity,
            purchasePrice: purchasePrice,
            cgstPercent: cgstPercent,
            sgstPercent: sgstPercent,
            otherTaxPercent: otherTaxPercent,
            otherTaxName: otherTaxName,
            isInterstate: isInterstate,
            isGstApplied: isGstApplied,
            gstMode: gstMode,
            hsnCode: hsnCode,
            supplierGstin: supplierGstin,
          );
      final batchUnitCost = GstModeResolver.resolvePurchaseBatchUnitCost(
        enteredUnitPrice: purchasePrice,
        quantity: quantity,
        tax: resolvedTax,
        useExclusiveCogsForInclusive:
            GstSettingsService.instance.purchaseInclusiveCogsExclusive,
      );
      final fifoResult = await _fifoService.processPurchase(
        productId: productId,
        productName: productName,
        companyName: companyName ?? '',
        modelName: modelName,
        category: category,
        purchasePrice: batchUnitCost,
        sellingPrice: salesPrice,
        quantity: quantity,
        purchaseDate: DateTime.now(),
        supplierId: supplierId,
        supplierName: supplierName,
        unit: unit,
        batchNumber: batchNumber,
        expiryDate: expiryDate,
        productionDate: productionDate,
        warrantyMonths: warrantyMonths,
        notes: notes,
      );

      if (!fifoResult.success) {
        debugPrint(
          '[Integration] FIFO purchase failed: ${fifoResult.errorMessage}',
        );
        return IntegratedPurchaseResult.failure(
          'FIFO processing failed: ${fifoResult.errorMessage}',
        );
      }
      debugPrint(
        '[Integration] PurchaseBatch created: ${fifoResult.batch?.id}',
      );

      // 3. Update ProductEntity stock and prices Only update purchasePrice to latest cost; keep salesPrice from product creation Try by serverId first, then by local ID
      final isValidServerId =
          productId.isNotEmpty &&
          !productId.startsWith('local_') &&
          productId.length >= 10;

      if (isValidServerId) {
        // Product has a server ID
        await _productController.incrementStock(productId, quantity);
        final entity = await _productController.getProductByServerId(productId);
        if (entity != null) {
          final stampGst = shouldStampProductGst(
            productCgstPercent: entity.cgstPercent,
            productSgstPercent: entity.sgstPercent,
            isGstApplied: isGstApplied,
            cgstPercent: cgstPercent,
            sgstPercent: sgstPercent,
          );
          await _productController.updateProduct(
            id: entity.id,
            purchasePrice: purchasePrice,
            // Only update salesPrice if it was 0 (not yet set)
            salesPrice: entity.salesPrice == 0 ? salesPrice : null,
            cgstPercent: stampGst ? cgstPercent : null,
            sgstPercent: stampGst ? sgstPercent : null,
            hsnCode: stampGst
                ? ((hsnCode != null && hsnCode.trim().isNotEmpty)
                      ? hsnCode.trim()
                      : entity.hsnCode)
                : null,
          );
        }
      } else {
        // Product has a local-only ID
        final localId = parseLocalProductId(productId);
        if (localId != null) {
          final entity = await _productController.getProductById(localId);
          if (entity != null) {
            final newStock = entity.currentStock + quantity;
            final stampGst = shouldStampProductGst(
              productCgstPercent: entity.cgstPercent,
              productSgstPercent: entity.sgstPercent,
              isGstApplied: isGstApplied,
              cgstPercent: cgstPercent,
              sgstPercent: sgstPercent,
            );
            await _productController.updateProduct(
              id: entity.id,
              purchasePrice: purchasePrice,
              // Only update salesPrice if it was 0 (not yet set)
              salesPrice: entity.salesPrice == 0 ? salesPrice : null,
              currentStock: newStock,
              cgstPercent: stampGst ? cgstPercent : null,
              sgstPercent: stampGst ? sgstPercent : null,
              hsnCode: stampGst
                  ? ((hsnCode != null && hsnCode.trim().isNotEmpty)
                        ? hsnCode.trim()
                        : entity.hsnCode)
                  : null,
            );
          }
        }
      }
      debugPrint('[Integration] ProductEntity stock updated');

      return IntegratedPurchaseResult.success(
        purchaseEntityId: purchaseEntity.id,
        batchEntity: fifoResult.batch!,
        ledgerEntity: fifoResult.ledgerEntry!,
      );
    } catch (e) {
      debugPrint('[Integration] Purchase failed: $e');
      return IntegratedPurchaseResult.failure('Failed to process purchase: $e');
    }
  }

  // ==================== BILLING / SALE INTEGRATION ====================

  // Process a complete bill/sale with all integrations: 1. Creates BillEntity (bill record) 2. For each item: FIFO deduction from oldest batches 3. Creates StockLedger entries for e...
  Future<IntegratedBillResult> processBill({
    String? customerId,
    String? customerName,
    String? customerContact,
    required List<BillItem> items,
    required double totalQuantity,
    required double totalAmount,
    double discountAmount = 0.0,
    double discountPercent = 0.0,
    required double finalAmount,
    DateTime? billDate,
    String? notes,
    BillPaymentStatus paymentStatus = BillPaymentStatus.paid,
    double paidAmount = 0.0,
    double pendingAmount = 0.0,
    bool isGstApplied = false,
    bool isTaxInclusive = false,
    double cgstPercent = 0.0,
    double sgstPercent = 0.0,
    double igstPercent = 0.0,
    double otherTaxPercent = 0.0,
    String? otherTaxName,
    double cgstAmount = 0.0,
    double sgstAmount = 0.0,
    double igstAmount = 0.0,
    double otherTaxAmount = 0.0,
    double totalTaxAmount = 0.0,
    String? customerGstin,
    String? placeOfSupply,
    bool isInterstate = false,
    List<BillExtraCharge> extraCharges = const [],
    String paymentMode = 'CASH',
    /// Other service charges (description + amount). Stored as bill lines;
    /// never deducted from stock / FIFO.
    List<BillServiceCharge> serviceCharges = const [],
    /// Pharmacy Rx fields (optional). Omitted for general shops.
    String? patientName,
    String? doctorName,
    String? rxNumber,
    /// When true, FIFO skips expired batches (Shop.isPharmacy).
    bool skipExpiredBatches = false,
  }) async {
    try {
      debugPrint(
        '[Integration] Processing bill: ${items.length} items, '
        '${serviceCharges.length} service charges, total: $finalAmount',
      );

      // Block oversell before creating a bill — stock must never go negative.
      final stockErrors = await validateStockForBill(
        items,
        skipExpiredBatches: skipExpiredBatches,
      );
      if (stockErrors.isNotEmpty) {
        final message = stockErrors.values.join('\n');
        debugPrint('[Integration] Stock validation failed: $message');
        return IntegratedBillResult.failure(message);
      }

      // 1. Create BillEntity (product lines + service charge lines)
      final embeddedItems = items.indexed
          .map(
            ((int, BillItem) line) {
              final (index, item) = line;
              return BillItemEmbedded(
                itemId: item.id.isNotEmpty
                    ? item.id
                    : 'item_${DateTime.now().millisecondsSinceEpoch}_${index}_${item.productId}',
                productId: item.productId,
                productName: item.productName,
                purchasePrice: item.purchasePrice,
                sellingPrice: item.sellingPrice,
                quantity: item.quantity,
                subtotal: item.subtotal,
                returnedQuantity: item.returnedQuantity,
                hsnCode: item.hsnCode,
                cgstPercent: isInterstate ? 0 : item.effectiveCgstPercent,
                sgstPercent: isInterstate ? 0 : item.effectiveSgstPercent,
                igstPercent: isInterstate
                    ? (item.effectiveCgstPercent + item.effectiveSgstPercent)
                    : 0,
                gstApplied: item.gstApplied,
                unit: item.unit,
                sellUnit: item.sellUnit,
                unitsPerPack: item.unitsPerPack,
                innerUnit: item.linkedUnitFactor == null
                    ? null
                    : item.innerUnit,
                baseQtyPerInner: item.linkedUnitFactor,
                employeeToken: item.employeeToken,
                batchLocalId: item.batchLocalId,
                batchNumber: item.batchNumber,
                expiryDate: item.expiryDate,
                mrp: item.mrp,
                drugSchedule: item.drugSchedule,
              );
            },
          )
          .toList();

      for (final charge in serviceCharges.where((c) => c.isValid)) {
        embeddedItems.add(
          BillItemEmbedded(
            itemId: charge.id.isNotEmpty
                ? charge.id
                : 'svc_${DateTime.now().millisecondsSinceEpoch}',
            productId: BillServiceCharge.sentinelProductId,
            productName: charge.description.trim(),
            purchasePrice: 0,
            sellingPrice: charge.amount,
            quantity: 1,
            subtotal: charge.amount,
          ),
        );
      }

      final billEntity = await _billController.addBill(
        customerId: customerId,
        customerName: customerName,
        customerContact: customerContact,
        items: embeddedItems,
        totalQuantity: totalQuantity,
        totalAmount: totalAmount,
        discountAmount: discountAmount,
        discountPercent: discountPercent,
        finalAmount: finalAmount,
        billDate: billDate,
        notes: notes,
        paymentStatus: paymentStatus,
        paidAmount: paidAmount,
        pendingAmount: pendingAmount,
        isGstApplied: isGstApplied,
        isTaxInclusive: isTaxInclusive,
        cgstPercent: cgstPercent,
        sgstPercent: sgstPercent,
        igstPercent: igstPercent,
        otherTaxPercent: otherTaxPercent,
        otherTaxName: otherTaxName,
        cgstAmount: cgstAmount,
        sgstAmount: sgstAmount,
        igstAmount: igstAmount,
        otherTaxAmount: otherTaxAmount,
        totalTaxAmount: totalTaxAmount,
        customerGstin: customerGstin,
        placeOfSupply: placeOfSupply,
        isInterstate: isInterstate,
        extraCharges: extraCharges,
        paymentMode: paymentMode,
        patientName: patientName,
        doctorName: doctorName,
        rxNumber: rxNumber,
      );

      final billId = billEntity.serverId ?? 'local_${billEntity.id}';
      debugPrint('[Integration] BillEntity created: $billId');

      // 2. Process FIFO sales for each product item (skip service charges)
      final allConsumedBatches = <ConsumedBatchInfo>[];
      double totalCOGS = 0.0;
      double totalRevenue = 0.0;
      double totalProfit = 0.0;

      for (final item in items) {
        if (BillServiceCharge.isServiceItem(productId: item.productId)) {
          continue;
        }
        // 2a. FIFO deduction — prefer the batch the cashier picked on the line.
        final saleResult = await _fifoService.processFifoSale(
          productId: item.productId,
          quantity: item.quantity,
          sellingPrice: item.sellingPrice,
          billId: billId,
          notes: 'Bill: $billId',
          preferredBatchLocalId: item.batchLocalId,
          skipExpired: skipExpiredBatches,
        );

        if (!saleResult.success) {
          debugPrint(
            '[Integration] Warning: FIFO sale failed for ${item.productName}: ${saleResult.errorMessage}',
          );
          // Do not touch ProductEntity.currentStock when FIFO failed —
          // that would create product vs batch drift.
        } else {
          allConsumedBatches.addAll(saleResult.consumedBatches);
          totalCOGS += saleResult.totalCOGS;
          totalRevenue += saleResult.totalRevenue;
          totalProfit += saleResult.totalProfit;
          // 2b. Keep ProductEntity.currentStock in lockstep with FIFO
          await _decrementProductStock(item.productId, item.quantity);
        }
      }

      debugPrint(
        '[Integration] Bill processed: COGS=$totalCOGS, Revenue=$totalRevenue, Profit=$totalProfit',
      );

      DashboardRefreshService.instance.notifyInventoryTransactionChanged(
        includeCustomer: true,
      );

      return IntegratedBillResult.success(
        billEntity: billEntity,
        billId: billId,
        totalCOGS: totalCOGS,
        totalRevenue: totalRevenue,
        totalProfit: totalProfit,
        consumedBatches: allConsumedBatches,
      );
    } catch (e) {
      debugPrint('[Integration] Bill processing failed: $e');
      return IntegratedBillResult.failure('Failed to process bill: $e');
    }
  }

  /// Undo a just-created bill when the customer ledger debit fails.
  ///
  /// Restores FIFO batches + product stock from [consumedBatches], then deletes
  /// the local bill. Never writes CustomerTransactionOfflineController.
  Future<void> rollbackBillAfterFailedLedger({
    required BillEntity bill,
    required List<ConsumedBatchInfo> consumedBatches,
  }) async {
    final billKey = bill.serverId ?? 'local_${bill.id}';
    for (final consumed in consumedBatches) {
      if (consumed.quantityConsumed <= 0) continue;
      try {
        await _fifoService.processSaleReturn(
          productId: consumed.productId,
          productName: consumed.productName,
          companyName: consumed.companyName,
          modelName: consumed.modelName,
          batchId: consumed.batchId,
          localBatchId: consumed.localBatchId,
          quantity: consumed.quantityConsumed,
          costPrice: consumed.costPrice,
          sellingPrice: consumed.sellingPrice,
          returnReferenceId:
              'ABORT_${billKey}_${consumed.localBatchId}_${DateTime.now().millisecondsSinceEpoch}',
          notes: 'Rollback after failed customer ledger for bill: $billKey',
        );
        await _incrementProductStock(
          consumed.productId,
          consumed.quantityConsumed,
        );
      } catch (e) {
        debugPrint(
          '[Integration] Rollback stock restore failed for '
          '${consumed.productName}: $e',
        );
      }
    }

    // Unpaid new bills usually have no ledger debit — deleteBill reverse is a
    // no-op. If a debit did land before the failure, deleteBill reverses it.
    // Never hard-delete around a failed reverse (that would orphan ledger rows).
    final removed = await _billController.deleteBill(bill.id);
    if (!removed) {
      throw StateError(
        'Could not delete bill ${bill.id} after failed customer ledger',
      );
    }
    DashboardRefreshService.instance.notifyInventoryTransactionChanged(
      includeCustomer: true,
    );
  }

  // ==================== RETURN INTEGRATION ====================

  // Process a sale return with all integrations: 1. Updates BillEntity with return info 2. Adds stock back to FIFO batches 3. Creates StockLedger entries for return 4. Increments Pr...
  Future<IntegratedReturnResult> processReturn({
    required String billId,
    required int billLocalId,
    required List<ReturnItemDetail> returnItems,
    String? notes,
  }) async {
    try {
      debugPrint('[Integration] Processing return for bill: $billId');

      // Reject over-return before any stock/ledger mutation (retry safety).
      final billForGuard = await _billController.getBillById(billLocalId);
      if (billForGuard == null) {
        return IntegratedReturnResult.failure('Bill not found for return');
      }
      final lineKeys = BillItemEmbedded.lineKeys(
        billForGuard.items,
        billForGuard.id,
      );
      final overReturn = ReturnQtyGuard.validate(
        billLines: [
          for (final (index, item) in billForGuard.items.indexed)
            ReturnQtyBillLine(
              itemId: lineKeys[index],
              productId: item.productId ?? '',
              quantity: item.quantity,
              returnedQuantity: item.returnedQuantity,
            ),
        ],
        requests: [
          for (final ri in returnItems)
            ReturnQtyRequest(
              productId: ri.productId,
              productName: ri.productName,
              returnQuantity: ri.returnQuantity,
              billItemId: ri.billItemId,
              itemId: ri.itemId,
            ),
        ],
      );
      if (overReturn != null) {
        debugPrint('[Integration] Return rejected: $overReturn');
        return IntegratedReturnResult.failure(overReturn);
      }

      double totalRefundAmount = 0.0;

      for (final returnItem in returnItems) {
        if (returnItem.returnQuantity <= 0) continue;
        // Service charges are non-inventory — no stock restore.
        if (BillServiceCharge.isServiceItem(productId: returnItem.productId)) {
          totalRefundAmount +=
              returnItem.sellingPrice * returnItem.returnQuantity;
          continue;
        }

        // 1. Process FIFO return (add stock back to batch + create ledger entry)
        final stockQty = returnItem.returnQuantity;
        final returned = await _fifoService.processSaleReturn(
          productId: returnItem.productId,
          productName: returnItem.productName,
          companyName: returnItem.companyName,
          modelName: returnItem.modelName,
          batchId: returnItem.batchId,
          localBatchId: returnItem.localBatchId,
          quantity: stockQty,
          costPrice: returnItem.costPrice,
          sellingPrice: returnItem.sellingPrice,
          returnReferenceId:
              'RETURN_${billId}_${DateTime.now().millisecondsSinceEpoch}',
          notes: notes ?? 'Return for bill: $billId',
        );

        if (!returned) {
          debugPrint(
            '[Integration] Warning: FIFO return failed for ${returnItem.productName}',
          );
        }

        // 2. Increment ProductEntity.currentStock
        await _incrementProductStock(
          returnItem.productId,
          stockQty,
        );

        totalRefundAmount +=
            returnItem.sellingPrice * returnItem.returnQuantity;
      }

      // 3. Update BillEntity with return info. The split below needs what the
      // customer really paid, so the bill is first matched with the ledger.
      final payerId = billForGuard.customerId?.trim() ?? '';
      if (payerId.isNotEmpty) {
        await CustomerTransactionOfflineController.instance
            .reconcileBillBalancesFromLedger(payerId);
      }
      final bill = await _billController.getBillById(billLocalId);
      var customerRefund = totalRefundAmount;
      var cashRefund = totalRefundAmount;
      var clearedPending = 0.0;
      if (bill != null) {
        // Update return quantities on bill items (match line id first, then product).
        final remainingReturns = List<ReturnItemDetail>.from(returnItems);
        final keys = BillItemEmbedded.lineKeys(bill.items, bill.id);
        final updatedItems = bill.items.indexed.map((entry) {
          final (index, item) = entry;
          final matchIndex = remainingReturns.indexWhere((ri) {
            if (ri.returnQuantity <= 0) return false;
            final itemKey = item.itemId ?? '';
            final lineId = ri.billItemId ?? ri.itemId;
            if (keys.contains(lineId)) return lineId == keys[index];
            if (lineId != null && lineId.isNotEmpty && itemKey.isNotEmpty) {
              return lineId == itemKey;
            }
            return ri.productId == item.productId;
          });
          if (matchIndex < 0) return item;

          final returnItem = remainingReturns.removeAt(matchIndex);
          return item.copyWith(
            returnedQuantity: item.returnedQuantity + returnItem.returnQuantity,
          );
        }).toList();

        // Check if all items are fully returned
        final allReturned = updatedItems.every(
          (item) => item.returnedQuantity >= item.quantity,
        );

        // Refund = list return × charge ratio of the line (excludes labour).
        customerRefund = 0;
        for (final returnItem in returnItems) {
          if (returnItem.returnQuantity <= 0) continue;
          customerRefund +=
              returnItem.returnQuantity *
              returnItem.sellingPrice *
              bill.chargeRatioOf(returnItem.productId);
        }
        // Settle the refund: pending is cleared first and only what the bill
        // really received is paid back in cash. Only the cleared part changes
        // the customer's ledger (a paid-back amount never reduces an older
        // pending balance).
        final priorReturned = bill.returnedValue;
        final settlement = ReturnSettlement.forBill(
          refund: customerRefund,
          paid: bill.paidAmount,
          pending: bill.pendingAmount,
          finalAmount: bill.finalAmount,
          priorReturned: priorReturned,
          markedPaid: bill.paymentStatus == BillPaymentStatus.paid,
        );
        cashRefund = settlement.cashRefund;
        clearedPending = settlement.clearedPending;

        final storedPaid = bill.paidAmount + bill.pendingAmount <= 0.009 &&
                bill.paymentStatus == BillPaymentStatus.paid
            ? (bill.finalAmount - priorReturned).clamp(0.0, double.infinity)
            : bill.paidAmount;
        final storedPending = bill.paidAmount + bill.pendingAmount <= 0.009 &&
                bill.paymentStatus != BillPaymentStatus.paid
            ? (bill.finalAmount - priorReturned).clamp(0.0, double.infinity)
            : bill.pendingAmount;
        final pendingAfterReturn = (storedPending - settlement.clearedPending)
            .clamp(0.0, double.infinity)
            .toDouble();
        final paidAfterReturn = (storedPaid - settlement.cashRefund)
            .clamp(0.0, double.infinity)
            .toDouble();
        final paymentStatus = pendingAfterReturn <= 0.009
            ? BillPaymentStatus.paid
            : (paidAfterReturn > 0
                  ? BillPaymentStatus.partiallyPaid
                  : BillPaymentStatus.pending);

        // CDNR uses the latest returnDate; keep earliest only when null so the
        // first partial return is not wiped — subsequent returns advance it.
        final now = DateTime.now();
        final nextReturnDate = bill.returnDate == null
            ? now
            : (now.isAfter(bill.returnDate!) ? now : bill.returnDate);
        await _billController.updateBill(
          id: billLocalId,
          items: updatedItems,
          returnStatus: allReturned,
          returnDate: nextReturnDate,
          pendingAmount: pendingAfterReturn,
          paidAmount: paidAfterReturn,
          paymentStatus: paymentStatus,
        );

        // Ledger: reduce pending by the cleared part only. The row is still
        // written when that part is 0 (fully paid bill) so the history shows
        // the return and the cash that was handed back.
        final customerId = bill.customerId;
        if (customerId != null &&
            customerId.isNotEmpty &&
            customerRefund > 0.009) {
          final billKey = bill.serverId ?? 'local_${bill.id}';
          await CustomerTransactionOfflineController.instance
              .addReturnTransaction(
                customerId: customerId,
                customerName: bill.customerName ?? '',
                amount: settlement.clearedPending,
                billId: billKey,
                description: buildReturnLedgerDescription(
                  billId: '${bill.serverId ?? bill.id}',
                  refundAmount: customerRefund,
                  cashRefund: settlement.cashRefund,
                  clearedPending: settlement.clearedPending,
                ),
              );
        }
      }

      debugPrint('[Integration] Return processed: refund=$customerRefund');

      DashboardRefreshService.instance.notifyInventoryTransactionChanged(
        includeCustomer: true,
      );

      return IntegratedReturnResult.success(
        refundAmount: customerRefund,
        cashRefund: cashRefund,
        clearedPending: clearedPending,
      );
    } catch (e) {
      debugPrint('[Integration] Return failed: $e');
      return IntegratedReturnResult.failure('Failed to process return: $e');
    }
  }

  // ==================== STOCK QUERY HELPERS ====================

  // Get accurate stock for a product from FIFO batches This is the source of truth for stock levels
  Future<double> getAccurateStock(String productId) async {
    return await _fifoService.getAvailableStock(productId);
  }

  // Validate stock availability for bill items.
  // Aggregates quantity per real product id (batch-suffixed keys collapse),
  // and falls back to ProductEntity.currentStock when no FIFO batches exist.
  // Returns productId → user-facing error message.
  Future<Map<String, String>> validateStockForBill(
    List<BillItem> items, {
    bool skipExpiredBatches = false,
  }) async {
    final quantities = <String, double>{};
    final names = <String, String>{};
    for (final item in items) {
      final id = item.productId.split('_batch_').first;
      quantities[id] = (quantities[id] ?? 0) + item.quantity;
      names[id] = item.productName;
    }

    final errors = <String, String>{};
    for (final entry in quantities.entries) {
      final productId = entry.key;
      final requiredQty = entry.value;
      var available = skipExpiredBatches
          ? await _fifoService.getSellableStock(productId)
          : await _fifoService.getAvailableStock(productId);

      // Legacy / no-batch products: use product.currentStock as the ceiling.
      if (available <= 0) {
        final product = await _productController.getProductByServerId(productId);
        if (product != null) {
          available = product.currentStock;
        } else {
          final localId = parseLocalProductId(productId);
          if (localId != null) {
            final local = await _productController.getProductById(localId);
            available = local?.currentStock ?? 0;
          }
        }
      }

      if (available + 0.0005 < requiredQty) {
        final name = names[productId] ?? productId;
        if (available <= 0) {
          errors[productId] =
              'Out of stock! $name has no stock left. Restock before billing.';
        } else {
          final availTxt = available == available.roundToDouble()
              ? available.toInt().toString()
              : available.toStringAsFixed(2);
          final reqTxt = requiredQty == requiredQty.roundToDouble()
              ? requiredQty.toInt().toString()
              : requiredQty.toStringAsFixed(2);
          errors[productId] =
              '$name: only $availTxt in stock, but bill has $reqTxt. Reduce quantity or restock.';
        }
      }
    }
    return errors;
  }

  // Check if a product has sufficient stock
  Future<bool> hasStock(String productId, double requiredQuantity) async {
    return await _fifoService.hasAvailableStock(productId, requiredQuantity);
  }

  // Get all batches for a product (for viewing batch details)
  Future<List<PurchaseBatchEntity>> getProductBatches(
    String productId, {
    bool onlyWithStock = true,
  }) async {
    return await _batchController.getBatchesByProductId(
      productId,
      onlyWithStock: onlyWithStock,
    );
  }

  // Get weighted average cost for a product
  Future<double> getWeightedAverageCost(String productId) async {
    return await _batchController.getWeightedAverageCost(productId);
  }

  // ==================== REPORTING HELPERS ====================

  // Get profit summary for a date range
  Future<Map<String, dynamic>> getProfitSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final totalCOGS = await _fifoService.getTotalCOGS(
      startDate: startDate,
      endDate: endDate,
    );
    final totalRevenue = await _fifoService.getTotalRevenue(
      startDate: startDate,
      endDate: endDate,
    );
    final totalProfit = await _fifoService.getTotalProfit(
      startDate: startDate,
      endDate: endDate,
    );

    return {
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'totalCOGS': totalCOGS,
      'totalRevenue': totalRevenue,
      'totalProfit': totalProfit,
      'profitMargin': totalRevenue > 0
          ? (totalProfit / totalRevenue * 100)
          : 0.0,
    };
  }

  // Get stock movement summary for a product
  Future<Map<String, dynamic>> getStockMovementSummary(
    String productId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return await _fifoService.getStockMovementSummary(
      productId,
      startDate: startDate,
      endDate: endDate,
    );
  }

  // Sync ProductEntity.currentStock with FIFO batch data Use this to fix any stock inconsistencies
  Future<int> syncAllProductStock() async {
    int fixedCount = 0;
    try {
      final allProducts = await _productController.getAllProducts();
      for (final product in allProducts) {
        final productId = product.serverId ?? product.id.toString();
        final fifoStock = await _fifoService.getAvailableStock(productId);

        if (product.currentStock != fifoStock) {
          debugPrint(
            '[Integration] Stock mismatch for ${product.name}: Product=${product.currentStock}, FIFO=$fifoStock. Fixing...',
          );
          await _productController.updateProduct(
            id: product.id,
            currentStock: fifoStock,
          );
          fixedCount++;
        }
      }
      debugPrint(
        '[Integration] Stock sync complete. Fixed: $fixedCount products',
      );
    } catch (e) {
      debugPrint('[Integration] Stock sync failed: $e');
    }
    return fixedCount;
  }

  // ==================== PRIVATE HELPERS ====================

  // Decrement product stock by server ID or local ID
  Future<void> _decrementProductStock(
    String productId,
    double quantity,
  ) async {
    final isValidServerId =
        productId.isNotEmpty &&
        !productId.startsWith('local_') &&
        productId.length >= 10;

    if (isValidServerId) {
      await _productController.decrementStock(productId, quantity);
    } else {
      final localId = parseLocalProductId(productId);
      if (localId != null) {
        final entity = await _productController.getProductById(localId);
        if (entity != null) {
          final newStock =
              (entity.currentStock - quantity).clamp(0.0, double.maxFinite);
          await _productController.updateProduct(
            id: entity.id,
            currentStock: newStock,
          );
        }
      }
    }
  }

  // Increment product stock by server ID or local ID
  Future<void> _incrementProductStock(
    String productId,
    double quantity,
  ) async {
    final isValidServerId =
        productId.isNotEmpty &&
        !productId.startsWith('local_') &&
        productId.length >= 10;

    if (isValidServerId) {
      await _productController.incrementStock(productId, quantity);
    } else {
      final localId = parseLocalProductId(productId);
      if (localId != null) {
        final entity = await _productController.getProductById(localId);
        if (entity != null) {
          final newStock = entity.currentStock + quantity;
          await _productController.updateProduct(
            id: entity.id,
            currentStock: newStock,
          );
        }
      }
    }
  }
}

// ==================== RESULT CLASSES ====================

// Result of an integrated purchase operation
class IntegratedPurchaseResult {
  final bool success;
  final String? errorMessage;
  final int? purchaseEntityId;
  final PurchaseBatchEntity? batchEntity;
  final dynamic ledgerEntity;

  IntegratedPurchaseResult({
    required this.success,
    this.errorMessage,
    this.purchaseEntityId,
    this.batchEntity,
    this.ledgerEntity,
  });

  factory IntegratedPurchaseResult.success({
    required int purchaseEntityId,
    required PurchaseBatchEntity batchEntity,
    required dynamic ledgerEntity,
  }) {
    return IntegratedPurchaseResult(
      success: true,
      purchaseEntityId: purchaseEntityId,
      batchEntity: batchEntity,
      ledgerEntity: ledgerEntity,
    );
  }

  factory IntegratedPurchaseResult.failure(String message) {
    return IntegratedPurchaseResult(success: false, errorMessage: message);
  }
}

// Result of an integrated bill/sale operation
class IntegratedBillResult {
  final bool success;
  final String? errorMessage;
  final BillEntity? billEntity;
  final String? billId;
  final double totalCOGS;
  final double totalRevenue;
  final double totalProfit;
  final List<ConsumedBatchInfo> consumedBatches;

  IntegratedBillResult({
    required this.success,
    this.errorMessage,
    this.billEntity,
    this.billId,
    this.totalCOGS = 0.0,
    this.totalRevenue = 0.0,
    this.totalProfit = 0.0,
    this.consumedBatches = const [],
  });

  factory IntegratedBillResult.success({
    required BillEntity billEntity,
    required String billId,
    required double totalCOGS,
    required double totalRevenue,
    required double totalProfit,
    required List<ConsumedBatchInfo> consumedBatches,
  }) {
    return IntegratedBillResult(
      success: true,
      billEntity: billEntity,
      billId: billId,
      totalCOGS: totalCOGS,
      totalRevenue: totalRevenue,
      totalProfit: totalProfit,
      consumedBatches: consumedBatches,
    );
  }

  factory IntegratedBillResult.failure(String message) {
    return IntegratedBillResult(success: false, errorMessage: message);
  }
}

// Result of an integrated return operation
class IntegratedReturnResult {
  final bool success;
  final String? errorMessage;
  /// Value of the returned goods charged to the customer.
  final double refundAmount;

  /// Paid money handed back to the customer.
  final double cashRefund;

  /// Part of the refund taken off the customer's pending amount.
  final double clearedPending;

  IntegratedReturnResult({
    required this.success,
    this.errorMessage,
    this.refundAmount = 0.0,
    this.cashRefund = 0.0,
    this.clearedPending = 0.0,
  });

  factory IntegratedReturnResult.success({
    required double refundAmount,
    double? cashRefund,
    double clearedPending = 0.0,
  }) {
    return IntegratedReturnResult(
      success: true,
      refundAmount: refundAmount,
      cashRefund: cashRefund ?? refundAmount,
      clearedPending: clearedPending,
    );
  }

  factory IntegratedReturnResult.failure(String message) {
    return IntegratedReturnResult(success: false, errorMessage: message);
  }
}

// Detail for a return item
class ReturnItemDetail {
  final String productId;
  final String productName;
  final String companyName;
  final String modelName;
  /// Exact qty returned (may be fractional for kg/ltr).
  final double returnQuantity;
  final double costPrice;
  final double sellingPrice;
  final String batchId;
  final int? localBatchId;
  /// Bill line id — prefer this when matching so duplicate products don't collide.
  final String? billItemId;
  /// Stable line id from the bill item (avoids wrong row when product repeats).
  final String? itemId;

  ReturnItemDetail({
    required this.productId,
    required this.productName,
    this.companyName = '',
    this.modelName = '',
    required this.returnQuantity,
    required this.costPrice,
    required this.sellingPrice,
    required this.batchId,
    this.localBatchId,
    this.billItemId,
    this.itemId,
  });

  @Deprecated('FIFO now accepts double; use returnQuantity directly')
  int get stockQuantityInt {
    if (returnQuantity <= 0) return 0;
    if (returnQuantity < 1) return 1;
    return returnQuantity.round();
  }
}
