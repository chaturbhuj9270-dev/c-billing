import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:c_billing/features/billing/domain/utils/bill_replacement.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/domain/sale_return_math.dart';
import '../../../customer/offline/controllers/customer_offline_controller.dart';
import '../../../inventory_management/offline/controllers/purchase_offline_controller.dart';
import '../../../inventory_management/offline/entities/purchase_batch_entity.dart';
import '../../../inventory_management/domain/utils/purchase_batch_gst_link.dart';
import '../../../inventory_management/domain/utils/purchase_totals_math.dart';
import '../../../inventory_management/offline/entities/purchase_entity.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../../event_order/domain/entities/event_order.dart';
import '../../../event_order/domain/utils/event_order_math.dart';
import '../../../expense/domain/expense_math.dart';
import '../../../inventory_management/offline/entities/stock_ledger_entity.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository_interface.dart';

// Ultra-fast local dashboard datasource All calculations are from local DB - instant, offline-capable, and accurate. Key fixes over the old Firebase datasource: 1. Returns are pro...
class DashboardLocalDataSource {
  static DashboardLocalDataSource? _instance;

  DashboardLocalDataSource._();

  static DashboardLocalDataSource get instance {
    _instance ??= DashboardLocalDataSource._();
    return _instance!;
  }

  // Fetch dashboard summary from local DB All calculations are local - typically completes in < 5ms
  Future<DashboardSummary> fetchDashboardSummary({
    required DashboardParams params,
  }) async {
    final stopwatch = Stopwatch()..start();
    final (startDate, endDate) = params.getDateRange();

    // Read once and shared: stock and purchases need the same batches, pending
    // and order figures the same orders.
    final db = LocalDatabase.instance.db;
    final batches = db.loadBatches();
    final eventOrders = db.loadEventOrders();

    // Purchases and purchase returns use the same batch/invoice links.
    final linkedInvoices = _linkedPurchaseInvoices(batches);

    // Execute ALL local queries in parallel for maximum speed
    final results = await Future.wait([
      // Counts - instant from the local database (0-5)
      CustomerOfflineController.instance.getTotalCount(),
      ProductOfflineController.instance.getTotalCount(),
      SupplierOfflineController.instance.getTotalCount(),
      CompanyOfflineController.instance.getTotalCount(),
      BillOfflineController.instance.getTotalCount(),
      PurchaseOfflineController.instance.getTotalCount(),
      // Period-specific data (6-8)
      _getSalesDataForPeriod(startDate, endDate),
      _getPurchaseDataForPeriod(startDate, endDate, linkedInvoices),
      _getStockDataFromBatches(batches),
      // All-time pending AR matching customer page (9)
      _getTotalPendingAmount(eventOrders),
      // Event/Order data booked in the filter period (10)
      _getEventOrderData(startDate, endDate, eventOrders),
      // Purchase returns from stock ledger (11)
      _getPurchaseReturnData(startDate, endDate, linkedInvoices),
      // Filter-scoped cash collections from payment ledger (12)
      _getCollectedAmountForPeriod(startDate, endDate),
      // Shop expenses dated inside the filter period (13)
      _getExpenseData(startDate, endDate),
    ]);

    // Extract counts
    final customersCount = results[0] as int;
    final productsCount = results[1] as int;
    final suppliersCount = results[2] as int;
    final companiesCount = results[3] as int;
    final billsCount = results[4] as int;
    final purchasesCount = results[5] as int;

    // Extract sales data (with returns properly deducted)
    final salesData = results[6] as _SalesResult;

    // Extract purchase data
    final purchaseData = results[7] as _PurchaseResult;

    // Extract stock data (from batches)
    final stockData = results[8] as _StockResult;

    // Extract pending amount
    final totalPendingAmount = results[9] as double;

    // Extract event/order data
    final eventOrderData = results[10] as _EventOrderResult;

    // Extract purchase return data from stock ledger
    final purchaseReturnData = results[11] as _PurchaseReturnResult;

    final expenseData = results[13] as ExpenseFigures;

    // Money received in the period: ledger payments + advances taken on
    // events/orders booked in the period. Advances are not ledger rows (the
    // customer's pending already carries the event due), so nothing is
    // counted twice.
    final totalCollectedAmount =
        (results[12] as double) + eventOrderData.totalAdvance;

    // Net Sales = per-bill SaleReturnMath.netSales (invoices only; events/orders
    // have their own card so the sales-after-returns rules stay untouched).
    final netSales = salesData.netSales;

    // Profit = Revenue from sold (non-returned) items - Cost of sold
    // (non-returned) items, plus the margin of events/orders booked in the
    // period (service charges + product margin).
    final profit = salesData.netProfit + eventOrderData.profit;
    final revenueBase = netSales + eventOrderData.totalAmount;
    final profitPercentage =
        revenueBase > 0 ? (profit / revenueBase) * 100 : 0.0;

    stopwatch.stop();
    debugPrint(
      '[DashboardLocal] Data loaded in ${stopwatch.elapsedMicroseconds}μs '
      '(${stopwatch.elapsedMilliseconds}ms) | '
      'GrossSales: ${salesData.grossSales.toStringAsFixed(0)}, '
      'Returns: ${salesData.totalReturns.toStringAsFixed(0)}, '
      'NetSales: ${netSales.toStringAsFixed(0)}, '
      'Profit: ${profit.toStringAsFixed(0)}, '
      'Events/Orders: ${eventOrderData.totalCount}',
    );

    return DashboardSummary(
      invoicesCount: billsCount,
      clientsCount: customersCount,
      productsCount: productsCount,
      suppliersCount: suppliersCount,
      purchasesCount: purchasesCount,
      companiesCount: companiesCount,
      totalSales: salesData.grossSales,
      totalBillsCount: salesData.billCount,
      totalItemsSold: salesData.totalItemsSold,
      totalReturns: salesData.totalReturns,
      totalReturnedItems: salesData.totalReturnedItems,
      netSales: netSales,
      totalPurchases: purchaseData.totalAmount,
      purchaseOrders: purchaseData.orderCount,
      purchaseQty: purchaseData.totalQty,
      totalPurchaseReturns: purchaseReturnData.totalAmount,
      purchaseReturnCount: purchaseReturnData.returnCount,
      profit: profit,
      profitPercentage: profitPercentage,
      stockValue: stockData.stockValue,
      lowStockCount: stockData.lowStockCount,
      totalCollectedAmount: totalCollectedAmount,
      periodPendingAmount:
          salesData.periodPending +
          (eventOrderData.totalPending > 0 ? eventOrderData.totalPending : 0),
      totalPendingAmount: totalPendingAmount,
      totalEventOrders: eventOrderData.totalCount,
      upcomingEvents: eventOrderData.upcomingEvents,
      pendingOrders: eventOrderData.pendingOrders,
      eventOrdersAmount: eventOrderData.totalAmount,
      eventOrdersAdvance: eventOrderData.totalAdvance,
      eventOrdersPending: eventOrderData.totalPending,
      eventOrdersProfit: eventOrderData.profit,
      totalExpenses: expenseData.total,
      expenseCount: expenseData.count,
      lastUpdated: DateTime.now(),
      isFromCache: false,
    );
  }

  // Create a reactive stream that emits new DashboardSummary whenever bills, purchases, or batches change in the local DB. Uses table update watches + debounce to avoid excessive re...
  // Emits only after a change; the caller loads the first figures itself.
  // [wanted] is asked before each calculation, so figures that would not be
  // shown are not worked out (this runs on the UI isolate after every bill).
  Stream<DashboardSummary> watchDashboardSummary({
    required DashboardParams params,
    bool Function()? wanted,
  }) {
    late StreamController<DashboardSummary> controller;
    // Per-stream state to avoid shared-singleton race conditions
    Timer? localDebounceTimer;
    final localSubs = <StreamSubscription>[];

    controller = StreamController<DashboardSummary>(
      onListen: () {
        // Watch local tables for changes - uses local timer
        void onCollectionChanged() {
          localDebounceTimer?.cancel();
          localDebounceTimer = Timer(
            const Duration(milliseconds: 150),
            () async {
              if (wanted != null && !wanted()) return;
              try {
                final updated = await fetchDashboardSummary(params: params);
                if (!controller.isClosed) {
                  controller.add(updated);
                }
              } catch (e) {
                debugPrint('[DashboardLocal] Error in watch update: $e');
              }
            },
          );
        }

        // Watch ALL relevant collections for complete real-time updates Bills, purchases, and batches for financial data
        final db = LocalDatabase.instance.db;
        void watchTable(ResultSetImplementation<dynamic, dynamic> table) {
          localSubs.add(
            db
                .tableUpdates(TableUpdateQuery.onTable(table))
                .listen((_) => onCollectionChanged()),
          );
        }

        watchTable(db.billRecords);
        watchTable(db.purchaseRecords);
        watchTable(db.purchaseBatchRecords);
        watchTable(db.customerRecords);
        watchTable(db.productRecords);
        watchTable(db.supplierRecords);
        watchTable(db.companyRecords);
        watchTable(db.eventOrderRecords);
        watchTable(db.expenseRecords);
        watchTable(db.stockLedgerRecords);
        watchTable(db.customerTransactionRecords);
      },
      onCancel: () {
        localDebounceTimer?.cancel();
        for (final sub in localSubs) {
          sub.cancel();
        }
        localSubs.clear();
        controller.close();
      },
    );

    return controller.stream;
  }

  // ==================== SALES CALCULATION ====================

  // Calculate sales metrics for the given period. CORRECTLY handles: - Partial/full returns (deducts returnedQuantity from sold quantity) - Discount proportioning per item - Profit...
  Future<_SalesResult> _getSalesDataForPeriod(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final bills = await BillOfflineController.instance.getBillsByDateRange(
      startDate ?? DateTime(2000),
      endDate ?? DateTime.now().add(const Duration(days: 1)),
    );

    double grossSales = 0;
    double totalReturns = 0;
    double netSales = 0;
    double netProfit = 0;
    double periodPending = 0;
    int totalItemsSold = 0;
    int totalReturnedItems = 0;

    for (final bill in bills) {
      // Gross sales = sum of finalAmount (already includes discount)
      grossSales += bill.finalAmount;
      // Outstanding still owed on invoices in this filter window.
      if (bill.pendingAmount > 0) {
        periodPending += bill.pendingAmount;
      }

      // Same returned value as processReturn / the customer ledger.
      final returned = bill.returnedValue;
      totalReturns += returned;
      netSales += SaleReturnMath.netSales(
        finalAmount: bill.finalAmount,
        returnedValue: returned,
      );

      for (final item in bill.items) {
        final qty = item.quantity;
        final returnedQty = item.returnedQuantity;
        final netSoldQty = qty - returnedQty;
        final sellingPrice = item.sellingPrice;
        final purchasePrice = item.purchasePrice;

        totalItemsSold += qty.round(); // Round for dashboard display
        totalReturnedItems += returnedQty
            .round(); // Round for dashboard display

        // Profit still uses net sold qty × charge ratio (discount/tax only).
        final netRevenue = 
            netSoldQty * sellingPrice * bill.chargeRatioOf(item.productId);
        final netCost = netSoldQty * purchasePrice;
        netProfit += (netRevenue - netCost);
      }
    }

    return _SalesResult(
      grossSales: grossSales,
      totalReturns: totalReturns,
      netSales: netSales,
      netProfit: netProfit,
      periodPending: periodPending,
      billCount: bills.length,
      totalItemsSold: totalItemsSold,
      totalReturnedItems: totalReturnedItems,
    );
  }

  // Cash / UPI / bank collections received in the filter period (payment ledger).
  // Uses transaction date — not bill date — so late collections count in the
  // period they were actually received.
  Future<double> _getCollectedAmountForPeriod(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final start = startDate ?? DateTime(2000);
    final end = endDate ?? DateTime.now().add(const Duration(days: 1));
    final transactions = await LocalDatabase.instance.db.loadPaymentsInDateRange(
      start,
      end,
    );
    double total = 0;
    for (final tx in transactions) {
      // Return credit used for replaced products is not new money.
      if (BillReplacement.isCreditRow(tx.description)) continue;
      if (tx.amount > 0) total += tx.amount;
    }
    return total;
  }

  // ==================== PURCHASE CALCULATION ====================

  // Purchase totals via PurchaseTotalsMath display lines (same as Purchase
  // page TOTAL VALUE): linked invoice grand total, GST included when applied.
  Future<_PurchaseResult> _getPurchaseDataForPeriod(
    DateTime? startDate,
    DateTime? endDate,
    Future<_LinkedInvoices> linkedInvoices,
  ) async {
    final start = startDate ?? DateTime(2000);
    final end = endDate ?? DateTime.now().add(const Duration(days: 1));
    final linked = await linkedInvoices;
    final batches = linked.batches.where((batch) {
      return !batch.purchaseDate.isBefore(start) &&
          !batch.purchaseDate.isAfter(end);
    });

    final totalAmount = PurchaseTotalsMath.sumDisplayLineTotals(
      batches.map(
        (batch) => PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: batch.quantityPurchased,
          purchasePrice: batch.purchasePrice,
          invoiceTotalAmount: linked.invoices[batch.id]?.displayTotalAmount,
        ),
      ),
    );
    double totalQty = 0;
    var orderCount = 0;
    for (final batch in batches) {
      totalQty += batch.quantityPurchased;
      orderCount++;
    }

    return _PurchaseResult(
      totalAmount: totalAmount,
      orderCount: orderCount,
      totalQty: totalQty,
    );
  }

  /// All non-deleted batches linked to invoices the same way as the Purchase page.
  Future<_LinkedInvoices> _linkedPurchaseInvoices(
    Future<List<PurchaseBatchEntity>> allBatches,
  ) async {
    // Same rows and order as PurchaseBatchOfflineController.getAllBatches.
    final batches = (await allBatches)
        .where((batch) => batch.syncStatus != BatchSyncStatus.deleted)
        .toList()
      ..sort((a, b) => a.purchaseDate.compareTo(b.purchaseDate));
    final purchases = await PurchaseOfflineController.instance.getAllPurchases();
    return (
      batches: batches,
      invoices: linkPurchasesToBatches(batches: batches, purchases: purchases),
    );
  }

  // ==================== PURCHASE RETURN CALCULATION ====================

  // Calculate purchase return totals from stock ledger PURCHASE_RETURN entries. These entries are created by PurchaseReturnService when returning stock to suppliers.
  Future<_PurchaseReturnResult> _getPurchaseReturnData(
    DateTime? startDate,
    DateTime? endDate,
    Future<_LinkedInvoices> linkedInvoices,
  ) async {
    final start = startDate ?? DateTime(2000);
    final end = endDate ?? DateTime.now().add(const Duration(days: 1));

    // Query all PURCHASE_RETURN entries, then filter by date in-memory to avoid complex local database filter chain issues
    final allReturnEntries = (await LocalDatabase.instance.db.loadLedgerMatching(
              types: const {LedgerTransactionType.PURCHASE_RETURN},
            ))
        .where(
          (entry) =>
              entry.ledgerType == LedgerTransactionType.PURCHASE_RETURN &&
              entry.syncStatus != LedgerSyncStatus.deleted,
        )
        .toList();
    final linked = await linkedInvoices;
    final batchesById = {
      for (final batch in linked.batches) batch.id: batch,
    };

    double totalAmount = 0;
    double totalQty = 0;
    final returnIds = <String>{};

    for (final entry in allReturnEntries) {
      // Apply date filter in-memory for reliability
      if (entry.transactionDate.isBefore(start) ||
          entry.transactionDate.isAfter(end)) {
        continue;
      }
      final batch = _batchForReturn(entry, batchesById, linked.batches);
      final invoice = batch == null ? null : linked.invoices[batch.id];
      totalAmount += PurchaseTotalsMath.displayReturnAmount(
        returnedQuantity: entry.quantity,
        exclusiveTotalCost: entry.totalCost,
        purchasedQuantity: batch?.quantityPurchased ?? 0,
        invoiceTotalAmount: invoice?.displayTotalAmount,
      );
      totalQty += entry.quantity;
      if (entry.referenceId.isNotEmpty) {
        returnIds.add(entry.referenceId);
      }
    }

    debugPrint(
      '[DashboardLocal] PurchaseReturns: ${allReturnEntries.length} total entries, '
      '${returnIds.length} in period, amount: ${totalAmount.toStringAsFixed(0)}, qty: $totalQty',
    );

    return _PurchaseReturnResult(
      totalAmount: totalAmount,
      totalQty: totalQty,
      returnCount: returnIds.length,
    );
  }

  PurchaseBatchEntity? _batchForReturn(
    StockLedgerEntity entry,
    Map<int, PurchaseBatchEntity> batchesById,
    List<PurchaseBatchEntity> batches,
  ) {
    final localId = entry.localBatchId;
    if (localId != null && batchesById.containsKey(localId)) {
      return batchesById[localId];
    }
    final raw = entry.batchId.trim();
    if (raw.startsWith('local_')) {
      final parsed = int.tryParse(raw.substring('local_'.length));
      if (parsed != null) return batchesById[parsed];
    }
    if (raw.isEmpty) return null;
    for (final batch in batches) {
      if (batch.serverId == raw) return batch;
    }
    return null;
  }

  // ==================== STOCK CALCULATION ====================

  // Stock value from BATCHES (not product-level currentStock). Sum of (quantityRemaining × purchasePrice) for all unconsumed batches. This is the accurate FIFO-based stock valuation.
  Future<_StockResult> _getStockDataFromBatches(
    Future<List<PurchaseBatchEntity>> allBatches,
  ) async {
    final batches = (await allBatches)
        .where(
          (batch) =>
              !batch.isConsumed &&
              batch.syncStatus != BatchSyncStatus.deleted,
        )
        .toList();

    double stockValue = 0;
    int lowStockCount = 0;

    // Track per-product remaining stock for low stock detection
    final productStockMap = <String, double>{};

    for (final batch in batches) {
      stockValue += batch.quantityRemaining * batch.purchasePrice;

      // Accumulate total remaining stock per product
      productStockMap[batch.productId] =
          (productStockMap[batch.productId] ?? 0.0) + batch.quantityRemaining;
    }

    // Count products with low stock (> 0 but < 10)
    for (final entry in productStockMap.entries) {
      if (entry.value > 0 && entry.value < 10) {
        lowStockCount++;
      }
    }

    return _StockResult(stockValue: stockValue, lowStockCount: lowStockCount);
  }

  // ==================== PENDING AMOUNTS ====================

  // Total pending = exact sum of what customer list page shows per customer. Per customer: entity.currentPendingAmount + event order remaining for that customer. This mirrors enhanc...
  Future<double> _getTotalPendingAmount(
    Future<List<EventOrderEntity>> eventOrders,
  ) async {
    // 1. Get all customers
    final customers = (await LocalDatabase.instance.db.loadCustomers())
        .where((customer) => !customer.isDeleted)
        .toList();

    // 2. Build event pending map per customer (same as enhanced_customer_page)
    final allOrders = (await eventOrders)
        .where((order) => order.syncStatus != EventOrderSyncStatus.deleted)
        .toList();

    final eventPendingByCustomer = <String, double>{};
    for (final order in allOrders) {
      final custId = order.customerId;
      if (custId == null || custId.isEmpty) continue;
      if (order.status == OrderStatus.cancelled.index ||
          order.status == OrderStatus.convertedToBill.index) {
        continue;
      }
      eventPendingByCustomer[custId] =
          (eventPendingByCustomer[custId] ?? 0.0) + order.remainingAmount;
    }

    // 3. Sum per-customer pending (same formula as _entityToMap)
    double total = 0;
    for (final customer in customers) {
      final customerPending =
          customer.currentPendingAmount +
          (eventPendingByCustomer[customer.serverId] ?? 0.0) +
          (eventPendingByCustomer['local_${customer.id}'] ?? 0.0);
      if (customerPending > 0) {
        total += customerPending;
      }
    }

    return total;
  }

  // ==================== EXPENSES ====================

  // Shop expenses dated inside the filter period. Expenses are the shop's own
  // spending (never a customer ledger row); they are shown as their own card
  // and subtracted only in "Profit after expenses", so Profit keeps its meaning.
  Future<ExpenseFigures> _getExpenseData(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final db = LocalDatabase.instance.db;
    final expenses = (startDate != null && endDate != null)
        ? await db.loadExpensesInDateRange(startDate, endDate)
        : await db.loadActiveExpenses();
    return ExpenseMath.summarize(expenses, start: startDate, end: endDate);
  }

  // ==================== EVENT ORDER CALCULATION ====================

  // Event/order figures. Amounts (booked, advance, due, profit) cover orders
  // BOOKED (createdAt) inside the filter period, so an event added today shows
  // under Today at once. Counts of upcoming events / open orders are all-time.
  // Cancelled orders and orders converted to a bill are skipped everywhere
  // (EventOrderMath.countsInBooks): a converted order is already a bill.
  Future<_EventOrderResult> _getEventOrderData(
    DateTime? startDate,
    DateTime? endDate,
    Future<List<EventOrderEntity>> eventOrders,
  ) async {
    final entities = (await eventOrders)
        .where((order) => order.syncStatus != EventOrderSyncStatus.deleted)
        .where((order) => EventOrderMath.countsInBooksIndex(order.status))
        .toList();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var upcomingEvents = 0;
    var pendingOrders = 0;
    for (final order in entities) {
      final eventDateOnly = DateTime(
        order.eventDate.year,
        order.eventDate.month,
        order.eventDate.day,
      );
      if (!eventDateOnly.isBefore(today)) upcomingEvents++;
      // Not yet delivered (cancelled / converted are already filtered out).
      if (order.status < OrderStatus.delivered.index) pendingOrders++;
    }

    final orders = entities.map((order) => order.toDomain()).toList();

    // Product purchase prices are only needed when an order carries products.
    final priceByProductId = orders.any((order) => order.items.isNotEmpty)
        ? await ProductOfflineController.instance.getPurchasePricesById()
        : const <String, double>{};

    final figures = EventOrderMath.summarize(
      orders,
      start: startDate,
      end: endDate,
      purchasePriceByProductId: priceByProductId,
    );

    return _EventOrderResult(
      totalCount: figures.count,
      upcomingEvents: upcomingEvents,
      pendingOrders: pendingOrders,
      totalAmount: figures.booked,
      totalAdvance: figures.advance,
      totalPending: figures.due,
      profit: figures.profit,
    );
  }

  // Dispose resources - no-op since streams manage their own lifecycle
  void dispose() {
    // Each stream's onCancel handles its own cleanup
  }
}

// ==================== Internal Result Classes ====================

typedef _LinkedInvoices = ({
  List<PurchaseBatchEntity> batches,
  Map<int, PurchaseEntity> invoices,
});

class _SalesResult {
  final double grossSales;
  final double totalReturns;
  final double netSales;
  final double netProfit;
  final double periodPending;
  final int billCount;
  final int totalItemsSold;
  final int totalReturnedItems;

  const _SalesResult({
    required this.grossSales,
    required this.totalReturns,
    required this.netSales,
    required this.netProfit,
    required this.periodPending,
    required this.billCount,
    required this.totalItemsSold,
    required this.totalReturnedItems,
  });
}

class _PurchaseResult {
  final double totalAmount;
  final int orderCount;
  final double totalQty;

  const _PurchaseResult({
    required this.totalAmount,
    required this.orderCount,
    required this.totalQty,
  });
}

class _PurchaseReturnResult {
  final double totalAmount;
  final double totalQty;
  final int returnCount;

  const _PurchaseReturnResult({
    required this.totalAmount,
    required this.totalQty,
    required this.returnCount,
  });
}

class _StockResult {
  final double stockValue;
  final int lowStockCount;

  const _StockResult({required this.stockValue, required this.lowStockCount});
}

class _EventOrderResult {
  final int totalCount;
  final int upcomingEvents;
  final int pendingOrders;
  final double totalAmount;
  final double totalAdvance;
  final double totalPending;
  final double profit;

  const _EventOrderResult({
    required this.totalCount,
    required this.upcomingEvents,
    required this.pendingOrders,
    required this.totalAmount,
    required this.totalAdvance,
    required this.totalPending,
    this.profit = 0,
  });
}
