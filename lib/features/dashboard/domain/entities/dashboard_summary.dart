import 'package:equatable/equatable.dart';

// Domain entity representing dashboard summary data This is the core business model for dashboard metrics Key formulas: Net Sales = Total Sales (finalAmount) - Total Returns Profi...
class DashboardSummary extends Equatable {
  final int invoicesCount;
  final int clientsCount;
  final int productsCount;
  final int suppliersCount;
  final int purchasesCount;
  final int companiesCount;

  // Gross sales amount (sum of finalAmount from all bills in period)
  final double totalSales;
  final int totalBillsCount;
  final int totalItemsSold;

  // Total returned amount (returnedQty × sellingPrice, proportional discount applied)
  final double totalReturns;

  // Total returned item count
  final int totalReturnedItems;

  // Net Sales = totalSales - totalReturns
  final double netSales;

  final double totalPurchases;
  final int purchaseOrders;
  final double purchaseQty;

  // Total purchase return amount (sum of quantity × purchasePrice from PURCHASE_RETURN ledger entries)
  final double totalPurchaseReturns;

  // Count of purchase return transactions
  final int purchaseReturnCount;

  // Profit = Net Sales - Purchase Cost of sold (non-returned) items
  final double profit;
  final double profitPercentage;

  // Stock value computed from batch quantityRemaining × purchasePrice
  final double stockValue;
  final int lowStockCount;

  // Money collected in the selected filter period (payment ledger).
  final double totalCollectedAmount;

  // Outstanding on bills whose billDate falls in the selected filter period.
  final double periodPendingAmount;

  // All-time customer AR (bills + open event remaining) — matches customer page.
  final double totalPendingAmount;

  // Event/Order tracking fields Total count of all events and orders
  final int totalEventOrders;

  // Count of upcoming events (event date in future)
  final int upcomingEvents;

  // Count of pending orders (not delivered/cancelled)
  final int pendingOrders;

  // Total amount from all events/orders
  final double eventOrdersAmount;

  // Total advance collected
  final double eventOrdersAdvance;

  // Total pending/remaining amount
  final double eventOrdersPending;

  // Service charges + product margin of the events/orders booked in the period
  // (already included in [profit]).
  final double eventOrdersProfit;

  // Shop expenses dated inside the selected period (not deleted) and how many.
  final double totalExpenses;
  final int expenseCount;

  final DateTime lastUpdated;
  final bool isFromCache;

  const DashboardSummary({
    this.invoicesCount = 0,
    this.clientsCount = 0,
    this.productsCount = 0,
    this.suppliersCount = 0,
    this.purchasesCount = 0,
    this.companiesCount = 0,
    this.totalSales = 0,
    this.totalBillsCount = 0,
    this.totalItemsSold = 0,
    this.totalReturns = 0,
    this.totalReturnedItems = 0,
    this.netSales = 0,
    this.totalPurchases = 0,
    this.purchaseOrders = 0,
    this.purchaseQty = 0,
    this.totalPurchaseReturns = 0,
    this.purchaseReturnCount = 0,
    this.profit = 0,
    this.profitPercentage = 0,
    this.stockValue = 0,
    this.lowStockCount = 0,
    this.totalCollectedAmount = 0,
    this.periodPendingAmount = 0,
    this.totalPendingAmount = 0,
    this.totalEventOrders = 0,
    this.upcomingEvents = 0,
    this.pendingOrders = 0,
    this.eventOrdersAmount = 0,
    this.eventOrdersAdvance = 0,
    this.eventOrdersPending = 0,
    this.eventOrdersProfit = 0,
    this.totalExpenses = 0,
    this.expenseCount = 0,
    required this.lastUpdated,
    this.isFromCache = false,
  });

  // Empty dashboard summary for initial state
  static DashboardSummary get empty =>
      DashboardSummary(lastUpdated: DateTime.now(), isFromCache: false);

  // Check if data is stale (older than threshold)
  bool isStale({Duration threshold = const Duration(minutes: 5)}) {
    return DateTime.now().difference(lastUpdated) > threshold;
  }

  DashboardSummary copyWith({
    int? invoicesCount,
    int? clientsCount,
    int? productsCount,
    int? suppliersCount,
    int? purchasesCount,
    int? companiesCount,
    double? totalSales,
    int? totalBillsCount,
    int? totalItemsSold,
    double? totalReturns,
    int? totalReturnedItems,
    double? netSales,
    double? totalPurchases,
    int? purchaseOrders,
    double? purchaseQty,
    double? totalPurchaseReturns,
    int? purchaseReturnCount,
    double? profit,
    double? profitPercentage,
    double? stockValue,
    int? lowStockCount,
    double? totalCollectedAmount,
    double? periodPendingAmount,
    double? totalPendingAmount,
    int? totalEventOrders,
    int? upcomingEvents,
    int? pendingOrders,
    double? eventOrdersAmount,
    double? eventOrdersAdvance,
    double? eventOrdersPending,
    double? eventOrdersProfit,
    double? totalExpenses,
    int? expenseCount,
    DateTime? lastUpdated,
    bool? isFromCache,
  }) {
    return DashboardSummary(
      invoicesCount: invoicesCount ?? this.invoicesCount,
      clientsCount: clientsCount ?? this.clientsCount,
      productsCount: productsCount ?? this.productsCount,
      suppliersCount: suppliersCount ?? this.suppliersCount,
      purchasesCount: purchasesCount ?? this.purchasesCount,
      companiesCount: companiesCount ?? this.companiesCount,
      totalSales: totalSales ?? this.totalSales,
      totalBillsCount: totalBillsCount ?? this.totalBillsCount,
      totalItemsSold: totalItemsSold ?? this.totalItemsSold,
      totalReturns: totalReturns ?? this.totalReturns,
      totalReturnedItems: totalReturnedItems ?? this.totalReturnedItems,
      netSales: netSales ?? this.netSales,
      totalPurchases: totalPurchases ?? this.totalPurchases,
      purchaseOrders: purchaseOrders ?? this.purchaseOrders,
      purchaseQty: purchaseQty ?? this.purchaseQty,
      totalPurchaseReturns: totalPurchaseReturns ?? this.totalPurchaseReturns,
      purchaseReturnCount: purchaseReturnCount ?? this.purchaseReturnCount,
      profit: profit ?? this.profit,
      profitPercentage: profitPercentage ?? this.profitPercentage,
      stockValue: stockValue ?? this.stockValue,
      lowStockCount: lowStockCount ?? this.lowStockCount,
      totalCollectedAmount:
          totalCollectedAmount ?? this.totalCollectedAmount,
      periodPendingAmount: periodPendingAmount ?? this.periodPendingAmount,
      totalPendingAmount: totalPendingAmount ?? this.totalPendingAmount,
      totalEventOrders: totalEventOrders ?? this.totalEventOrders,
      upcomingEvents: upcomingEvents ?? this.upcomingEvents,
      pendingOrders: pendingOrders ?? this.pendingOrders,
      eventOrdersAmount: eventOrdersAmount ?? this.eventOrdersAmount,
      eventOrdersAdvance: eventOrdersAdvance ?? this.eventOrdersAdvance,
      eventOrdersPending: eventOrdersPending ?? this.eventOrdersPending,
      eventOrdersProfit: eventOrdersProfit ?? this.eventOrdersProfit,
      totalExpenses: totalExpenses ?? this.totalExpenses,
      expenseCount: expenseCount ?? this.expenseCount,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }

  // Convert to JSON for caching
  Map<String, dynamic> toJson() {
    return {
      'invoicesCount': invoicesCount,
      'clientsCount': clientsCount,
      'productsCount': productsCount,
      'suppliersCount': suppliersCount,
      'purchasesCount': purchasesCount,
      'companiesCount': companiesCount,
      'totalSales': totalSales,
      'totalBillsCount': totalBillsCount,
      'totalItemsSold': totalItemsSold,
      'totalReturns': totalReturns,
      'totalReturnedItems': totalReturnedItems,
      'netSales': netSales,
      'totalPurchases': totalPurchases,
      'purchaseOrders': purchaseOrders,
      'purchaseQty': purchaseQty,
      'totalPurchaseReturns': totalPurchaseReturns,
      'purchaseReturnCount': purchaseReturnCount,
      'profit': profit,
      'profitPercentage': profitPercentage,
      'stockValue': stockValue,
      'lowStockCount': lowStockCount,
      'totalCollectedAmount': totalCollectedAmount,
      'periodPendingAmount': periodPendingAmount,
      'totalPendingAmount': totalPendingAmount,
      'totalEventOrders': totalEventOrders,
      'upcomingEvents': upcomingEvents,
      'pendingOrders': pendingOrders,
      'eventOrdersAmount': eventOrdersAmount,
      'eventOrdersAdvance': eventOrdersAdvance,
      'eventOrdersPending': eventOrdersPending,
      'eventOrdersProfit': eventOrdersProfit,
      'totalExpenses': totalExpenses,
      'expenseCount': expenseCount,
      'lastUpdated': lastUpdated.toIso8601String(),
    };
  }

  // Create from JSON
  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      invoicesCount: json['invoicesCount'] as int? ?? 0,
      clientsCount: json['clientsCount'] as int? ?? 0,
      productsCount: json['productsCount'] as int? ?? 0,
      suppliersCount: json['suppliersCount'] as int? ?? 0,
      purchasesCount: json['purchasesCount'] as int? ?? 0,
      companiesCount: json['companiesCount'] as int? ?? 0,
      totalSales: (json['totalSales'] as num?)?.toDouble() ?? 0,
      totalBillsCount: json['totalBillsCount'] as int? ?? 0,
      totalItemsSold: json['totalItemsSold'] as int? ?? 0,
      totalReturns: (json['totalReturns'] as num?)?.toDouble() ?? 0,
      totalReturnedItems: json['totalReturnedItems'] as int? ?? 0,
      netSales: (json['netSales'] as num?)?.toDouble() ?? 0,
      totalPurchases: (json['totalPurchases'] as num?)?.toDouble() ?? 0,
      purchaseOrders: json['purchaseOrders'] as int? ?? 0,
      purchaseQty: (json['purchaseQty'] as num?)?.toDouble() ?? 0.0,
      totalPurchaseReturns:
          (json['totalPurchaseReturns'] as num?)?.toDouble() ?? 0,
      purchaseReturnCount: json['purchaseReturnCount'] as int? ?? 0,
      profit: (json['profit'] as num?)?.toDouble() ?? 0,
      profitPercentage: (json['profitPercentage'] as num?)?.toDouble() ?? 0,
      stockValue: (json['stockValue'] as num?)?.toDouble() ?? 0,
      lowStockCount: json['lowStockCount'] as int? ?? 0,
      totalCollectedAmount:
          (json['totalCollectedAmount'] as num?)?.toDouble() ?? 0,
      periodPendingAmount:
          (json['periodPendingAmount'] as num?)?.toDouble() ?? 0,
      totalPendingAmount: (json['totalPendingAmount'] as num?)?.toDouble() ?? 0,
      totalEventOrders: json['totalEventOrders'] as int? ?? 0,
      upcomingEvents: json['upcomingEvents'] as int? ?? 0,
      pendingOrders: json['pendingOrders'] as int? ?? 0,
      eventOrdersAmount: (json['eventOrdersAmount'] as num?)?.toDouble() ?? 0,
      eventOrdersAdvance: (json['eventOrdersAdvance'] as num?)?.toDouble() ?? 0,
      eventOrdersPending: (json['eventOrdersPending'] as num?)?.toDouble() ?? 0,
      eventOrdersProfit: (json['eventOrdersProfit'] as num?)?.toDouble() ?? 0,
      totalExpenses: (json['totalExpenses'] as num?)?.toDouble() ?? 0,
      expenseCount: json['expenseCount'] as int? ?? 0,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'] as String)
          : DateTime.now(),
      isFromCache: true,
    );
  }

  @override
  List<Object?> get props => [
    invoicesCount,
    clientsCount,
    productsCount,
    suppliersCount,
    purchasesCount,
    companiesCount,
    totalSales,
    totalBillsCount,
    totalItemsSold,
    totalReturns,
    totalReturnedItems,
    netSales,
    totalPurchases,
    purchaseOrders,
    purchaseQty,
    totalPurchaseReturns,
    purchaseReturnCount,
    profit,
    profitPercentage,
    stockValue,
    lowStockCount,
    totalCollectedAmount,
    periodPendingAmount,
    totalPendingAmount,
    totalEventOrders,
    upcomingEvents,
    pendingOrders,
    eventOrdersAmount,
    eventOrdersAdvance,
    eventOrdersPending,
    eventOrdersProfit,
    totalExpenses,
    expenseCount,
    lastUpdated,
    isFromCache,
  ];
}
