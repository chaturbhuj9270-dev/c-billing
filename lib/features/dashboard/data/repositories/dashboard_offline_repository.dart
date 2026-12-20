import 'package:flutter/foundation.dart';
import '../models/dashboard_data.dart';
import '../../../billing/domain/sale_return_math.dart';
import '../../../customer/offline/controllers/customer_offline_controller.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../inventory_management/offline/controllers/purchase_offline_controller.dart';
import '../../../inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import '../../../inventory_management/domain/utils/purchase_batch_gst_link.dart';
import '../../../inventory_management/domain/utils/purchase_totals_math.dart';
import '../../../event_order/offline/controllers/event_order_offline_controller.dart';
import '../../../event_order/domain/entities/event_order.dart';
import '../../../event_order/domain/utils/event_order_math.dart';

// Ultra-fast offline-first dashboard repository Uses local database local database for microsecond-level data loading No network calls - all data is from local database
class DashboardOfflineRepository {
  static DashboardOfflineRepository? _instance;

  DashboardOfflineRepository._();

  static DashboardOfflineRepository get instance {
    _instance ??= DashboardOfflineRepository._();
    return _instance!;
  }

  // Fetch dashboard data from local database Returns data in microseconds since all queries are local
  Future<DashboardData> fetchDashboardData({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final stopwatch = Stopwatch()..start();

    // Execute ALL local queries in parallel for maximum speed
    final results = await Future.wait([
      // Counts - instant from the local database
      CustomerOfflineController.instance.getTotalCount(), // 0
      ProductOfflineController.instance.getTotalCount(), // 1
      SupplierOfflineController.instance.getTotalCount(), // 2
      CompanyOfflineController.instance.getTotalCount(), // 3
      BillOfflineController.instance.getTotalCount(), // 4
      PurchaseOfflineController.instance.getTotalCount(), // 5
      // Sales data for period
      _getSalesDataForPeriod(startDate, endDate), // 6
      // Purchase data for period
      _getPurchaseDataForPeriod(startDate, endDate), // 7
      // Stock data
      _getStockData(), // 8
      // Event/Order data for period
      _getEventOrderDataForPeriod(startDate, endDate), // 9
    ]);

    // Extract counts
    final customersCount = results[0] as int;
    final productsCount = results[1] as int;
    final suppliersCount = results[2] as int;
    final companiesCount = results[3] as int;
    final billsCount = results[4] as int;
    final purchasesCount = results[5] as int;

    // Extract sales data
    final salesData = results[6] as Map<String, dynamic>;
    final totalSalesAmount = salesData['totalAmount'] as double;
    final totalBillsCount = salesData['billsCount'] as int;
    final totalItemsSold = salesData['itemsSold'] as int;
    final totalReturns = salesData['totalReturns'] as double;
    final totalPending = salesData['totalPending'] as double;

    // Extract purchase data
    final purchaseData = results[7] as Map<String, dynamic>;
    final totalPurchaseAmount = purchaseData['totalAmount'] as double;
    final totalPurchaseQty = (purchaseData['totalQty'] as num).toDouble();
    final purchaseOrdersCount = purchaseData['ordersCount'] as int;

    // Extract stock data
    final stockData = results[8] as Map<String, dynamic>;
    final stockValue = stockData['stockValue'] as double;
    final lowStockCount = stockData['lowStockCount'] as int;

    // Extract event/order data
    final eventOrderData = results[9] as Map<String, dynamic>;
    final totalEventOrders = eventOrderData['totalCount'] as int;
    final upcomingEvents = eventOrderData['upcomingEvents'] as int;
    final pendingOrders = eventOrderData['pendingOrders'] as int;
    final eventOrdersAmount = eventOrderData['totalAmount'] as double;
    final eventOrdersAdvance = eventOrderData['totalAdvance'] as double;
    final eventOrdersPending = eventOrderData['totalPending'] as double;
    final eventOrdersProfit = eventOrderData['profit'] as double;

    // Calculate profit from net sales (after returns) + event/order profit
    final netSales = totalSalesAmount - totalReturns;
    final billsProfit = salesData['netProfit'] as double;
    final totalProfit = billsProfit + eventOrdersProfit;
    final profitPercentage = (netSales + eventOrdersAmount) > 0
        ? (totalProfit / (netSales + eventOrdersAmount)) * 100
        : 0.0;

    stopwatch.stop();
    debugPrint(
      '[DashboardOffline] Data loaded in ${stopwatch.elapsedMicroseconds}μs (${stopwatch.elapsedMilliseconds}ms)',
    );

    return DashboardData(
      invoicesCount: billsCount,
      clientsCount: customersCount,
      productsCount: productsCount,
      suppliersCount: suppliersCount,
      purchasesCount: purchasesCount,
      companiesCount: companiesCount,
      inventoryCount: productsCount,
      totalSales: totalSalesAmount,
      totalBillsCount: totalBillsCount,
      totalItemsSold: totalItemsSold,
      totalReturns: totalReturns,
      totalReturnedItems: salesData['returnedItems'] as int,
      netSales: netSales,
      totalPurchases: totalPurchaseAmount,
      purchaseOrders: purchaseOrdersCount,
      purchaseQty: totalPurchaseQty,
      profit: totalProfit,
      profitPercentage: profitPercentage,
      stockValue: stockValue,
      lowStockCount: lowStockCount,
      totalPendingAmount: totalPending,
      totalEventOrders: totalEventOrders,
      upcomingEvents: upcomingEvents,
      pendingOrders: pendingOrders,
      eventOrdersAmount: eventOrdersAmount,
      eventOrdersAdvance: eventOrdersAdvance,
      eventOrdersPending: eventOrdersPending,
    );
  }

  // Get sales data for the specified period CORRECTLY handles returns: deducts returnedQuantity from sales and profit
  Future<Map<String, dynamic>> _getSalesDataForPeriod(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final bills = await BillOfflineController.instance.getBillsByDateRange(
      startDate ?? DateTime(2000),
      endDate ?? DateTime.now().add(const Duration(days: 1)),
    );

    double grossAmount = 0;
    double totalReturns = 0;
    double netProfit = 0;
    int itemsSold = 0;
    int returnedItems = 0;
    double totalPending = 0;

    for (final bill in bills) {
      // Gross sales = sum of finalAmount (after discounts)
      grossAmount += bill.finalAmount;

      // Track pending amounts
      totalPending += bill.pendingAmount;

      // Calculate discount ratio for proportional return calculation
      final discountRatio = bill.totalAmount > 0
          ? bill.discountAmount / bill.totalAmount
          : 0.0;
      // Same ratio processReturn / itemChargeRatio uses (excludes labour extras).
      final chargeRatio = bill.itemChargeRatio;
      final returnedAndNet = SaleReturnMath.billReturnedAndNet(
        finalAmount: bill.finalAmount,
        chargeRatio: chargeRatio,
        lines: bill.items.map(
          (item) => (
            sellingPrice: item.sellingPrice,
            returnedQuantity: item.returnedQuantity,
          ),
        ),
      );
      totalReturns += returnedAndNet.returned;

      // Sum up quantities from all items, accounting for returns
      for (final item in bill.items) {
        final qty = item.quantity;
        final returnedQty = item.returnedQuantity;
        final netSoldQty = qty - returnedQty;

        itemsSold += qty.round(); // Round for dashboard display
        returnedItems += returnedQty.round(); // Round for dashboard display

        // Profit from net sold items only (discount-only ratio, unchanged).
        final netRevenue = netSoldQty * item.sellingPrice * (1 - discountRatio);
        final netCost = netSoldQty * item.purchasePrice;
        netProfit += (netRevenue - netCost);
      }
    }

    return {
      'totalAmount': grossAmount,
      'totalReturns': totalReturns,
      'netProfit': netProfit,
      'billsCount': bills.length,
      'itemsSold': itemsSold,
      'returnedItems': returnedItems,
      'totalPending': totalPending,
    };
  }

  // Purchase totals from batches (same PurchaseTotalsMath display lines as
  // Purchase TOTAL VALUE). Period stays on batch purchaseDate. Amount is the
  // linked invoice grand total (GST included when applied), not exclusive COGS.
  Future<Map<String, dynamic>> _getPurchaseDataForPeriod(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final start = startDate ?? DateTime(2000);
    final end = endDate ?? DateTime.now().add(const Duration(days: 1));
    final allBatches = await PurchaseBatchOfflineController.instance
        .getAllBatches(includeConsumed: true);
    final purchases = await PurchaseOfflineController.instance.getAllPurchases();
    final invoices = linkPurchasesToBatches(
      batches: allBatches,
      purchases: purchases,
    );
    final batches = allBatches.where((batch) {
      return !batch.purchaseDate.isBefore(start) &&
          !batch.purchaseDate.isAfter(end);
    });

    final totalAmount = PurchaseTotalsMath.sumDisplayLineTotals(
      batches.map(
        (batch) => PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: batch.quantityPurchased,
          purchasePrice: batch.purchasePrice,
          invoiceTotalAmount: invoices[batch.id]?.displayTotalAmount,
        ),
      ),
    );
    double totalQty = 0;
    var orderCount = 0;
    for (final batch in batches) {
      totalQty += batch.quantityPurchased;
      orderCount++;
    }

    return {
      'totalAmount': totalAmount,
      'ordersCount': orderCount,
      'totalQty': totalQty,
    };
  }

  // Get stock data from products
  Future<Map<String, dynamic>> _getStockData() async {
    final products = await ProductOfflineController.instance.getAllProducts();

    double stockValue = 0;
    int lowStockCount = 0;

    for (final product in products) {
      stockValue += product.currentStock * product.purchasePrice;

      // Check for low stock (below minimum or below 10 if no minimum set)
      final minStock = product.minStockLevel ?? 10;
      if (product.currentStock > 0 && product.currentStock < minStock) {
        lowStockCount++;
      }
    }

    return {'stockValue': stockValue, 'lowStockCount': lowStockCount};
  }

  // Get event/order data for the specified period. Same rules as the dashboard
  // datasource (EventOrderMath): orders booked (createdAt) in the period,
  // cancelled / converted orders skipped, margin = service charges + products.
  Future<Map<String, dynamic>> _getEventOrderDataForPeriod(
    DateTime? startDate,
    DateTime? endDate,
  ) async {
    final entities = await EventOrderOfflineController.instance
        .getAllEventOrders();
    final orders = entities
        .where((order) => EventOrderMath.countsInBooksIndex(order.status))
        .map((order) => order.toDomain())
        .toList();

    // Purchase prices for product margin (server id and local id keys).
    final productPriceMap = <String, double>{};
    if (orders.any((order) => order.items.isNotEmpty)) {
      final products = await ProductOfflineController.instance.getAllProducts();
      for (final product in products) {
        if (product.serverId != null) {
          productPriceMap[product.serverId!] = product.purchasePrice;
        }
        productPriceMap['local_${product.id}'] = product.purchasePrice;
      }
    }

    final now = DateTime.now();
    var upcomingEvents = 0;
    var pendingOrders = 0;
    for (final order in orders) {
      if (order.eventDate.isAfter(now) && order.orderType == OrderType.event) {
        upcomingEvents++;
      }
      if (order.status.index < OrderStatus.delivered.index) pendingOrders++;
    }

    final figures = EventOrderMath.summarize(
      orders,
      start: startDate,
      end: endDate,
      purchasePriceByProductId: productPriceMap,
    );

    return {
      'totalCount': figures.count,
      'upcomingEvents': upcomingEvents,
      'pendingOrders': pendingOrders,
      'totalAmount': figures.booked,
      'totalAdvance': figures.advance,
      'totalPending': figures.due,
      'profit': figures.profit,
    };
  }

  // Get top selling products (by net quantity sold - excluding returns)
  Future<List<Map<String, dynamic>>> getTopSellingProducts({
    int limit = 5,
  }) async {
    final bills = await BillOfflineController.instance.getAllBills();

    // Aggregate sales by product (accounting for returns)
    final productSales = <String, Map<String, dynamic>>{};

    for (final bill in bills) {
      for (final item in bill.items) {
        final productId = item.productId ?? '';
        if (productId.isEmpty) continue;

        // Net sold quantity = quantity - returned quantity
        final netQty = item.quantity - item.returnedQuantity;
        if (netQty <= 0) continue;

        if (!productSales.containsKey(productId)) {
          productSales[productId] = {
            'productId': productId,
            'productName': item.productName ?? 'Unknown',
            'totalQty': 0.0,
            'totalAmount': 0.0,
            'billCount': 0,
          };
        }

        productSales[productId]!['totalQty'] =
            (productSales[productId]!['totalQty'] as double) + netQty;
        productSales[productId]!['totalAmount'] =
            (productSales[productId]!['totalAmount'] as double) +
            (netQty * item.sellingPrice);
        productSales[productId]!['billCount'] =
            (productSales[productId]!['billCount'] as int) + 1;
      }
    }

    // Sort by quantity and take top N
    final sorted = productSales.values.toList()
      ..sort(
        (a, b) => (b['totalQty'] as double).compareTo(a['totalQty'] as double),
      );

    return sorted.take(limit).toList();
  }

  // Get low stock products (products below minimum stock level or below 10 if not set) Uses batch-based stock calculation for accurate real-time stock levels
  Future<List<Map<String, dynamic>>> getLowStockProducts({
    int limit = 5,
  }) async {
    final allProducts = await ProductOfflineController.instance
        .getAllProducts();
    final allBatches = await PurchaseBatchOfflineController.instance
        .getAllBatches(includeConsumed: false);

    // Calculate actual stock from batches for each product
    final Map<String, double> productStockFromBatches = {};
    for (final batch in allBatches) {
      final productId = batch.productId;
      productStockFromBatches[productId] =
          (productStockFromBatches[productId] ?? 0.0) +
          batch.quantityRemaining;
    }

    // Filter products that are low on stock (using batch-based stock)
    final lowStockProducts = <Map<String, dynamic>>[];

    for (final p in allProducts) {
      final productId = p.serverId ?? p.id.toString();
      // Use batch stock if available, otherwise fall back to product's currentStock
      final actualStock = productStockFromBatches[productId] ?? p.currentStock;

      if (actualStock <= 0) continue; // Out of stock shown separately

      final minStock = p.minStockLevel ?? 10; // Default threshold of 10
      if (actualStock < minStock) {
        lowStockProducts.add({
          'id': productId,
          'name': p.name,
          'currentStock': actualStock,
          'minStockLevel': minStock,
          'stockPercent': actualStock / minStock,
        });
      }
    }

    // Sort by urgency (lowest stock percentage first)
    lowStockProducts.sort((a, b) {
      final aPercent = a['stockPercent'] as double;
      final bPercent = b['stockPercent'] as double;
      return aPercent.compareTo(bPercent);
    });

    return lowStockProducts.take(limit).toList();
  }

  // Get customers with pending payments Mirrors enhanced_customer_page._entityToMap: bill pending + event order remaining
  Future<List<Map<String, dynamic>>> getCustomersWithPendingBalance({
    int limit = 5,
  }) async {
    final allCustomers = await CustomerOfflineController.instance
        .getAllCustomers();

    // Build event pending map per customer (same as enhanced_customer_page)
    final allOrders = await EventOrderOfflineController.instance
        .getAllEventOrders();
    final eventPendingMap = <String, double>{};
    for (final order in allOrders) {
      final custId = order.customerId;
      if (custId == null || custId.isEmpty) continue;
      if (order.status == OrderStatus.cancelled.index ||
          order.status == OrderStatus.convertedToBill.index) {
        continue;
      }
      eventPendingMap[custId] =
          (eventPendingMap[custId] ?? 0.0) + order.remainingAmount;
    }

    // Build list with combined pending (same formula as _entityToMap)
    final customersWithPending = <Map<String, dynamic>>[];
    for (final c in allCustomers) {
      final totalPending =
          c.currentPendingAmount +
          (eventPendingMap[c.serverId] ?? 0.0) +
          (eventPendingMap['local_${c.id}'] ?? 0.0);
      if (totalPending > 0) {
        customersWithPending.add({
          'id': c.serverId ?? c.id.toString(),
          'name': c.name,
          'currentPendingAmount': totalPending,
          'mobile': c.mobile,
        });
      }
    }

    // Sort by pending amount descending
    customersWithPending.sort(
      (a, b) => ((b['currentPendingAmount'] as double)).compareTo(
        a['currentPendingAmount'] as double,
      ),
    );

    return customersWithPending.take(limit).toList();
  }

  // Get recent bills with pending amount
  Future<List<Map<String, dynamic>>> getRecentPendingBills({
    int limit = 5,
  }) async {
    final bills = await BillOfflineController.instance.getPendingBills();

    return bills
        .take(limit)
        .map(
          (b) => {
            'id': b.serverId ?? b.id.toString(),
            'customerName': b.customerName ?? 'Unknown',
            'pendingAmount': b.pendingAmount,
            'billDate': b.billDate.toIso8601String(),
            'totalAmount': b.finalAmount,
          },
        )
        .toList();
  }

  // Get upcoming payment dues - pending bills that need collection soonest Returns bills sorted by oldest first (most overdue for collection)
  Future<List<Map<String, dynamic>>> getUpcomingPaymentDues({
    int limit = 5,
  }) async {
    final pendingBills = await BillOfflineController.instance.getPendingBills();

    if (pendingBills.isEmpty) return [];

    // Sort by bill date (oldest first - most urgent to collect)
    final sortedBills = List.of(pendingBills)
      ..sort((a, b) => a.billDate.compareTo(b.billDate));

    return sortedBills.take(limit).map((b) {
      // Calculate days since bill was created
      final daysSinceBill = DateTime.now().difference(b.billDate).inDays;

      return {
        'id': b.serverId ?? b.id.toString(),
        'customerName': b.customerName ?? 'Unknown',
        'customerContact': b.customerContact ?? '',
        'pendingAmount': b.pendingAmount,
        'totalAmount': b.finalAmount,
        'billDate': b.billDate.toIso8601String(),
        'daysPending': daysSinceBill,
        'isOverdue':
            daysSinceBill > 30, // Consider 30 days as overdue threshold
      };
    }).toList();
  }

  // Get upcoming events with customer name and event date
  Future<List<Map<String, dynamic>>> getUpcomingEvents({int limit = 5}) async {
    final upcomingEvents = await EventOrderOfflineController.instance
        .getUpcomingEvents();

    debugPrint(
      '[Dashboard] Raw upcoming events from controller: ${upcomingEvents.length}',
    );
    for (var e in upcomingEvents) {
      debugPrint(
        '  - ${e.orderName}: ${e.customerName}, date: ${e.eventDate}, status: ${e.status}',
      );
    }

    if (upcomingEvents.isEmpty) return [];

    // Sort by event date (nearest first)
    final sortedEvents = List.of(upcomingEvents)
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return sortedEvents.take(limit).map((e) {
      // Calculate days until event (normalize to date only)
      final eventDateOnly = DateTime(
        e.eventDate.year,
        e.eventDate.month,
        e.eventDate.day,
      );
      final daysUntilEvent = eventDateOnly.difference(today).inDays;

      return {
        'id': e.serverId ?? e.id.toString(),
        'orderName': e.orderName.isNotEmpty ? e.orderName : 'Event',
        'customerName': e.customerName.isNotEmpty ? e.customerName : 'Unknown',
        'customerContact': e.customerContact,
        'eventDate': e.eventDate.toIso8601String(),
        'eventLocation': e.eventLocation ?? '',
        'totalAmount': e.totalAmount,
        'advanceAmount': e.advanceAmount,
        'remainingAmount': e.remainingAmount,
        'daysUntil': daysUntilEvent,
        'status': e.status,
      };
    }).toList();
  }
}
