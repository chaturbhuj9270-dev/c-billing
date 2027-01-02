import 'english.dart';
import 'hindi.dart';
import 'marathi.dart';

class AppLocalizations {
  final String languageCode;

  AppLocalizations(this.languageCode);

  static AppLocalizations of(String language) {
    return AppLocalizations(language);
  }

  // App General
  String get appName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.appName;
      case 'Marathi':
        return MarathiLocalization.appName;
      default:
        return EnglishLocalization.appName;
    }
  }

  String get tagline {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tagline;
      case 'Marathi':
        return MarathiLocalization.tagline;
      default:
        return EnglishLocalization.tagline;
    }
  }

  // Dashboard
  String get dashboard {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashboard;
      case 'Marathi':
        return MarathiLocalization.dashboard;
      default:
        return EnglishLocalization.dashboard;
    }
  }

  String get welcomeBack {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.welcomeBack;
      case 'Marathi':
        return MarathiLocalization.welcomeBack;
      default:
        return EnglishLocalization.welcomeBack;
    }
  }

  String get goodMorning {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.goodMorning;
      case 'Marathi':
        return MarathiLocalization.goodMorning;
      default:
        return EnglishLocalization.goodMorning;
    }
  }

  String get goodAfternoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.goodAfternoon;
      case 'Marathi':
        return MarathiLocalization.goodAfternoon;
      default:
        return EnglishLocalization.goodAfternoon;
    }
  }

  String get goodEvening {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.goodEvening;
      case 'Marathi':
        return MarathiLocalization.goodEvening;
      default:
        return EnglishLocalization.goodEvening;
    }
  }

  String get businessOverview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.businessOverview;
      case 'Marathi':
        return MarathiLocalization.businessOverview;
      default:
        return EnglishLocalization.businessOverview;
    }
  }

  String get quickInsights {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quickInsights;
      case 'Marathi':
        return MarathiLocalization.quickInsights;
      default:
        return EnglishLocalization.quickInsights;
    }
  }

  String get atAGlance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.atAGlance;
      case 'Marathi':
        return MarathiLocalization.atAGlance;
      default:
        return EnglishLocalization.atAGlance;
    }
  }

  // Quick Stats
  String get invoices {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.invoices;
      case 'Marathi':
        return MarathiLocalization.invoices;
      default:
        return EnglishLocalization.invoices;
    }
  }

  String get products {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.products;
      case 'Marathi':
        return MarathiLocalization.products;
      default:
        return EnglishLocalization.products;
    }
  }

  String get suppliers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.suppliers;
      case 'Marathi':
        return MarathiLocalization.suppliers;
      default:
        return EnglishLocalization.suppliers;
    }
  }

  String get companies {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companies;
      case 'Marathi':
        return MarathiLocalization.companies;
      default:
        return EnglishLocalization.companies;
    }
  }

  // Filter Section
  String get filterByPeriod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.filterByPeriod;
      case 'Marathi':
        return MarathiLocalization.filterByPeriod;
      default:
        return EnglishLocalization.filterByPeriod;
    }
  }

  String get today {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.today;
      case 'Marathi':
        return MarathiLocalization.today;
      default:
        return EnglishLocalization.today;
    }
  }

  String get thisWeek {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.thisWeek;
      case 'Marathi':
        return MarathiLocalization.thisWeek;
      default:
        return EnglishLocalization.thisWeek;
    }
  }

  String get thisMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.thisMonth;
      case 'Marathi':
        return MarathiLocalization.thisMonth;
      default:
        return EnglishLocalization.thisMonth;
    }
  }

  String get thisYear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.thisYear;
      case 'Marathi':
        return MarathiLocalization.thisYear;
      default:
        return EnglishLocalization.thisYear;
    }
  }

  String get lastYear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lastYear;
      case 'Marathi':
        return MarathiLocalization.lastYear;
      default:
        return EnglishLocalization.lastYear;
    }
  }

  String get allTime {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allTime;
      case 'Marathi':
        return MarathiLocalization.allTime;
      default:
        return EnglishLocalization.allTime;
    }
  }

  String get customRange {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customRange;
      case 'Marathi':
        return MarathiLocalization.customRange;
      default:
        return EnglishLocalization.customRange;
    }
  }

  // Sales & Profit
  String get salesProfitAnalysis {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salesProfitAnalysis;
      case 'Marathi':
        return MarathiLocalization.salesProfitAnalysis;
      default:
        return EnglishLocalization.salesProfitAnalysis;
    }
  }

  String get totalSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalSales;
      case 'Marathi':
        return MarathiLocalization.totalSales;
      default:
        return EnglishLocalization.totalSales;
    }
  }

  String get totalPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalPurchase;
      case 'Marathi':
        return MarathiLocalization.totalPurchase;
      default:
        return EnglishLocalization.totalPurchase;
    }
  }

  String get netProfit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.netProfit;
      case 'Marathi':
        return MarathiLocalization.netProfit;
      default:
        return EnglishLocalization.netProfit;
    }
  }

  String get profitMargin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.profitMargin;
      case 'Marathi':
        return MarathiLocalization.profitMargin;
      default:
        return EnglishLocalization.profitMargin;
    }
  }

  String get bills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bills;
      case 'Marathi':
        return MarathiLocalization.bills;
      default:
        return EnglishLocalization.bills;
    }
  }

  String get items {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.items;
      case 'Marathi':
        return MarathiLocalization.items;
      default:
        return EnglishLocalization.items;
    }
  }

  String get orders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orders;
      case 'Marathi':
        return MarathiLocalization.orders;
      default:
        return EnglishLocalization.orders;
    }
  }

  String get qty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qty;
      case 'Marathi':
        return MarathiLocalization.qty;
      default:
        return EnglishLocalization.qty;
    }
  }

  // Inventory & Payments
  String get inventoryPayments {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.inventoryPayments;
      case 'Marathi':
        return MarathiLocalization.inventoryPayments;
      default:
        return EnglishLocalization.inventoryPayments;
    }
  }

  String get liveStatus {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.liveStatus;
      case 'Marathi':
        return MarathiLocalization.liveStatus;
      default:
        return EnglishLocalization.liveStatus;
    }
  }

  String get upcomingPayments {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upcomingPayments;
      case 'Marathi':
        return MarathiLocalization.upcomingPayments;
      default:
        return EnglishLocalization.upcomingPayments;
    }
  }

  String get topProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.topProducts;
      case 'Marathi':
        return MarathiLocalization.topProducts;
      default:
        return EnglishLocalization.topProducts;
    }
  }

  String get pendingPayments {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pendingPayments;
      case 'Marathi':
        return MarathiLocalization.pendingPayments;
      default:
        return EnglishLocalization.pendingPayments;
    }
  }

  String get lastDues {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lastDues;
      case 'Marathi':
        return MarathiLocalization.lastDues;
      default:
        return EnglishLocalization.lastDues;
    }
  }

  String get lowStockItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStockItems;
      case 'Marathi':
        return MarathiLocalization.lowStockItems;
      default:
        return EnglishLocalization.lowStockItems;
    }
  }

  /// Label on the best-selling products in billing search.
  String get topProductLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.topProductLabel;
      case 'Marathi':
        return MarathiLocalization.topProductLabel;
      default:
        return EnglishLocalization.topProductLabel;
    }
  }

  String get bestSellers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bestSellers;
      case 'Marathi':
        return MarathiLocalization.bestSellers;
      default:
        return EnglishLocalization.bestSellers;
    }
  }

  String get awaitingPayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.awaitingPayment;
      case 'Marathi':
        return MarathiLocalization.awaitingPayment;
      default:
        return EnglishLocalization.awaitingPayment;
    }
  }

  String get belowReorderLevel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.belowReorderLevel;
      case 'Marathi':
        return MarathiLocalization.belowReorderLevel;
      default:
        return EnglishLocalization.belowReorderLevel;
    }
  }

  String get comingUp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.comingUp;
      case 'Marathi':
        return MarathiLocalization.comingUp;
      default:
        return EnglishLocalization.comingUp;
    }
  }

  // Navigation
  String get home {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.home;
      case 'Marathi':
        return MarathiLocalization.home;
      default:
        return EnglishLocalization.home;
    }
  }

  String get billing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billing;
      case 'Marathi':
        return MarathiLocalization.billing;
      default:
        return EnglishLocalization.billing;
    }
  }

  String get customers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customers;
      case 'Marathi':
        return MarathiLocalization.customers;
      default:
        return EnglishLocalization.customers;
    }
  }

  String get availability {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.availability;
      case 'Marathi':
        return MarathiLocalization.availability;
      default:
        return EnglishLocalization.availability;
    }
  }

  String get purchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchase;
      case 'Marathi':
        return MarathiLocalization.purchase;
      default:
        return EnglishLocalization.purchase;
    }
  }

  // Actions
  String get refresh {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.refresh;
      case 'Marathi':
        return MarathiLocalization.refresh;
      default:
        return EnglishLocalization.refresh;
    }
  }

  String get viewAll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewAll;
      case 'Marathi':
        return MarathiLocalization.viewAll;
      default:
        return EnglishLocalization.viewAll;
    }
  }

  String get unlockNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unlockNow;
      case 'Marathi':
        return MarathiLocalization.unlockNow;
      default:
        return EnglishLocalization.unlockNow;
    }
  }

  // Messages
  String get noDataAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noDataAvailable;
      case 'Marathi':
        return MarathiLocalization.noDataAvailable;
      default:
        return EnglishLocalization.noDataAvailable;
    }
  }

  String get loadingData {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.loadingData;
      case 'Marathi':
        return MarathiLocalization.loadingData;
      default:
        return EnglishLocalization.loadingData;
    }
  }

  String get errorLoadingData {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingData;
      case 'Marathi':
        return MarathiLocalization.errorLoadingData;
      default:
        return EnglishLocalization.errorLoadingData;
    }
  }

  // Details
  String get customerName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerName;
      case 'Marathi':
        return MarathiLocalization.customerName;
      default:
        return EnglishLocalization.customerName;
    }
  }

  String get amount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.amount;
      case 'Marathi':
        return MarathiLocalization.amount;
      default:
        return EnglishLocalization.amount;
    }
  }

  String get dueDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dueDate;
      case 'Marathi':
        return MarathiLocalization.dueDate;
      default:
        return EnglishLocalization.dueDate;
    }
  }

  String get productName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productName;
      case 'Marathi':
        return MarathiLocalization.productName;
      default:
        return EnglishLocalization.productName;
    }
  }

  String get quantitySold {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quantitySold;
      case 'Marathi':
        return MarathiLocalization.quantitySold;
      default:
        return EnglishLocalization.quantitySold;
    }
  }

  String get revenue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.revenue;
      case 'Marathi':
        return MarathiLocalization.revenue;
      default:
        return EnglishLocalization.revenue;
    }
  }

  String get pendingAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pendingAmount;
      case 'Marathi':
        return MarathiLocalization.pendingAmount;
      default:
        return EnglishLocalization.pendingAmount;
    }
  }

  String get totalCollected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalCollected;
      case 'Marathi':
        return MarathiLocalization.totalCollected;
      default:
        return EnglishLocalization.totalCollected;
    }
  }

  String get pendingUpcoming {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pendingUpcoming;
      case 'Marathi':
        return MarathiLocalization.pendingUpcoming;
      default:
        return EnglishLocalization.pendingUpcoming;
    }
  }

  String get pendingUpcomingHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pendingUpcomingHint;
      case 'Marathi':
        return MarathiLocalization.pendingUpcomingHint;
      default:
        return EnglishLocalization.pendingUpcomingHint;
    }
  }

  String get billNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billNumber;
      case 'Marathi':
        return MarathiLocalization.billNumber;
      default:
        return EnglishLocalization.billNumber;
    }
  }

  String get date {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.date;
      case 'Marathi':
        return MarathiLocalization.date;
      default:
        return EnglishLocalization.date;
    }
  }

  String get currentStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.currentStock;
      case 'Marathi':
        return MarathiLocalization.currentStock;
      default:
        return EnglishLocalization.currentStock;
    }
  }

  String get minStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.minStock;
      case 'Marathi':
        return MarathiLocalization.minStock;
      default:
        return EnglishLocalization.minStock;
    }
  }

  // Navigation Subtitles
  String get manageCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.manageCustomers;
      case 'Marathi':
        return MarathiLocalization.manageCustomers;
      default:
        return EnglishLocalization.manageCustomers;
    }
  }

  String get stockAvailability {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockAvailability;
      case 'Marathi':
        return MarathiLocalization.stockAvailability;
      default:
        return EnglishLocalization.stockAvailability;
    }
  }

  String get generateInvoice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generateInvoice;
      case 'Marathi':
        return MarathiLocalization.generateInvoice;
      default:
        return EnglishLocalization.generateInvoice;
    }
  }

  String get trackPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.trackPurchases;
      case 'Marathi':
        return MarathiLocalization.trackPurchases;
      default:
        return EnglishLocalization.trackPurchases;
    }
  }

  // Availability Page
  String get stockOverview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockOverview;
      case 'Marathi':
        return MarathiLocalization.stockOverview;
      default:
        return EnglishLocalization.stockOverview;
    }
  }

  String get totalProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalProducts;
      case 'Marathi':
        return MarathiLocalization.totalProducts;
      default:
        return EnglishLocalization.totalProducts;
    }
  }

  String get inStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.inStock;
      case 'Marathi':
        return MarathiLocalization.inStock;
      default:
        return EnglishLocalization.inStock;
    }
  }

  String get lowStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStock;
      case 'Marathi':
        return MarathiLocalization.lowStock;
      default:
        return EnglishLocalization.lowStock;
    }
  }

  String get outOfStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.outOfStock;
      case 'Marathi':
        return MarathiLocalization.outOfStock;
      default:
        return EnglishLocalization.outOfStock;
    }
  }

  String get searchProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchProducts;
      case 'Marathi':
        return MarathiLocalization.searchProducts;
      default:
        return EnglishLocalization.searchProducts;
    }
  }

  String get all {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.all;
      case 'Marathi':
        return MarathiLocalization.all;
      default:
        return EnglishLocalization.all;
    }
  }

  String get noProductsFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsFound;
      case 'Marathi':
        return MarathiLocalization.noProductsFound;
      default:
        return EnglishLocalization.noProductsFound;
    }
  }

  String get noProductsMatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsMatch;
      case 'Marathi':
        return MarathiLocalization.noProductsMatch;
      default:
        return EnglishLocalization.noProductsMatch;
    }
  }

  String get units {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.units;
      case 'Marathi':
        return MarathiLocalization.units;
      default:
        return EnglishLocalization.units;
    }
  }

  String get stockValue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockValue;
      case 'Marathi':
        return MarathiLocalization.stockValue;
      default:
        return EnglishLocalization.stockValue;
    }
  }

  String get outOfStockMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.outOfStockMessage;
      case 'Marathi':
        return MarathiLocalization.outOfStockMessage;
      default:
        return EnglishLocalization.outOfStockMessage;
    }
  }

  String get lowStockMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStockMessage;
      case 'Marathi':
        return MarathiLocalization.lowStockMessage;
      default:
        return EnglishLocalization.lowStockMessage;
    }
  }

  String get generateReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generateReport;
      case 'Marathi':
        return MarathiLocalization.generateReport;
      default:
        return EnglishLocalization.generateReport;
    }
  }

  String get exportInventory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exportInventory;
      case 'Marathi':
        return MarathiLocalization.exportInventory;
      default:
        return EnglishLocalization.exportInventory;
    }
  }

  String get reportType {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportType;
      case 'Marathi':
        return MarathiLocalization.reportType;
      default:
        return EnglishLocalization.reportType;
    }
  }

  String get selectReportTypes {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectReportTypes;
      case 'Marathi':
        return MarathiLocalization.selectReportTypes;
      default:
        return EnglishLocalization.selectReportTypes;
    }
  }

  String get outOfStockProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.outOfStockProducts;
      case 'Marathi':
        return MarathiLocalization.outOfStockProducts;
      default:
        return EnglishLocalization.outOfStockProducts;
    }
  }

  String get productsWithZero {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsWithZero;
      case 'Marathi':
        return MarathiLocalization.productsWithZero;
      default:
        return EnglishLocalization.productsWithZero;
    }
  }

  String get lowStockProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStockProducts;
      case 'Marathi':
        return MarathiLocalization.lowStockProducts;
      default:
        return EnglishLocalization.lowStockProducts;
    }
  }

  String get productsWithLow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsWithLow;
      case 'Marathi':
        return MarathiLocalization.productsWithLow;
      default:
        return EnglishLocalization.productsWithLow;
    }
  }

  String get allProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allProducts;
      case 'Marathi':
        return MarathiLocalization.allProducts;
      default:
        return EnglishLocalization.allProducts;
    }
  }

  String get completeInventory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.completeInventory;
      case 'Marathi':
        return MarathiLocalization.completeInventory;
      default:
        return EnglishLocalization.completeInventory;
    }
  }

  String get exportFormat {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exportFormat;
      case 'Marathi':
        return MarathiLocalization.exportFormat;
      default:
        return EnglishLocalization.exportFormat;
    }
  }

  String get generateAndShare {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generateAndShare;
      case 'Marathi':
        return MarathiLocalization.generateAndShare;
      default:
        return EnglishLocalization.generateAndShare;
    }
  }

  // Customer Page
  String get addNewCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewCustomer;
      case 'Marathi':
        return MarathiLocalization.addNewCustomer;
      default:
        return EnglishLocalization.addNewCustomer;
    }
  }

  String get editCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editCustomer;
      case 'Marathi':
        return MarathiLocalization.editCustomer;
      default:
        return EnglishLocalization.editCustomer;
    }
  }

  String get firstName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.firstName;
      case 'Marathi':
        return MarathiLocalization.firstName;
      default:
        return EnglishLocalization.firstName;
    }
  }

  String get middleName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.middleName;
      case 'Marathi':
        return MarathiLocalization.middleName;
      default:
        return EnglishLocalization.middleName;
    }
  }

  String get lastName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lastName;
      case 'Marathi':
        return MarathiLocalization.lastName;
      default:
        return EnglishLocalization.lastName;
    }
  }

  String get contactNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactNumber;
      case 'Marathi':
        return MarathiLocalization.contactNumber;
      default:
        return EnglishLocalization.contactNumber;
    }
  }

  String get address {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.address;
      case 'Marathi':
        return MarathiLocalization.address;
      default:
        return EnglishLocalization.address;
    }
  }

  String get addCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCustomer;
      case 'Marathi':
        return MarathiLocalization.addCustomer;
      default:
        return EnglishLocalization.addCustomer;
    }
  }

  String get update {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.update;
      case 'Marathi':
        return MarathiLocalization.update;
      default:
        return EnglishLocalization.update;
    }
  }

  String get cancel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancel;
      case 'Marathi':
        return MarathiLocalization.cancel;
      default:
        return EnglishLocalization.cancel;
    }
  }

  String get scrollTabsLeft {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scrollTabsLeft;
      case 'Marathi':
        return MarathiLocalization.scrollTabsLeft;
      default:
        return EnglishLocalization.scrollTabsLeft;
    }
  }

  String get scrollTabsRight {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scrollTabsRight;
      case 'Marathi':
        return MarathiLocalization.scrollTabsRight;
      default:
        return EnglishLocalization.scrollTabsRight;
    }
  }

  String get deleteCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteCustomer;
      case 'Marathi':
        return MarathiLocalization.deleteCustomer;
      default:
        return EnglishLocalization.deleteCustomer;
    }
  }

  String get delete {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.delete;
      case 'Marathi':
        return MarathiLocalization.delete;
      default:
        return EnglishLocalization.delete;
    }
  }

  String get noCustomersYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCustomersYet;
      case 'Marathi':
        return MarathiLocalization.noCustomersYet;
      default:
        return EnglishLocalization.noCustomersYet;
    }
  }

  String get noResultsFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noResultsFound;
      case 'Marathi':
        return MarathiLocalization.noResultsFound;
      default:
        return EnglishLocalization.noResultsFound;
    }
  }

  String get createFirstCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createFirstCustomer;
      case 'Marathi':
        return MarathiLocalization.createFirstCustomer;
      default:
        return EnglishLocalization.createFirstCustomer;
    }
  }

  String get tryDifferentSearch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tryDifferentSearch;
      case 'Marathi':
        return MarathiLocalization.tryDifferentSearch;
      default:
        return EnglishLocalization.tryDifferentSearch;
    }
  }

  String get searchCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchCustomers;
      case 'Marathi':
        return MarathiLocalization.searchCustomers;
      default:
        return EnglishLocalization.searchCustomers;
    }
  }

  String get viewBalance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewBalance;
      case 'Marathi':
        return MarathiLocalization.viewBalance;
      default:
        return EnglishLocalization.viewBalance;
    }
  }

  String get edit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.edit;
      case 'Marathi':
        return MarathiLocalization.edit;
      default:
        return EnglishLocalization.edit;
    }
  }

  String get isRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.isRequired;
      case 'Marathi':
        return MarathiLocalization.isRequired;
      default:
        return EnglishLocalization.isRequired;
    }
  }

  String get enterValidPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterValidPhone;
      case 'Marathi':
        return MarathiLocalization.enterValidPhone;
      default:
        return EnglishLocalization.enterValidPhone;
    }
  }

  // Purchase Page
  String get addNewProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewProduct;
      case 'Marathi':
        return MarathiLocalization.addNewProduct;
      default:
        return EnglishLocalization.addNewProduct;
    }
  }

  String get enterProductName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterProductName;
      case 'Marathi':
        return MarathiLocalization.enterProductName;
      default:
        return EnglishLocalization.enterProductName;
    }
  }

  String get purchasePrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePrice;
      case 'Marathi':
        return MarathiLocalization.purchasePrice;
      default:
        return EnglishLocalization.purchasePrice;
    }
  }

  String get salesPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salesPrice;
      case 'Marathi':
        return MarathiLocalization.salesPrice;
      default:
        return EnglishLocalization.salesPrice;
    }
  }

  String get addProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addProduct;
      case 'Marathi':
        return MarathiLocalization.addProduct;
      default:
        return EnglishLocalization.addProduct;
    }
  }

  String get productAddedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productAddedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.productAddedSuccessfully;
      default:
        return EnglishLocalization.productAddedSuccessfully;
    }
  }

  String get selectProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectProduct;
      case 'Marathi':
        return MarathiLocalization.selectProduct;
      default:
        return EnglishLocalization.selectProduct;
    }
  }

  String get searchByProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchByProduct;
      case 'Marathi':
        return MarathiLocalization.searchByProduct;
      default:
        return EnglishLocalization.searchByProduct;
    }
  }

  String get noProductsAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsAvailable;
      case 'Marathi':
        return MarathiLocalization.noProductsAvailable;
      default:
        return EnglishLocalization.noProductsAvailable;
    }
  }

  String get selectSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectSupplier;
      case 'Marathi':
        return MarathiLocalization.selectSupplier;
      default:
        return EnglishLocalization.selectSupplier;
    }
  }

  String get searchBySupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchBySupplier;
      case 'Marathi':
        return MarathiLocalization.searchBySupplier;
      default:
        return EnglishLocalization.searchBySupplier;
    }
  }

  String get noSuppliersAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSuppliersAvailable;
      case 'Marathi':
        return MarathiLocalization.noSuppliersAvailable;
      default:
        return EnglishLocalization.noSuppliersAvailable;
    }
  }

  String get noSuppliersFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSuppliersFound;
      case 'Marathi':
        return MarathiLocalization.noSuppliersFound;
      default:
        return EnglishLocalization.noSuppliersFound;
    }
  }

  String get selectCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectCompany;
      case 'Marathi':
        return MarathiLocalization.selectCompany;
      default:
        return EnglishLocalization.selectCompany;
    }
  }

  String get searchByCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchByCompany;
      case 'Marathi':
        return MarathiLocalization.searchByCompany;
      default:
        return EnglishLocalization.searchByCompany;
    }
  }

  String get noCompaniesAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCompaniesAvailable;
      case 'Marathi':
        return MarathiLocalization.noCompaniesAvailable;
      default:
        return EnglishLocalization.noCompaniesAvailable;
    }
  }

  String get noCompaniesFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCompaniesFound;
      case 'Marathi':
        return MarathiLocalization.noCompaniesFound;
      default:
        return EnglishLocalization.noCompaniesFound;
    }
  }

  String get quantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quantity;
      case 'Marathi':
        return MarathiLocalization.quantity;
      default:
        return EnglishLocalization.quantity;
    }
  }

  String get price {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.price;
      case 'Marathi':
        return MarathiLocalization.price;
      default:
        return EnglishLocalization.price;
    }
  }

  String get supplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplier;
      case 'Marathi':
        return MarathiLocalization.supplier;
      default:
        return EnglishLocalization.supplier;
    }
  }

  String get company {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.company;
      case 'Marathi':
        return MarathiLocalization.company;
      default:
        return EnglishLocalization.company;
    }
  }

  String get productionDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productionDate;
      case 'Marathi':
        return MarathiLocalization.productionDate;
      default:
        return EnglishLocalization.productionDate;
    }
  }

  String get expiryDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiryDate;
      case 'Marathi':
        return MarathiLocalization.expiryDate;
      default:
        return EnglishLocalization.expiryDate;
    }
  }

  String get notes {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notes;
      case 'Marathi':
        return MarathiLocalization.notes;
      default:
        return EnglishLocalization.notes;
    }
  }

  String get optional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.optional;
      case 'Marathi':
        return MarathiLocalization.optional;
      default:
        return EnglishLocalization.optional;
    }
  }

  String get stock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stock;
      case 'Marathi':
        return MarathiLocalization.stock;
      default:
        return EnglishLocalization.stock;
    }
  }

  String get recordPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.recordPurchase;
      case 'Marathi':
        return MarathiLocalization.recordPurchase;
      default:
        return EnglishLocalization.recordPurchase;
    }
  }

  String get purchaseRecorded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseRecorded;
      case 'Marathi':
        return MarathiLocalization.purchaseRecorded;
      default:
        return EnglishLocalization.purchaseRecorded;
    }
  }

  String get errorRecordingPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorRecordingPurchase;
      case 'Marathi':
        return MarathiLocalization.errorRecordingPurchase;
      default:
        return EnglishLocalization.errorRecordingPurchase;
    }
  }

  String get errorLoadingProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingProducts;
      case 'Marathi':
        return MarathiLocalization.errorLoadingProducts;
      default:
        return EnglishLocalization.errorLoadingProducts;
    }
  }

  String get errorLoadingSuppliers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingSuppliers;
      case 'Marathi':
        return MarathiLocalization.errorLoadingSuppliers;
      default:
        return EnglishLocalization.errorLoadingSuppliers;
    }
  }

  String get errorLoadingCompanies {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingCompanies;
      case 'Marathi':
        return MarathiLocalization.errorLoadingCompanies;
      default:
        return EnglishLocalization.errorLoadingCompanies;
    }
  }

  // Purchase Page - Additional
  String get addNewItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewItems;
      case 'Marathi':
        return MarathiLocalization.addNewItems;
      default:
        return EnglishLocalization.addNewItems;
    }
  }

  String get createNewProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createNewProduct;
      case 'Marathi':
        return MarathiLocalization.createNewProduct;
      default:
        return EnglishLocalization.createNewProduct;
    }
  }

  String get addNewSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewSupplier;
      case 'Marathi':
        return MarathiLocalization.addNewSupplier;
      default:
        return EnglishLocalization.addNewSupplier;
    }
  }

  String get addNewCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewCompany;
      case 'Marathi':
        return MarathiLocalization.addNewCompany;
      default:
        return EnglishLocalization.addNewCompany;
    }
  }

  String get addSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addSupplier;
      case 'Marathi':
        return MarathiLocalization.addSupplier;
      default:
        return EnglishLocalization.addSupplier;
    }
  }

  String get partyAlreadyExistsSelected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.partyAlreadyExistsSelected;
      case 'Marathi':
        return MarathiLocalization.partyAlreadyExistsSelected;
      default:
        return EnglishLocalization.partyAlreadyExistsSelected;
    }
  }

  String get barcodeSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeSettings;
      case 'Marathi':
        return MarathiLocalization.barcodeSettings;
      default:
        return EnglishLocalization.barcodeSettings;
    }
  }

  String get barcodeSettingsSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeSettingsSubtitle;
      case 'Marathi':
        return MarathiLocalization.barcodeSettingsSubtitle;
      default:
        return EnglishLocalization.barcodeSettingsSubtitle;
    }
  }

  String get printerTypeTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printerTypeTitle;
      case 'Marathi':
        return MarathiLocalization.printerTypeTitle;
      default:
        return EnglishLocalization.printerTypeTitle;
    }
  }

  String get normalPrinterTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.normalPrinterTitle;
      case 'Marathi':
        return MarathiLocalization.normalPrinterTitle;
      default:
        return EnglishLocalization.normalPrinterTitle;
    }
  }

  String get normalPrinterSub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.normalPrinterSub;
      case 'Marathi':
        return MarathiLocalization.normalPrinterSub;
      default:
        return EnglishLocalization.normalPrinterSub;
    }
  }

  String get barcodePrinterTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodePrinterTitle;
      case 'Marathi':
        return MarathiLocalization.barcodePrinterTitle;
      default:
        return EnglishLocalization.barcodePrinterTitle;
    }
  }

  String get barcodePrinterSub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodePrinterSub;
      case 'Marathi':
        return MarathiLocalization.barcodePrinterSub;
      default:
        return EnglishLocalization.barcodePrinterSub;
    }
  }

  String get posPrinterSub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.posPrinterSub;
      case 'Marathi':
        return MarathiLocalization.posPrinterSub;
      default:
        return EnglishLocalization.posPrinterSub;
    }
  }

  String get labelSizeTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelSizeTitle;
      case 'Marathi':
        return MarathiLocalization.labelSizeTitle;
      default:
        return EnglishLocalization.labelSizeTitle;
    }
  }

  String get stickerSizeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stickerSizeHint;
      case 'Marathi':
        return MarathiLocalization.stickerSizeHint;
      default:
        return EnglishLocalization.stickerSizeHint;
    }
  }

  String get sizeTabletStrip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeTabletStrip;
      case 'Marathi':
        return MarathiLocalization.sizeTabletStrip;
      default:
        return EnglishLocalization.sizeTabletStrip;
    }
  }

  String get sizeSmallLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeSmallLabel;
      case 'Marathi':
        return MarathiLocalization.sizeSmallLabel;
      default:
        return EnglishLocalization.sizeSmallLabel;
    }
  }

  String get sizeStandardLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeStandardLabel;
      case 'Marathi':
        return MarathiLocalization.sizeStandardLabel;
      default:
        return EnglishLocalization.sizeStandardLabel;
    }
  }

  String get sizeClothTag {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeClothTag;
      case 'Marathi':
        return MarathiLocalization.sizeClothTag;
      default:
        return EnglishLocalization.sizeClothTag;
    }
  }

  String get sizeLargeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeLargeLabel;
      case 'Marathi':
        return MarathiLocalization.sizeLargeLabel;
      default:
        return EnglishLocalization.sizeLargeLabel;
    }
  }

  String get sizeCustomLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sizeCustomLabel;
      case 'Marathi':
        return MarathiLocalization.sizeCustomLabel;
      default:
        return EnglishLocalization.sizeCustomLabel;
    }
  }

  String get useTabletStrip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useTabletStrip;
      case 'Marathi':
        return MarathiLocalization.useTabletStrip;
      default:
        return EnglishLocalization.useTabletStrip;
    }
  }

  String get useSmallLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useSmallLabel;
      case 'Marathi':
        return MarathiLocalization.useSmallLabel;
      default:
        return EnglishLocalization.useSmallLabel;
    }
  }

  String get useStandardLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useStandardLabel;
      case 'Marathi':
        return MarathiLocalization.useStandardLabel;
      default:
        return EnglishLocalization.useStandardLabel;
    }
  }

  String get useClothTag {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useClothTag;
      case 'Marathi':
        return MarathiLocalization.useClothTag;
      default:
        return EnglishLocalization.useClothTag;
    }
  }

  String get useLargeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useLargeLabel;
      case 'Marathi':
        return MarathiLocalization.useLargeLabel;
      default:
        return EnglishLocalization.useLargeLabel;
    }
  }

  String get useCustomLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useCustomLabel;
      case 'Marathi':
        return MarathiLocalization.useCustomLabel;
      default:
        return EnglishLocalization.useCustomLabel;
    }
  }

  String get widthMmLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.widthMmLabel;
      case 'Marathi':
        return MarathiLocalization.widthMmLabel;
      default:
        return EnglishLocalization.widthMmLabel;
    }
  }

  String get heightMmLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.heightMmLabel;
      case 'Marathi':
        return MarathiLocalization.heightMmLabel;
      default:
        return EnglishLocalization.heightMmLabel;
    }
  }

  String get printerConnection {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printerConnection;
      case 'Marathi':
        return MarathiLocalization.printerConnection;
      default:
        return EnglishLocalization.printerConnection;
    }
  }

  String get connViaDriver {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.connViaDriver;
      case 'Marathi':
        return MarathiLocalization.connViaDriver;
      default:
        return EnglishLocalization.connViaDriver;
    }
  }

  String get connViaBluetooth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.connViaBluetooth;
      case 'Marathi':
        return MarathiLocalization.connViaBluetooth;
      default:
        return EnglishLocalization.connViaBluetooth;
    }
  }

  String get labelsPerSheetSuffix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelsPerSheetSuffix;
      case 'Marathi':
        return MarathiLocalization.labelsPerSheetSuffix;
      default:
        return EnglishLocalization.labelsPerSheetSuffix;
    }
  }

  String get cutGuideBorder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cutGuideBorder;
      case 'Marathi':
        return MarathiLocalization.cutGuideBorder;
      default:
        return EnglishLocalization.cutGuideBorder;
    }
  }

  String get cutGuideBorderSub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cutGuideBorderSub;
      case 'Marathi':
        return MarathiLocalization.cutGuideBorderSub;
      default:
        return EnglishLocalization.cutGuideBorderSub;
    }
  }

  String get posPaperNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.posPaperNote;
      case 'Marathi':
        return MarathiLocalization.posPaperNote;
      default:
        return EnglishLocalization.posPaperNote;
    }
  }

  String get labelContentTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelContentTitle;
      case 'Marathi':
        return MarathiLocalization.labelContentTitle;
      default:
        return EnglishLocalization.labelContentTitle;
    }
  }

  String get labelShowPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowPrice;
      case 'Marathi':
        return MarathiLocalization.labelShowPrice;
      default:
        return EnglishLocalization.labelShowPrice;
    }
  }

  String get labelShowCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowCompany;
      case 'Marathi':
        return MarathiLocalization.labelShowCompany;
      default:
        return EnglishLocalization.labelShowCompany;
    }
  }

  String get labelShowSizeColor {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowSizeColor;
      case 'Marathi':
        return MarathiLocalization.labelShowSizeColor;
      default:
        return EnglishLocalization.labelShowSizeColor;
    }
  }

  String get labelShowSizeColorSub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowSizeColorSub;
      case 'Marathi':
        return MarathiLocalization.labelShowSizeColorSub;
      default:
        return EnglishLocalization.labelShowSizeColorSub;
    }
  }

  String get labelShowBatchExpiry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowBatchExpiry;
      case 'Marathi':
        return MarathiLocalization.labelShowBatchExpiry;
      default:
        return EnglishLocalization.labelShowBatchExpiry;
    }
  }

  String get labelShowBatchExpirySub {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelShowBatchExpirySub;
      case 'Marathi':
        return MarathiLocalization.labelShowBatchExpirySub;
      default:
        return EnglishLocalization.labelShowBatchExpirySub;
    }
  }

  String get printingOn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printingOn;
      case 'Marathi':
        return MarathiLocalization.printingOn;
      default:
        return EnglishLocalization.printingOn;
    }
  }

  String get changeLabelSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.changeLabelSettings;
      case 'Marathi':
        return MarathiLocalization.changeLabelSettings;
      default:
        return EnglishLocalization.changeLabelSettings;
    }
  }

  String get defaultBadge {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultBadge;
      case 'Marathi':
        return MarathiLocalization.defaultBadge;
      default:
        return EnglishLocalization.defaultBadge;
    }
  }

  String get printOnNormalPrinter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printOnNormalPrinter;
      case 'Marathi':
        return MarathiLocalization.printOnNormalPrinter;
      default:
        return EnglishLocalization.printOnNormalPrinter;
    }
  }

  String get printOnBarcodePrinter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printOnBarcodePrinter;
      case 'Marathi':
        return MarathiLocalization.printOnBarcodePrinter;
      default:
        return EnglishLocalization.printOnBarcodePrinter;
    }
  }

  String get printOnPosPrinter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printOnPosPrinter;
      case 'Marathi':
        return MarathiLocalization.printOnPosPrinter;
      default:
        return EnglishLocalization.printOnPosPrinter;
    }
  }

  String get shareLabelsPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareLabelsPdf;
      case 'Marathi':
        return MarathiLocalization.shareLabelsPdf;
      default:
        return EnglishLocalization.shareLabelsPdf;
    }
  }

  String get labelPreviewTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelPreviewTitle;
      case 'Marathi':
        return MarathiLocalization.labelPreviewTitle;
      default:
        return EnglishLocalization.labelPreviewTitle;
    }
  }

  String get labelTooNarrowWarning {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelTooNarrowWarning;
      case 'Marathi':
        return MarathiLocalization.labelTooNarrowWarning;
      default:
        return EnglishLocalization.labelTooNarrowWarning;
    }
  }

  String get posBarcodeTooLong {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.posBarcodeTooLong;
      case 'Marathi':
        return MarathiLocalization.posBarcodeTooLong;
      default:
        return EnglishLocalization.posBarcodeTooLong;
    }
  }

  String get labelsSentToPrinter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.labelsSentToPrinter;
      case 'Marathi':
        return MarathiLocalization.labelsSentToPrinter;
      default:
        return EnglishLocalization.labelsSentToPrinter;
    }
  }

  String get barcodeMasterUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeMasterUnit;
      case 'Marathi':
        return MarathiLocalization.barcodeMasterUnit;
      default:
        return EnglishLocalization.barcodeMasterUnit;
    }
  }

  String get barcodeSubUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeSubUnit;
      case 'Marathi':
        return MarathiLocalization.barcodeSubUnit;
      default:
        return EnglishLocalization.barcodeSubUnit;
    }
  }

  String get barcodeInnerUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeInnerUnit;
      case 'Marathi':
        return MarathiLocalization.barcodeInnerUnit;
      default:
        return EnglishLocalization.barcodeInnerUnit;
    }
  }

  String get barcodeLabelPriceUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeLabelPriceUnit;
      case 'Marathi':
        return MarathiLocalization.barcodeLabelPriceUnit;
      default:
        return EnglishLocalization.barcodeLabelPriceUnit;
    }
  }

  String get barcodeViewProductSummary {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeViewProductSummary;
      case 'Marathi':
        return MarathiLocalization.barcodeViewProductSummary;
      default:
        return EnglishLocalization.barcodeViewProductSummary;
    }
  }

  String get barcodeViewPrintActions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeViewPrintActions;
      case 'Marathi':
        return MarathiLocalization.barcodeViewPrintActions;
      default:
        return EnglishLocalization.barcodeViewPrintActions;
    }
  }

  String get barcodeViewStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcodeViewStock;
      case 'Marathi':
        return MarathiLocalization.barcodeViewStock;
      default:
        return EnglishLocalization.barcodeViewStock;
    }
  }

  String get customerPickerHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerPickerHint;
      case 'Marathi':
        return MarathiLocalization.customerPickerHint;
      default:
        return EnglishLocalization.customerPickerHint;
    }
  }

  String get enterCustomerManually {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterCustomerManually;
      case 'Marathi':
        return MarathiLocalization.enterCustomerManually;
      default:
        return EnglishLocalization.enterCustomerManually;
    }
  }

  String get hideCustomerDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.hideCustomerDetails;
      case 'Marathi':
        return MarathiLocalization.hideCustomerDetails;
      default:
        return EnglishLocalization.hideCustomerDetails;
    }
  }

  String get customerNotLinked {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerNotLinked;
      case 'Marathi':
        return MarathiLocalization.customerNotLinked;
      default:
        return EnglishLocalization.customerNotLinked;
    }
  }

  String get customerAddedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerAddedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.customerAddedSuccessfully;
      default:
        return EnglishLocalization.customerAddedSuccessfully;
    }
  }

  String get errorAddingCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorAddingCustomer;
      case 'Marathi':
        return MarathiLocalization.errorAddingCustomer;
      default:
        return EnglishLocalization.errorAddingCustomer;
    }
  }

  String get errorAddingProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorAddingProduct;
      case 'Marathi':
        return MarathiLocalization.errorAddingProduct;
      default:
        return EnglishLocalization.errorAddingProduct;
    }
  }

  String get customersAvailableSuffix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customersAvailableSuffix;
      case 'Marathi':
        return MarathiLocalization.customersAvailableSuffix;
      default:
        return EnglishLocalization.customersAvailableSuffix;
    }
  }

  String get productsAvailableSuffix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsAvailableSuffix;
      case 'Marathi':
        return MarathiLocalization.productsAvailableSuffix;
      default:
        return EnglishLocalization.productsAvailableSuffix;
    }
  }

  String get productPickerHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productPickerHint;
      case 'Marathi':
        return MarathiLocalization.productPickerHint;
      default:
        return EnglishLocalization.productPickerHint;
    }
  }

  String get addToOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addToOrder;
      case 'Marathi':
        return MarathiLocalization.addToOrder;
      default:
        return EnglishLocalization.addToOrder;
    }
  }

  String get searchCustomerHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchCustomerHint;
      case 'Marathi':
        return MarathiLocalization.searchCustomerHint;
      default:
        return EnglishLocalization.searchCustomerHint;
    }
  }

  String get addedToOrderToast {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addedToOrderToast;
      case 'Marathi':
        return MarathiLocalization.addedToOrderToast;
      default:
        return EnglishLocalization.addedToOrderToast;
    }
  }

  String get addCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCompany;
      case 'Marathi':
        return MarathiLocalization.addCompany;
      default:
        return EnglishLocalization.addCompany;
    }
  }

  String get companyName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyName;
      case 'Marathi':
        return MarathiLocalization.companyName;
      default:
        return EnglishLocalization.companyName;
    }
  }

  String get enterCompanyName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterCompanyName;
      case 'Marathi':
        return MarathiLocalization.enterCompanyName;
      default:
        return EnglishLocalization.enterCompanyName;
    }
  }

  String get enterFirstName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterFirstName;
      case 'Marathi':
        return MarathiLocalization.enterFirstName;
      default:
        return EnglishLocalization.enterFirstName;
    }
  }

  String get enterLastName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterLastName;
      case 'Marathi':
        return MarathiLocalization.enterLastName;
      default:
        return EnglishLocalization.enterLastName;
    }
  }

  // Validation Messages
  String get firstNameRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.firstNameRequired;
      case 'Marathi':
        return MarathiLocalization.firstNameRequired;
      default:
        return EnglishLocalization.firstNameRequired;
    }
  }

  String get lastNameRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lastNameRequired;
      case 'Marathi':
        return MarathiLocalization.lastNameRequired;
      default:
        return EnglishLocalization.lastNameRequired;
    }
  }

  String get companyNameRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyNameRequired;
      case 'Marathi':
        return MarathiLocalization.companyNameRequired;
      default:
        return EnglishLocalization.companyNameRequired;
    }
  }

  String get firstLastNameRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.firstLastNameRequired;
      case 'Marathi':
        return MarathiLocalization.firstLastNameRequired;
      default:
        return EnglishLocalization.firstLastNameRequired;
    }
  }

  String get companyNameIsRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyNameIsRequired;
      case 'Marathi':
        return MarathiLocalization.companyNameIsRequired;
      default:
        return EnglishLocalization.companyNameIsRequired;
    }
  }

  String get supplierAddedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierAddedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.supplierAddedSuccessfully;
      default:
        return EnglishLocalization.supplierAddedSuccessfully;
    }
  }

  String get companyAddedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyAddedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.companyAddedSuccessfully;
      default:
        return EnglishLocalization.companyAddedSuccessfully;
    }
  }

  String get errorAddingSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorAddingSupplier;
      case 'Marathi':
        return MarathiLocalization.errorAddingSupplier;
      default:
        return EnglishLocalization.errorAddingSupplier;
    }
  }

  String get errorAddingCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorAddingCompany;
      case 'Marathi':
        return MarathiLocalization.errorAddingCompany;
      default:
        return EnglishLocalization.errorAddingCompany;
    }
  }

  String get pleaseSelectProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectProduct;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectProduct;
      default:
        return EnglishLocalization.pleaseSelectProduct;
    }
  }

  String get pleaseSelectSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectSupplier;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectSupplier;
      default:
        return EnglishLocalization.pleaseSelectSupplier;
    }
  }

  String get pleaseSelectCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectCompany;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectCompany;
      default:
        return EnglishLocalization.pleaseSelectCompany;
    }
  }

  String get pleaseSelectProductionDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectProductionDate;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectProductionDate;
      default:
        return EnglishLocalization.pleaseSelectProductionDate;
    }
  }

  String get pleaseSelectExpiryDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectExpiryDate;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectExpiryDate;
      default:
        return EnglishLocalization.pleaseSelectExpiryDate;
    }
  }

  String get expiryBeforeProduction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiryBeforeProduction;
      case 'Marathi':
        return MarathiLocalization.expiryBeforeProduction;
      default:
        return EnglishLocalization.expiryBeforeProduction;
    }
  }

  String get pleaseEnterValidQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidQuantity;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidQuantity;
      default:
        return EnglishLocalization.pleaseEnterValidQuantity;
    }
  }

  String get pleaseEnterValidPurchasePrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidPurchasePrice;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidPurchasePrice;
      default:
        return EnglishLocalization.pleaseEnterValidPurchasePrice;
    }
  }

  String get pleaseEnterValidSalesPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidSalesPrice;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidSalesPrice;
      default:
        return EnglishLocalization.pleaseEnterValidSalesPrice;
    }
  }

  String get salePriceMustExceedPurchasePrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salePriceMustExceedPurchasePrice;
      case 'Marathi':
        return MarathiLocalization.salePriceMustExceedPurchasePrice;
      default:
        return EnglishLocalization.salePriceMustExceedPurchasePrice;
    }
  }

  String get error {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.error;
      case 'Marathi':
        return MarathiLocalization.error;
      default:
        return EnglishLocalization.error;
    }
  }

  // Billing Page
  String get createBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createBill;
      case 'Marathi':
        return MarathiLocalization.createBill;
      default:
        return EnglishLocalization.createBill;
    }
  }

  String get customerOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerOptional;
      case 'Marathi':
        return MarathiLocalization.customerOptional;
      default:
        return EnglishLocalization.customerOptional;
    }
  }

  String get searchExistingCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchExistingCustomer;
      case 'Marathi':
        return MarathiLocalization.searchExistingCustomer;
      default:
        return EnglishLocalization.searchExistingCustomer;
    }
  }

  String get name {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.name;
      case 'Marathi':
        return MarathiLocalization.name;
      default:
        return EnglishLocalization.name;
    }
  }

  String get phone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.phone;
      case 'Marathi':
        return MarathiLocalization.phone;
      default:
        return EnglishLocalization.phone;
    }
  }

  String get enterProductCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterProductCode;
      case 'Marathi':
        return MarathiLocalization.enterProductCode;
      default:
        return EnglishLocalization.enterProductCode;
    }
  }

  String get add {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.add;
      case 'Marathi':
        return MarathiLocalization.add;
      default:
        return EnglishLocalization.add;
    }
  }

  String get searchProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchProduct;
      case 'Marathi':
        return MarathiLocalization.searchProduct;
      default:
        return EnglishLocalization.searchProduct;
    }
  }

  String get orderItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderItems;
      case 'Marathi':
        return MarathiLocalization.orderItems;
      default:
        return EnglishLocalization.orderItems;
    }
  }

  String get billItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billItems;
      case 'Marathi':
        return MarathiLocalization.billItems;
      default:
        return EnglishLocalization.billItems;
    }
  }

  String get discount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.discount;
      case 'Marathi':
        return MarathiLocalization.discount;
      default:
        return EnglishLocalization.discount;
    }
  }

  String get payment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payment;
      case 'Marathi':
        return MarathiLocalization.payment;
      default:
        return EnglishLocalization.payment;
    }
  }

  String get fullPayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fullPayment;
      case 'Marathi':
        return MarathiLocalization.fullPayment;
      default:
        return EnglishLocalization.fullPayment;
    }
  }

  String get partialPayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.partialPayment;
      case 'Marathi':
        return MarathiLocalization.partialPayment;
      default:
        return EnglishLocalization.partialPayment;
    }
  }

  String get receivedAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receivedAmount;
      case 'Marathi':
        return MarathiLocalization.receivedAmount;
      default:
        return EnglishLocalization.receivedAmount;
    }
  }

  String get selectCustomerToTrack {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectCustomerToTrack;
      case 'Marathi':
        return MarathiLocalization.selectCustomerToTrack;
      default:
        return EnglishLocalization.selectCustomerToTrack;
    }
  }

  String get billTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billTotal;
      case 'Marathi':
        return MarathiLocalization.billTotal;
      default:
        return EnglishLocalization.billTotal;
    }
  }

  String get received {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.received;
      case 'Marathi':
        return MarathiLocalization.received;
      default:
        return EnglishLocalization.received;
    }
  }

  String get pending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pending;
      case 'Marathi':
        return MarathiLocalization.pending;
      default:
        return EnglishLocalization.pending;
    }
  }

  String get subtotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subtotal;
      case 'Marathi':
        return MarathiLocalization.subtotal;
      default:
        return EnglishLocalization.subtotal;
    }
  }

  String get finalTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.finalTotal;
      case 'Marathi':
        return MarathiLocalization.finalTotal;
      default:
        return EnglishLocalization.finalTotal;
    }
  }

  String get saveBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveBill;
      case 'Marathi':
        return MarathiLocalization.saveBill;
      default:
        return EnglishLocalization.saveBill;
    }
  }

  String get billSavedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billSavedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.billSavedSuccessfully;
      default:
        return EnglishLocalization.billSavedSuccessfully;
    }
  }

  String get customer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customer;
      case 'Marathi':
        return MarathiLocalization.customer;
      default:
        return EnglishLocalization.customer;
    }
  }

  String get total {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.total;
      case 'Marathi':
        return MarathiLocalization.total;
      default:
        return EnglishLocalization.total;
    }
  }

  String get share {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.share;
      case 'Marathi':
        return MarathiLocalization.share;
      default:
        return EnglishLocalization.share;
    }
  }

  String get savePdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.savePdf;
      case 'Marathi':
        return MarathiLocalization.savePdf;
      default:
        return EnglishLocalization.savePdf;
    }
  }

  String get printToPOS {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printToPOS;
      case 'Marathi':
        return MarathiLocalization.printToPOS;
      default:
        return EnglishLocalization.printToPOS;
    }
  }

  String get done {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.done;
      case 'Marathi':
        return MarathiLocalization.done;
      default:
        return EnglishLocalization.done;
    }
  }

  String get addItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addItems;
      case 'Marathi':
        return MarathiLocalization.addItems;
      default:
        return EnglishLocalization.addItems;
    }
  }

  String get tapToAddItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapToAddItems;
      case 'Marathi':
        return MarathiLocalization.tapToAddItems;
      default:
        return EnglishLocalization.tapToAddItems;
    }
  }

  String get selectCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectCustomer;
      case 'Marathi':
        return MarathiLocalization.selectCustomer;
      default:
        return EnglishLocalization.selectCustomer;
    }
  }

  String get chooseFromExisting {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chooseFromExisting;
      case 'Marathi':
        return MarathiLocalization.chooseFromExisting;
      default:
        return EnglishLocalization.chooseFromExisting;
    }
  }

  String get searchByNameOrPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchByNameOrPhone;
      case 'Marathi':
        return MarathiLocalization.searchByNameOrPhone;
      default:
        return EnglishLocalization.searchByNameOrPhone;
    }
  }

  String get noCustomersFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCustomersFound;
      case 'Marathi':
        return MarathiLocalization.noCustomersFound;
      default:
        return EnglishLocalization.noCustomersFound;
    }
  }

  String get maxStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.maxStock;
      case 'Marathi':
        return MarathiLocalization.maxStock;
      default:
        return EnglishLocalization.maxStock;
    }
  }

  String get added {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.added;
      case 'Marathi':
        return MarathiLocalization.added;
      default:
        return EnglishLocalization.added;
    }
  }

  String get productNotFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productNotFound;
      case 'Marathi':
        return MarathiLocalization.productNotFound;
      default:
        return EnglishLocalization.productNotFound;
    }
  }

  String get pleaseAddAtLeastOneItem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseAddAtLeastOneItem;
      case 'Marathi':
        return MarathiLocalization.pleaseAddAtLeastOneItem;
      default:
        return EnglishLocalization.pleaseAddAtLeastOneItem;
    }
  }

  String get pleaseEnterValidNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidNumber;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidNumber;
      default:
        return EnglishLocalization.pleaseEnterValidNumber;
    }
  }

  String get errorSavingBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingBill;
      case 'Marathi':
        return MarathiLocalization.errorSavingBill;
      default:
        return EnglishLocalization.errorSavingBill;
    }
  }

  String get pdfSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfSaved;
      case 'Marathi':
        return MarathiLocalization.pdfSaved;
      default:
        return EnglishLocalization.pdfSaved;
    }
  }

  String get preparingPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.preparingPdf;
      case 'Marathi':
        return MarathiLocalization.preparingPdf;
      default:
        return EnglishLocalization.preparingPdf;
    }
  }

  String get errorSavingPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingPdf;
      case 'Marathi':
        return MarathiLocalization.errorSavingPdf;
      default:
        return EnglishLocalization.errorSavingPdf;
    }
  }

  String get errorSharingBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSharingBill;
      case 'Marathi':
        return MarathiLocalization.errorSharingBill;
      default:
        return EnglishLocalization.errorSharingBill;
    }
  }

  String get failedToConnect {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToConnect;
      case 'Marathi':
        return MarathiLocalization.failedToConnect;
      default:
        return EnglishLocalization.failedToConnect;
    }
  }

  String get billPrintedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billPrintedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.billPrintedSuccessfully;
      default:
        return EnglishLocalization.billPrintedSuccessfully;
    }
  }

  String get printFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printFailed;
      case 'Marathi':
        return MarathiLocalization.printFailed;
      default:
        return EnglishLocalization.printFailed;
    }
  }

  String get errorPrinting {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorPrinting;
      case 'Marathi':
        return MarathiLocalization.errorPrinting;
      default:
        return EnglishLocalization.errorPrinting;
    }
  }

  String get na {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.na;
      case 'Marathi':
        return MarathiLocalization.na;
      default:
        return EnglishLocalization.na;
    }
  }

  String get chooseFromExistingCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chooseFromExistingCustomers;
      case 'Marathi':
        return MarathiLocalization.chooseFromExistingCustomers;
      default:
        return EnglishLocalization.chooseFromExistingCustomers;
    }
  }

  String get selectCustomerForPending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectCustomerForPending;
      case 'Marathi':
        return MarathiLocalization.selectCustomerForPending;
      default:
        return EnglishLocalization.selectCustomerForPending;
    }
  }

  String get enterPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterPercent;
      case 'Marathi':
        return MarathiLocalization.enterPercent;
      default:
        return EnglishLocalization.enterPercent;
    }
  }

  String get enterAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterAmount;
      case 'Marathi':
        return MarathiLocalization.enterAmount;
      default:
        return EnglishLocalization.enterAmount;
    }
  }

  // Bill History Page getters
  String get billsHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billsHistory;
      case 'Marathi':
        return MarathiLocalization.billsHistory;
      default:
        return EnglishLocalization.billsHistory;
    }
  }

  String get viewAllTransactions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewAllTransactions;
      case 'Marathi':
        return MarathiLocalization.viewAllTransactions;
      default:
        return EnglishLocalization.viewAllTransactions;
    }
  }

  String get totalBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalBills;
      case 'Marathi':
        return MarathiLocalization.totalBills;
      default:
        return EnglishLocalization.totalBills;
    }
  }

  String get avgBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.avgBill;
      case 'Marathi':
        return MarathiLocalization.avgBill;
      default:
        return EnglishLocalization.avgBill;
    }
  }

  String get searchBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchBills;
      case 'Marathi':
        return MarathiLocalization.searchBills;
      default:
        return EnglishLocalization.searchBills;
    }
  }

  String get newest {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newest;
      case 'Marathi':
        return MarathiLocalization.newest;
      default:
        return EnglishLocalization.newest;
    }
  }

  String get oldest {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.oldest;
      case 'Marathi':
        return MarathiLocalization.oldest;
      default:
        return EnglishLocalization.oldest;
    }
  }

  String get highest {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.highest;
      case 'Marathi':
        return MarathiLocalization.highest;
      default:
        return EnglishLocalization.highest;
    }
  }

  String get lowest {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowest;
      case 'Marathi':
        return MarathiLocalization.lowest;
      default:
        return EnglishLocalization.lowest;
    }
  }

  String get noBillsFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noBillsFound;
      case 'Marathi':
        return MarathiLocalization.noBillsFound;
      default:
        return EnglishLocalization.noBillsFound;
    }
  }

  String get clearFilters {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearFilters;
      case 'Marathi':
        return MarathiLocalization.clearFilters;
      default:
        return EnglishLocalization.clearFilters;
    }
  }

  String get printPreview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printPreview;
      case 'Marathi':
        return MarathiLocalization.printPreview;
      default:
        return EnglishLocalization.printPreview;
    }
  }

  String get unknown {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unknown;
      case 'Marathi':
        return MarathiLocalization.unknown;
      default:
        return EnglishLocalization.unknown;
    }
  }

  String get open {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.open;
      case 'Marathi':
        return MarathiLocalization.open;
      default:
        return EnglishLocalization.open;
    }
  }

  String get print {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.print;
      case 'Marathi':
        return MarathiLocalization.print;
      default:
        return EnglishLocalization.print;
    }
  }

  // Product Management Page
  String get productManagement {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productManagement;
      case 'Marathi':
        return MarathiLocalization.productManagement;
      default:
        return EnglishLocalization.productManagement;
    }
  }

  String get noProductsMatchFilter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsMatchFilter;
      case 'Marathi':
        return MarathiLocalization.noProductsMatchFilter;
      default:
        return EnglishLocalization.noProductsMatchFilter;
    }
  }

  String get editProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editProduct;
      case 'Marathi':
        return MarathiLocalization.editProduct;
      default:
        return EnglishLocalization.editProduct;
    }
  }

  String get deleteProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteProduct;
      case 'Marathi':
        return MarathiLocalization.deleteProduct;
      default:
        return EnglishLocalization.deleteProduct;
    }
  }

  String get initialStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.initialStock;
      case 'Marathi':
        return MarathiLocalization.initialStock;
      default:
        return EnglishLocalization.initialStock;
    }
  }

  String get purchasePriceReadOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePriceReadOnly;
      case 'Marathi':
        return MarathiLocalization.purchasePriceReadOnly;
      default:
        return EnglishLocalization.purchasePriceReadOnly;
    }
  }

  String get salesPriceReadOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salesPriceReadOnly;
      case 'Marathi':
        return MarathiLocalization.salesPriceReadOnly;
      default:
        return EnglishLocalization.salesPriceReadOnly;
    }
  }

  String get currentStockReadOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.currentStockReadOnly;
      case 'Marathi':
        return MarathiLocalization.currentStockReadOnly;
      default:
        return EnglishLocalization.currentStockReadOnly;
    }
  }

  String get updatedFromPurchasePage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.updatedFromPurchasePage;
      case 'Marathi':
        return MarathiLocalization.updatedFromPurchasePage;
      default:
        return EnglishLocalization.updatedFromPurchasePage;
    }
  }

  String get minStockLevel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.minStockLevel;
      case 'Marathi':
        return MarathiLocalization.minStockLevel;
      default:
        return EnglishLocalization.minStockLevel;
    }
  }

  String get description {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.description;
      case 'Marathi':
        return MarathiLocalization.description;
      default:
        return EnglishLocalization.description;
    }
  }

  String get requiredWhenGstApplied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.requiredWhenGstApplied;
      case 'Marathi':
        return MarathiLocalization.requiredWhenGstApplied;
      default:
        return EnglishLocalization.requiredWhenGstApplied;
    }
  }

  String get filterProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.filterProducts;
      case 'Marathi':
        return MarathiLocalization.filterProducts;
      default:
        return EnglishLocalization.filterProducts;
    }
  }

  String get selectCategory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectCategory;
      case 'Marathi':
        return MarathiLocalization.selectCategory;
      default:
        return EnglishLocalization.selectCategory;
    }
  }

  String get category {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.category;
      case 'Marathi':
        return MarathiLocalization.category;
      default:
        return EnglishLocalization.category;
    }
  }

  String get priceRange {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.priceRange;
      case 'Marathi':
        return MarathiLocalization.priceRange;
      default:
        return EnglishLocalization.priceRange;
    }
  }

  String get minPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.minPrice;
      case 'Marathi':
        return MarathiLocalization.minPrice;
      default:
        return EnglishLocalization.minPrice;
    }
  }

  String get maxPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.maxPrice;
      case 'Marathi':
        return MarathiLocalization.maxPrice;
      default:
        return EnglishLocalization.maxPrice;
    }
  }

  String get stockRange {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockRange;
      case 'Marathi':
        return MarathiLocalization.stockRange;
      default:
        return EnglishLocalization.stockRange;
    }
  }

  String get apply {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.apply;
      case 'Marathi':
        return MarathiLocalization.apply;
      default:
        return EnglishLocalization.apply;
    }
  }

  String get deleteConfirmation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteConfirmation;
      case 'Marathi':
        return MarathiLocalization.deleteConfirmation;
      default:
        return EnglishLocalization.deleteConfirmation;
    }
  }

  String get actionCannotBeUndone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.actionCannotBeUndone;
      case 'Marathi':
        return MarathiLocalization.actionCannotBeUndone;
      default:
        return EnglishLocalization.actionCannotBeUndone;
    }
  }

  String get productUpdatedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productUpdatedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.productUpdatedSuccessfully;
      default:
        return EnglishLocalization.productUpdatedSuccessfully;
    }
  }

  String get productDeletedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productDeletedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.productDeletedSuccessfully;
      default:
        return EnglishLocalization.productDeletedSuccessfully;
    }
  }

  String get filters {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.filters;
      case 'Marathi':
        return MarathiLocalization.filters;
      default:
        return EnglishLocalization.filters;
    }
  }

  String get allCategories {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allCategories;
      case 'Marathi':
        return MarathiLocalization.allCategories;
      default:
        return EnglishLocalization.allCategories;
    }
  }

  // Company Page
  String get myCompanies {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.myCompanies;
      case 'Marathi':
        return MarathiLocalization.myCompanies;
      default:
        return EnglishLocalization.myCompanies;
    }
  }

  String get manageYourBusinesses {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.manageYourBusinesses;
      case 'Marathi':
        return MarathiLocalization.manageYourBusinesses;
      default:
        return EnglishLocalization.manageYourBusinesses;
    }
  }

  String get searchCompanies {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchCompanies;
      case 'Marathi':
        return MarathiLocalization.searchCompanies;
      default:
        return EnglishLocalization.searchCompanies;
    }
  }

  String get noCompaniesYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCompaniesYet;
      case 'Marathi':
        return MarathiLocalization.noCompaniesYet;
      default:
        return EnglishLocalization.noCompaniesYet;
    }
  }

  String get createFirstCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createFirstCompany;
      case 'Marathi':
        return MarathiLocalization.createFirstCompany;
      default:
        return EnglishLocalization.createFirstCompany;
    }
  }

  String get editCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editCompany;
      case 'Marathi':
        return MarathiLocalization.editCompany;
      default:
        return EnglishLocalization.editCompany;
    }
  }

  String get selectContactPerson {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectContactPerson;
      case 'Marathi':
        return MarathiLocalization.selectContactPerson;
      default:
        return EnglishLocalization.selectContactPerson;
    }
  }

  String get contactPersonSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactPersonSupplier;
      case 'Marathi':
        return MarathiLocalization.contactPersonSupplier;
      default:
        return EnglishLocalization.contactPersonSupplier;
    }
  }

  String get selectASupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectASupplier;
      case 'Marathi':
        return MarathiLocalization.selectASupplier;
      default:
        return EnglishLocalization.selectASupplier;
    }
  }

  String get searchByNameOrContact {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchByNameOrContact;
      case 'Marathi':
        return MarathiLocalization.searchByNameOrContact;
      default:
        return EnglishLocalization.searchByNameOrContact;
    }
  }

  String get noSuppliersYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSuppliersYet;
      case 'Marathi':
        return MarathiLocalization.noSuppliersYet;
      default:
        return EnglishLocalization.noSuppliersYet;
    }
  }

  String get addSuppliersFirst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addSuppliersFirst;
      case 'Marathi':
        return MarathiLocalization.addSuppliersFirst;
      default:
        return EnglishLocalization.addSuppliersFirst;
    }
  }

  String get pleaseSelectContactPerson {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectContactPerson;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectContactPerson;
      default:
        return EnglishLocalization.pleaseSelectContactPerson;
    }
  }

  String get companyUpdatedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyUpdatedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.companyUpdatedSuccessfully;
      default:
        return EnglishLocalization.companyUpdatedSuccessfully;
    }
  }

  String get deleteCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteCompany;
      case 'Marathi':
        return MarathiLocalization.deleteCompany;
      default:
        return EnglishLocalization.deleteCompany;
    }
  }

  String get deleteCompanyConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteCompanyConfirm;
      case 'Marathi':
        return MarathiLocalization.deleteCompanyConfirm;
      default:
        return EnglishLocalization.deleteCompanyConfirm;
    }
  }

  String get companyDeletedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyDeletedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.companyDeletedSuccessfully;
      default:
        return EnglishLocalization.companyDeletedSuccessfully;
    }
  }

  String get errorSavingCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingCompany;
      case 'Marathi':
        return MarathiLocalization.errorSavingCompany;
      default:
        return EnglishLocalization.errorSavingCompany;
    }
  }

  String get errorDeletingCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorDeletingCompany;
      case 'Marathi':
        return MarathiLocalization.errorDeletingCompany;
      default:
        return EnglishLocalization.errorDeletingCompany;
    }
  }

  String get unknownCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unknownCompany;
      case 'Marathi':
        return MarathiLocalization.unknownCompany;
      default:
        return EnglishLocalization.unknownCompany;
    }
  }

  String get userNotAuthenticated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.userNotAuthenticated;
      case 'Marathi':
        return MarathiLocalization.userNotAuthenticated;
      default:
        return EnglishLocalization.userNotAuthenticated;
    }
  }

  // Supplier Page
  String get mySuppliers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.mySuppliers;
      case 'Marathi':
        return MarathiLocalization.mySuppliers;
      default:
        return EnglishLocalization.mySuppliers;
    }
  }

  String get manageYourVendors {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.manageYourVendors;
      case 'Marathi':
        return MarathiLocalization.manageYourVendors;
      default:
        return EnglishLocalization.manageYourVendors;
    }
  }

  String get editSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editSupplier;
      case 'Marathi':
        return MarathiLocalization.editSupplier;
      default:
        return EnglishLocalization.editSupplier;
    }
  }

  String get searchSuppliers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchSuppliers;
      case 'Marathi':
        return MarathiLocalization.searchSuppliers;
      default:
        return EnglishLocalization.searchSuppliers;
    }
  }

  String get noSuppliersYetPage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSuppliersYetPage;
      case 'Marathi':
        return MarathiLocalization.noSuppliersYetPage;
      default:
        return EnglishLocalization.noSuppliersYetPage;
    }
  }

  String get createFirstSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createFirstSupplier;
      case 'Marathi':
        return MarathiLocalization.createFirstSupplier;
      default:
        return EnglishLocalization.createFirstSupplier;
    }
  }

  String get supplierUpdatedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierUpdatedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.supplierUpdatedSuccessfully;
      default:
        return EnglishLocalization.supplierUpdatedSuccessfully;
    }
  }

  String get supplierDeletedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierDeletedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.supplierDeletedSuccessfully;
      default:
        return EnglishLocalization.supplierDeletedSuccessfully;
    }
  }

  // Subscription Screen
  String get premiumFinancialSolutions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.premiumFinancialSolutions;
      case 'Marathi':
        return MarathiLocalization.premiumFinancialSolutions;
      default:
        return EnglishLocalization.premiumFinancialSolutions;
    }
  }

  String get subscriptionExpired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subscriptionExpired;
      case 'Marathi':
        return MarathiLocalization.subscriptionExpired;
      default:
        return EnglishLocalization.subscriptionExpired;
    }
  }

  String get premiumPlan {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.premiumPlan;
      case 'Marathi':
        return MarathiLocalization.premiumPlan;
      default:
        return EnglishLocalization.premiumPlan;
    }
  }

  String get perYear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.perYear;
      case 'Marathi':
        return MarathiLocalization.perYear;
      default:
        return EnglishLocalization.perYear;
    }
  }

  String get hurryUpFirstUsers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.hurryUpFirstUsers;
      case 'Marathi':
        return MarathiLocalization.hurryUpFirstUsers;
      default:
        return EnglishLocalization.hurryUpFirstUsers;
    }
  }

  String get offerFirst100Users {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.offerFirst100Users;
      case 'Marathi':
        return MarathiLocalization.offerFirst100Users;
      default:
        return EnglishLocalization.offerFirst100Users;
    }
  }

  String get justPerMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.justPerMonth;
      case 'Marathi':
        return MarathiLocalization.justPerMonth;
      default:
        return EnglishLocalization.justPerMonth;
    }
  }

  String justPerMonthAmount(String amount) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.justPerMonthAmount(amount);
      case 'Marathi':
        return MarathiLocalization.justPerMonthAmount(amount);
      default:
        return EnglishLocalization.justPerMonthAmount(amount);
    }
  }

  String get whatsIncluded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.whatsIncluded;
      case 'Marathi':
        return MarathiLocalization.whatsIncluded;
      default:
        return EnglishLocalization.whatsIncluded;
    }
  }

  String get everythingIncludedSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.everythingIncludedSubtitle;
      case 'Marathi':
        return MarathiLocalization.everythingIncludedSubtitle;
      default:
        return EnglishLocalization.everythingIncludedSubtitle;
    }
  }

  String get renewToKeepBilling {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.renewToKeepBilling;
      case 'Marathi':
        return MarathiLocalization.renewToKeepBilling;
      default:
        return EnglishLocalization.renewToKeepBilling;
    }
  }

  String get subscriptionEndedRenewBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subscriptionEndedRenewBody;
      case 'Marathi':
        return MarathiLocalization.subscriptionEndedRenewBody;
      default:
        return EnglishLocalization.subscriptionEndedRenewBody;
    }
  }

  String get unlimitedBillGeneration {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unlimitedBillGeneration;
      case 'Marathi':
        return MarathiLocalization.unlimitedBillGeneration;
      default:
        return EnglishLocalization.unlimitedBillGeneration;
    }
  }

  String get completeInventoryManagement {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.completeInventoryManagement;
      case 'Marathi':
        return MarathiLocalization.completeInventoryManagement;
      default:
        return EnglishLocalization.completeInventoryManagement;
    }
  }

  String get customerSupplierTracking {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerSupplierTracking;
      case 'Marathi':
        return MarathiLocalization.customerSupplierTracking;
      default:
        return EnglishLocalization.customerSupplierTracking;
    }
  }

  String get advancedReportsAnalytics {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.advancedReportsAnalytics;
      case 'Marathi':
        return MarathiLocalization.advancedReportsAnalytics;
      default:
        return EnglishLocalization.advancedReportsAnalytics;
    }
  }

  String get posPrinterSupport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.posPrinterSupport;
      case 'Marathi':
        return MarathiLocalization.posPrinterSupport;
      default:
        return EnglishLocalization.posPrinterSupport;
    }
  }

  String get cloudBackupPrioritySupport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cloudBackupPrioritySupport;
      case 'Marathi':
        return MarathiLocalization.cloudBackupPrioritySupport;
      default:
        return EnglishLocalization.cloudBackupPrioritySupport;
    }
  }

  String get subscribeNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subscribeNow;
      case 'Marathi':
        return MarathiLocalization.subscribeNow;
      default:
        return EnglishLocalization.subscribeNow;
    }
  }

  String get renewNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.renewNow;
      case 'Marathi':
        return MarathiLocalization.renewNow;
      default:
        return EnglishLocalization.renewNow;
    }
  }

  String get needHelpContactUs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.needHelpContactUs;
      case 'Marathi':
        return MarathiLocalization.needHelpContactUs;
      default:
        return EnglishLocalization.needHelpContactUs;
    }
  }

  String get poweredBy {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.poweredBy;
      case 'Marathi':
        return MarathiLocalization.poweredBy;
      default:
        return EnglishLocalization.poweredBy;
    }
  }

  String get chaturbhujSolutions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chaturbhujSolutions;
      case 'Marathi':
        return MarathiLocalization.chaturbhujSolutions;
      default:
        return EnglishLocalization.chaturbhujSolutions;
    }
  }

  String get amountToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.amountToPay;
      case 'Marathi':
        return MarathiLocalization.amountToPay;
      default:
        return EnglishLocalization.amountToPay;
    }
  }

  String get oneYearSubscription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.oneYearSubscription;
      case 'Marathi':
        return MarathiLocalization.oneYearSubscription;
      default:
        return EnglishLocalization.oneYearSubscription;
    }
  }

  String get scanQRCodeToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanQRCodeToPay;
      case 'Marathi':
        return MarathiLocalization.scanQRCodeToPay;
      default:
        return EnglishLocalization.scanQRCodeToPay;
    }
  }

  String get payViaAnyUPIApp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payViaAnyUPIApp;
      case 'Marathi':
        return MarathiLocalization.payViaAnyUPIApp;
      default:
        return EnglishLocalization.payViaAnyUPIApp;
    }
  }

  String get important {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.important;
      case 'Marathi':
        return MarathiLocalization.important;
      default:
        return EnglishLocalization.important;
    }
  }

  String get pleaseShareScreenshotOn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseShareScreenshotOn;
      case 'Marathi':
        return MarathiLocalization.pleaseShareScreenshotOn;
      default:
        return EnglishLocalization.pleaseShareScreenshotOn;
    }
  }

  String get subscriptionActivatedWithin24Hours {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subscriptionActivatedWithin24Hours;
      case 'Marathi':
        return MarathiLocalization.subscriptionActivatedWithin24Hours;
      default:
        return EnglishLocalization.subscriptionActivatedWithin24Hours;
    }
  }

  String get phoneNumberCopied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.phoneNumberCopied;
      case 'Marathi':
        return MarathiLocalization.phoneNumberCopied;
      default:
        return EnglishLocalization.phoneNumberCopied;
    }
  }

  String get shareOnWhatsApp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareOnWhatsApp;
      case 'Marathi':
        return MarathiLocalization.shareOnWhatsApp;
      default:
        return EnglishLocalization.shareOnWhatsApp;
    }
  }

  String get callSupport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.callSupport;
      case 'Marathi':
        return MarathiLocalization.callSupport;
      default:
        return EnglishLocalization.callSupport;
    }
  }

  String get emailSupport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emailSupport;
      case 'Marathi':
        return MarathiLocalization.emailSupport;
      default:
        return EnglishLocalization.emailSupport;
    }
  }

  String get emailCopied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emailCopied;
      case 'Marathi':
        return MarathiLocalization.emailCopied;
      default:
        return EnglishLocalization.emailCopied;
    }
  }

  String get securePayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.securePayment;
      case 'Marathi':
        return MarathiLocalization.securePayment;
      default:
        return EnglishLocalization.securePayment;
    }
  }

  String get couldNotOpenWhatsApp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.couldNotOpenWhatsApp;
      case 'Marathi':
        return MarathiLocalization.couldNotOpenWhatsApp;
      default:
        return EnglishLocalization.couldNotOpenWhatsApp;
    }
  }

  String get payViaCashfree {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payViaCashfree;
      case 'Marathi':
        return MarathiLocalization.payViaCashfree;
      default:
        return EnglishLocalization.payViaCashfree;
    }
  }

  String get cashfreePaymentModesHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cashfreePaymentModesHint;
      case 'Marathi':
        return MarathiLocalization.cashfreePaymentModesHint;
      default:
        return EnglishLocalization.cashfreePaymentModesHint;
    }
  }

  String get cashfreePaymentInstructions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cashfreePaymentInstructions;
      case 'Marathi':
        return MarathiLocalization.cashfreePaymentInstructions;
      default:
        return EnglishLocalization.cashfreePaymentInstructions;
    }
  }

  String get securePaymentPoweredByCashfree {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.securePaymentPoweredByCashfree;
      case 'Marathi':
        return MarathiLocalization.securePaymentPoweredByCashfree;
      default:
        return EnglishLocalization.securePaymentPoweredByCashfree;
    }
  }

  String get paySecurely {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paySecurely;
      case 'Marathi':
        return MarathiLocalization.paySecurely;
      default:
        return EnglishLocalization.paySecurely;
    }
  }

  String get processingPayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.processingPayment;
      case 'Marathi':
        return MarathiLocalization.processingPayment;
      default:
        return EnglishLocalization.processingPayment;
    }
  }

  String get preparingSecurePayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.preparingSecurePayment;
      case 'Marathi':
        return MarathiLocalization.preparingSecurePayment;
      default:
        return EnglishLocalization.preparingSecurePayment;
    }
  }

  String get activatingSubscription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.activatingSubscription;
      case 'Marathi':
        return MarathiLocalization.activatingSubscription;
      default:
        return EnglishLocalization.activatingSubscription;
    }
  }

  String get subscriptionActivatedSuccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subscriptionActivatedSuccess;
      case 'Marathi':
        return MarathiLocalization.subscriptionActivatedSuccess;
      default:
        return EnglishLocalization.subscriptionActivatedSuccess;
    }
  }

  String get paymentReceivedActivatingSoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentReceivedActivatingSoon;
      case 'Marathi':
        return MarathiLocalization.paymentReceivedActivatingSoon;
      default:
        return EnglishLocalization.paymentReceivedActivatingSoon;
    }
  }

  String get paymentFailedTryAgain {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentFailedTryAgain;
      case 'Marathi':
        return MarathiLocalization.paymentFailedTryAgain;
      default:
        return EnglishLocalization.paymentFailedTryAgain;
    }
  }

  String get payViaGooglePlay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payViaGooglePlay;
      case 'Marathi':
        return MarathiLocalization.payViaGooglePlay;
      default:
        return EnglishLocalization.payViaGooglePlay;
    }
  }

  String get googlePlayPaymentModesHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.googlePlayPaymentModesHint;
      case 'Marathi':
        return MarathiLocalization.googlePlayPaymentModesHint;
      default:
        return EnglishLocalization.googlePlayPaymentModesHint;
    }
  }

  String get googlePlayPaymentInstructions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.googlePlayPaymentInstructions;
      case 'Marathi':
        return MarathiLocalization.googlePlayPaymentInstructions;
      default:
        return EnglishLocalization.googlePlayPaymentInstructions;
    }
  }

  String get payWithGooglePlay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payWithGooglePlay;
      case 'Marathi':
        return MarathiLocalization.payWithGooglePlay;
      default:
        return EnglishLocalization.payWithGooglePlay;
    }
  }

  String get restorePurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.restorePurchases;
      case 'Marathi':
        return MarathiLocalization.restorePurchases;
      default:
        return EnglishLocalization.restorePurchases;
    }
  }

  String get restoringPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.restoringPurchases;
      case 'Marathi':
        return MarathiLocalization.restoringPurchases;
      default:
        return EnglishLocalization.restoringPurchases;
    }
  }

  String get playProductNotReady {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.playProductNotReady;
      case 'Marathi':
        return MarathiLocalization.playProductNotReady;
      default:
        return EnglishLocalization.playProductNotReady;
    }
  }

  String get securePaymentPoweredByGooglePlay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.securePaymentPoweredByGooglePlay;
      case 'Marathi':
        return MarathiLocalization.securePaymentPoweredByGooglePlay;
      default:
        return EnglishLocalization.securePaymentPoweredByGooglePlay;
    }
  }

  // Supplier/Company Code fields
  String get supplierCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierCode;
      case 'Marathi':
        return MarathiLocalization.supplierCode;
      default:
        return EnglishLocalization.supplierCode;
    }
  }

  String get companyCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyCode;
      case 'Marathi':
        return MarathiLocalization.companyCode;
      default:
        return EnglishLocalization.companyCode;
    }
  }

  String get supplierCodeRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierCodeRequired;
      case 'Marathi':
        return MarathiLocalization.supplierCodeRequired;
      default:
        return EnglishLocalization.supplierCodeRequired;
    }
  }

  String get companyCodeRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyCodeRequired;
      case 'Marathi':
        return MarathiLocalization.companyCodeRequired;
      default:
        return EnglishLocalization.companyCodeRequired;
    }
  }

  String get supplierCodeAlreadyExists {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierCodeAlreadyExists;
      case 'Marathi':
        return MarathiLocalization.supplierCodeAlreadyExists;
      default:
        return EnglishLocalization.supplierCodeAlreadyExists;
    }
  }

  String get companyCodeAlreadyExists {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companyCodeAlreadyExists;
      case 'Marathi':
        return MarathiLocalization.companyCodeAlreadyExists;
      default:
        return EnglishLocalization.companyCodeAlreadyExists;
    }
  }

  String get addYourFirstCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addYourFirstCompany;
      case 'Marathi':
        return MarathiLocalization.addYourFirstCompany;
      default:
        return EnglishLocalization.addYourFirstCompany;
    }
  }

  String get addCompanyNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCompanyNow;
      case 'Marathi':
        return MarathiLocalization.addCompanyNow;
      default:
        return EnglishLocalization.addCompanyNow;
    }
  }

  // Billing - Batch Selection
  String get selectStockEntry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectStockEntry;
      case 'Marathi':
        return MarathiLocalization.selectStockEntry;
      default:
        return EnglishLocalization.selectStockEntry;
    }
  }

  String get chooseSpecificBatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chooseSpecificBatch;
      case 'Marathi':
        return MarathiLocalization.chooseSpecificBatch;
      default:
        return EnglishLocalization.chooseSpecificBatch;
    }
  }

  String get availableEntries {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.availableEntries;
      case 'Marathi':
        return MarathiLocalization.availableEntries;
      default:
        return EnglishLocalization.availableEntries;
    }
  }

  String get batch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.batch;
      case 'Marathi':
        return MarathiLocalization.batch;
      default:
        return EnglishLocalization.batch;
    }
  }

  String get purchasedOn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasedOn;
      case 'Marathi':
        return MarathiLocalization.purchasedOn;
      default:
        return EnglishLocalization.purchasedOn;
    }
  }

  String get pcsAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pcsAvailable;
      case 'Marathi':
        return MarathiLocalization.pcsAvailable;
      default:
        return EnglishLocalization.pcsAvailable;
    }
  }

  String get sellPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sellPrice;
      case 'Marathi':
        return MarathiLocalization.sellPrice;
      default:
        return EnglishLocalization.sellPrice;
    }
  }

  String get costPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.costPrice;
      case 'Marathi':
        return MarathiLocalization.costPrice;
      default:
        return EnglishLocalization.costPrice;
    }
  }

  String get fifoRecommended {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fifoRecommended;
      case 'Marathi':
        return MarathiLocalization.fifoRecommended;
      default:
        return EnglishLocalization.fifoRecommended;
    }
  }

  String get oldestBatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.oldestBatch;
      case 'Marathi':
        return MarathiLocalization.oldestBatch;
      default:
        return EnglishLocalization.oldestBatch;
    }
  }

  String get selectThisEntry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectThisEntry;
      case 'Marathi':
        return MarathiLocalization.selectThisEntry;
      default:
        return EnglishLocalization.selectThisEntry;
    }
  }

  String get enterQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterQuantity;
      case 'Marathi':
        return MarathiLocalization.enterQuantity;
      default:
        return EnglishLocalization.enterQuantity;
    }
  }

  String get quantityExceedsStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quantityExceedsStock;
      case 'Marathi':
        return MarathiLocalization.quantityExceedsStock;
      default:
        return EnglishLocalization.quantityExceedsStock;
    }
  }

  String get addToBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addToBill;
      case 'Marathi':
        return MarathiLocalization.addToBill;
      default:
        return EnglishLocalization.addToBill;
    }
  }

  String get variants {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.variants;
      case 'Marathi':
        return MarathiLocalization.variants;
      default:
        return EnglishLocalization.variants;
    }
  }

  String get totalAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalAvailable;
      case 'Marathi':
        return MarathiLocalization.totalAvailable;
      default:
        return EnglishLocalization.totalAvailable;
    }
  }

  String get searchBatches {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchBatches;
      case 'Marathi':
        return MarathiLocalization.searchBatches;
      default:
        return EnglishLocalization.searchBatches;
    }
  }

  String get productCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productCode;
      case 'Marathi':
        return MarathiLocalization.productCode;
      default:
        return EnglishLocalization.productCode;
    }
  }

  String get stockPackLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockPackLabel;
      case 'Marathi':
        return MarathiLocalization.stockPackLabel;
      default:
        return EnglishLocalization.stockPackLabel;
    }
  }

  String get stockRackLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockRackLabel;
      case 'Marathi':
        return MarathiLocalization.stockRackLabel;
      default:
        return EnglishLocalization.stockRackLabel;
    }
  }

  String get stockCodeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockCodeLabel;
      case 'Marathi':
        return MarathiLocalization.stockCodeLabel;
      default:
        return EnglishLocalization.stockCodeLabel;
    }
  }

  String get noBatchesFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noBatchesFound;
      case 'Marathi':
        return MarathiLocalization.noBatchesFound;
      default:
        return EnglishLocalization.noBatchesFound;
    }
  }

  // ═══════════════════════════════════════════════════ Bill Details Dialog (Bills History) ═══════════════════════════════════════════════════

  String get billDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billDetails;
      case 'Marathi':
        return MarathiLocalization.billDetails;
      default:
        return EnglishLocalization.billDetails;
    }
  }

  String get soldItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.soldItems;
      case 'Marathi':
        return MarathiLocalization.soldItems;
      default:
        return EnglishLocalization.soldItems;
    }
  }

  String get billNo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billNo;
      case 'Marathi':
        return MarathiLocalization.billNo;
      default:
        return EnglishLocalization.billNo;
    }
  }

  String get mobile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.mobile;
      case 'Marathi':
        return MarathiLocalization.mobile;
      default:
        return EnglishLocalization.mobile;
    }
  }

  String get totalQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalQuantity;
      case 'Marathi':
        return MarathiLocalization.totalQuantity;
      default:
        return EnglishLocalization.totalQuantity;
    }
  }

  String get billTotalLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billTotalLabel;
      case 'Marathi':
        return MarathiLocalization.billTotalLabel;
      default:
        return EnglishLocalization.billTotalLabel;
    }
  }

  String get returnDeduction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnDeduction;
      case 'Marathi':
        return MarathiLocalization.returnDeduction;
      default:
        return EnglishLocalization.returnDeduction;
    }
  }

  String get finalPayable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.finalPayable;
      case 'Marathi':
        return MarathiLocalization.finalPayable;
      default:
        return EnglishLocalization.finalPayable;
    }
  }

  String get finalAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.finalAmount;
      case 'Marathi':
        return MarathiLocalization.finalAmount;
      default:
        return EnglishLocalization.finalAmount;
    }
  }

  String get fullyReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fullyReturned;
      case 'Marathi':
        return MarathiLocalization.fullyReturned;
      default:
        return EnglishLocalization.fullyReturned;
    }
  }

  String get partialReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.partialReturn;
      case 'Marathi':
        return MarathiLocalization.partialReturn;
      default:
        return EnglishLocalization.partialReturn;
    }
  }

  String returnedQtyOfPurchased(String returned, String purchased) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnedQtyOfPurchased(returned, purchased);
      case 'Marathi':
        return MarathiLocalization.returnedQtyOfPurchased(returned, purchased);
      default:
        return EnglishLocalization.returnedQtyOfPurchased(returned, purchased);
    }
  }

  String unitsAlreadyReturnedFromBatch(String qty) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsAlreadyReturnedFromBatch(qty);
      case 'Marathi':
        return MarathiLocalization.unitsAlreadyReturnedFromBatch(qty);
      default:
        return EnglishLocalization.unitsAlreadyReturnedFromBatch(qty);
    }
  }

  String unitsSoldAndReturnedFromBatch({
    required String sold,
    required String returned,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsSoldAndReturnedFromBatch(
          sold: sold,
          returned: returned,
        );
      case 'Marathi':
        return MarathiLocalization.unitsSoldAndReturnedFromBatch(
          sold: sold,
          returned: returned,
        );
      default:
        return EnglishLocalization.unitsSoldAndReturnedFromBatch(
          sold: sold,
          returned: returned,
        );
    }
  }

  String get statusFullyReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.statusFullyReturned;
      case 'Marathi':
        return MarathiLocalization.statusFullyReturned;
      default:
        return EnglishLocalization.statusFullyReturned;
    }
  }

  String get includeReturnedItemsInPrint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includeReturnedItemsInPrint;
      case 'Marathi':
        return MarathiLocalization.includeReturnedItemsInPrint;
      default:
        return EnglishLocalization.includeReturnedItemsInPrint;
    }
  }

  String get returnThisBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnThisBill;
      case 'Marathi':
        return MarathiLocalization.returnThisBill;
      default:
        return EnglishLocalization.returnThisBill;
    }
  }

  String get billReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billReturned;
      case 'Marathi':
        return MarathiLocalization.billReturned;
      default:
        return EnglishLocalization.billReturned;
    }
  }

  String get paidAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paidAmount;
      case 'Marathi':
        return MarathiLocalization.paidAmount;
      default:
        return EnglishLocalization.paidAmount;
    }
  }

  String get selectDateRange {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectDateRange;
      case 'Marathi':
        return MarathiLocalization.selectDateRange;
      default:
        return EnglishLocalization.selectDateRange;
    }
  }

  String get startDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.startDate;
      case 'Marathi':
        return MarathiLocalization.startDate;
      default:
        return EnglishLocalization.startDate;
    }
  }

  String get endDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.endDate;
      case 'Marathi':
        return MarathiLocalization.endDate;
      default:
        return EnglishLocalization.endDate;
    }
  }

  String get reset {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reset;
      case 'Marathi':
        return MarathiLocalization.reset;
      default:
        return EnglishLocalization.reset;
    }
  }

  String get product {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.product;
      case 'Marathi':
        return MarathiLocalization.product;
      default:
        return EnglishLocalization.product;
    }
  }

  String get rate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.rate;
      case 'Marathi':
        return MarathiLocalization.rate;
      default:
        return EnglishLocalization.rate;
    }
  }

  String get returnLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnLabel;
      case 'Marathi':
        return MarathiLocalization.returnLabel;
      default:
        return EnglishLocalization.returnLabel;
    }
  }

  String get errorLoadingBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingBills;
      case 'Marathi':
        return MarathiLocalization.errorLoadingBills;
      default:
        return EnglishLocalization.errorLoadingBills;
    }
  }

  String get errorSharingBillGeneric {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSharingBillGeneric;
      case 'Marathi':
        return MarathiLocalization.errorSharingBillGeneric;
      default:
        return EnglishLocalization.errorSharingBillGeneric;
    }
  }

  String get errorSavingPdfGeneric {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingPdfGeneric;
      case 'Marathi':
        return MarathiLocalization.errorSavingPdfGeneric;
      default:
        return EnglishLocalization.errorSavingPdfGeneric;
    }
  }

  String get errorPrintingBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorPrintingBill;
      case 'Marathi':
        return MarathiLocalization.errorPrintingBill;
      default:
        return EnglishLocalization.errorPrintingBill;
    }
  }

  String get totalReturns {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalReturns;
      case 'Marathi':
        return MarathiLocalization.totalReturns;
      default:
        return EnglishLocalization.totalReturns;
    }
  }

  // ═══════════════════════════════════════════════════ Dashboard Page ═══════════════════════════════════════════════════

  String get exitApp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exitApp;
      case 'Marathi':
        return MarathiLocalization.exitApp;
      default:
        return EnglishLocalization.exitApp;
    }
  }

  String get exitAppConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exitAppConfirm;
      case 'Marathi':
        return MarathiLocalization.exitAppConfirm;
      default:
        return EnglishLocalization.exitAppConfirm;
    }
  }

  String get exit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exit;
      case 'Marathi':
        return MarathiLocalization.exit;
      default:
        return EnglishLocalization.exit;
    }
  }

  String get selectLanguage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectLanguage;
      case 'Marathi':
        return MarathiLocalization.selectLanguage;
      default:
        return EnglishLocalization.selectLanguage;
    }
  }

  String get languageChangedTo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.languageChangedTo;
      case 'Marathi':
        return MarathiLocalization.languageChangedTo;
      default:
        return EnglishLocalization.languageChangedTo;
    }
  }

  String get unableToRefresh {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unableToRefresh;
      case 'Marathi':
        return MarathiLocalization.unableToRefresh;
      default:
        return EnglishLocalization.unableToRefresh;
    }
  }

  String get retry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.retry;
      case 'Marathi':
        return MarathiLocalization.retry;
      default:
        return EnglishLocalization.retry;
    }
  }

  String get custom {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.custom;
      case 'Marathi':
        return MarathiLocalization.custom;
      default:
        return EnglishLocalization.custom;
    }
  }

  String get returns {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returns;
      case 'Marathi':
        return MarathiLocalization.returns;
      default:
        return EnglishLocalization.returns;
    }
  }

  String get netSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.netSales;
      case 'Marathi':
        return MarathiLocalization.netSales;
      default:
        return EnglishLocalization.netSales;
    }
  }

  String get afterReturnsDeducted {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.afterReturnsDeducted;
      case 'Marathi':
        return MarathiLocalization.afterReturnsDeducted;
      default:
        return EnglishLocalization.afterReturnsDeducted;
    }
  }

  String get stockAndPayments {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockAndPayments;
      case 'Marathi':
        return MarathiLocalization.stockAndPayments;
      default:
        return EnglishLocalization.stockAndPayments;
    }
  }

  String get paymentStatus {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentStatus;
      case 'Marathi':
        return MarathiLocalization.paymentStatus;
      default:
        return EnglishLocalization.paymentStatus;
    }
  }

  String get comingSoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.comingSoon;
      case 'Marathi':
        return MarathiLocalization.comingSoon;
      default:
        return EnglishLocalization.comingSoon;
    }
  }

  String get paymentTrackingMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentTrackingMessage;
      case 'Marathi':
        return MarathiLocalization.paymentTrackingMessage;
      default:
        return EnglishLocalization.paymentTrackingMessage;
    }
  }

  String get loss {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.loss;
      case 'Marathi':
        return MarathiLocalization.loss;
      default:
        return EnglishLocalization.loss;
    }
  }

  String get billSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billSettings;
      case 'Marathi':
        return MarathiLocalization.billSettings;
      default:
        return EnglishLocalization.billSettings;
    }
  }

  String get purchaseSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseSettings;
      case 'Marathi':
        return MarathiLocalization.purchaseSettings;
      default:
        return EnglishLocalization.purchaseSettings;
    }
  }

  String get language {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.language;
      case 'Marathi':
        return MarathiLocalization.language;
      default:
        return EnglishLocalization.language;
    }
  }

  String get viewLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewLogs;
      case 'Marathi':
        return MarathiLocalization.viewLogs;
      default:
        return EnglishLocalization.viewLogs;
    }
  }

  String get onlyLeftInStock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.onlyLeftInStock;
      case 'Marathi':
        return MarathiLocalization.onlyLeftInStock;
      default:
        return EnglishLocalization.onlyLeftInStock;
    }
  }

  String get outOfStockAlert {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.outOfStockAlert;
      case 'Marathi':
        return MarathiLocalization.outOfStockAlert;
      default:
        return EnglishLocalization.outOfStockAlert;
    }
  }

  String get order {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.order;
      case 'Marathi':
        return MarathiLocalization.order;
      default:
        return EnglishLocalization.order;
    }
  }

  String get noDataAvailableDashboard {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noDataAvailableDashboard;
      case 'Marathi':
        return MarathiLocalization.noDataAvailableDashboard;
      default:
        return EnglishLocalization.noDataAvailableDashboard;
    }
  }

  String get year {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.year;
      case 'Marathi':
        return MarathiLocalization.year;
      default:
        return EnglishLocalization.year;
    }
  }

  // ═══════════════════════════════════════════════════ Return Bill Page ═══════════════════════════════════════════════════

  String get replaceProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.replaceProducts;
      case 'Marathi':
        return MarathiLocalization.replaceProducts;
      default:
        return EnglishLocalization.replaceProducts;
    }
  }

  String get replaceProductsHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.replaceProductsHint;
      case 'Marathi':
        return MarathiLocalization.replaceProductsHint;
      default:
        return EnglishLocalization.replaceProductsHint;
    }
  }

  String get chooseNewProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chooseNewProducts;
      case 'Marathi':
        return MarathiLocalization.chooseNewProducts;
      default:
        return EnglishLocalization.chooseNewProducts;
    }
  }

  String get returnCredit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCredit;
      case 'Marathi':
        return MarathiLocalization.returnCredit;
      default:
        return EnglishLocalization.returnCredit;
    }
  }

  String get newProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newProducts;
      case 'Marathi':
        return MarathiLocalization.newProducts;
      default:
        return EnglishLocalization.newProducts;
    }
  }

  String get receiveFromCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiveFromCustomer;
      case 'Marathi':
        return MarathiLocalization.receiveFromCustomer;
      default:
        return EnglishLocalization.receiveFromCustomer;
    }
  }

  String get payToCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payToCustomer;
      case 'Marathi':
        return MarathiLocalization.payToCustomer;
      default:
        return EnglishLocalization.payToCustomer;
    }
  }

  String get noAmountToSettle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noAmountToSettle;
      case 'Marathi':
        return MarathiLocalization.noAmountToSettle;
      default:
        return EnglishLocalization.noAmountToSettle;
    }
  }

  String get replacementChanged {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.replacementChanged;
      case 'Marathi':
        return MarathiLocalization.replacementChanged;
      default:
        return EnglishLocalization.replacementChanged;
    }
  }

  String get replacementNotPossible {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.replacementNotPossible;
      case 'Marathi':
        return MarathiLocalization.replacementNotPossible;
      default:
        return EnglishLocalization.replacementNotPossible;
    }
  }

  String get replacementReturnSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.replacementReturnSaved;
      case 'Marathi':
        return MarathiLocalization.replacementReturnSaved;
      default:
        return EnglishLocalization.replacementReturnSaved;
    }
  }

  String get returnBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnBill;
      case 'Marathi':
        return MarathiLocalization.returnBill;
      default:
        return EnglishLocalization.returnBill;
    }
  }

  String get processBillReturns {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.processBillReturns;
      case 'Marathi':
        return MarathiLocalization.processBillReturns;
      default:
        return EnglishLocalization.processBillReturns;
    }
  }

  String get searchBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchBill;
      case 'Marathi':
        return MarathiLocalization.searchBill;
      default:
        return EnglishLocalization.searchBill;
    }
  }

  String get enterBillOrMobile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterBillOrMobile;
      case 'Marathi':
        return MarathiLocalization.enterBillOrMobile;
      default:
        return EnglishLocalization.enterBillOrMobile;
    }
  }

  String get billOrMobileHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billOrMobileHint;
      case 'Marathi':
        return MarathiLocalization.billOrMobileHint;
      default:
        return EnglishLocalization.billOrMobileHint;
    }
  }

  String get searchAndValidate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchAndValidate;
      case 'Marathi':
        return MarathiLocalization.searchAndValidate;
      default:
        return EnglishLocalization.searchAndValidate;
    }
  }

  String get pleaseEnterBillOrMobile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterBillOrMobile;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterBillOrMobile;
      default:
        return EnglishLocalization.pleaseEnterBillOrMobile;
    }
  }

  String get billNotFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billNotFound;
      case 'Marathi':
        return MarathiLocalization.billNotFound;
      default:
        return EnglishLocalization.billNotFound;
    }
  }

  String get errorSearchingBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSearchingBill;
      case 'Marathi':
        return MarathiLocalization.errorSearchingBill;
      default:
        return EnglishLocalization.errorSearchingBill;
    }
  }

  String get allItemsReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allItemsReturned;
      case 'Marathi':
        return MarathiLocalization.allItemsReturned;
      default:
        return EnglishLocalization.allItemsReturned;
    }
  }

  String get billDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billDate;
      case 'Marathi':
        return MarathiLocalization.billDate;
      default:
        return EnglishLocalization.billDate;
    }
  }

  String get contact {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contact;
      case 'Marathi':
        return MarathiLocalization.contact;
      default:
        return EnglishLocalization.contact;
    }
  }

  String get active {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.active;
      case 'Marathi':
        return MarathiLocalization.active;
      default:
        return EnglishLocalization.active;
    }
  }

  String get returnedLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnedLabel;
      case 'Marathi':
        return MarathiLocalization.returnedLabel;
      default:
        return EnglishLocalization.returnedLabel;
    }
  }

  String get originalQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.originalQuantity;
      case 'Marathi':
        return MarathiLocalization.originalQuantity;
      default:
        return EnglishLocalization.originalQuantity;
    }
  }

  String get returnQty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnQty;
      case 'Marathi':
        return MarathiLocalization.returnQty;
      default:
        return EnglishLocalization.returnQty;
    }
  }

  String get refundPaidToCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.refundPaidToCustomer;
      case 'Marathi':
        return MarathiLocalization.refundPaidToCustomer;
      default:
        return EnglishLocalization.refundPaidToCustomer;
    }
  }

  String get returnClearedFromPending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnClearedFromPending;
      case 'Marathi':
        return MarathiLocalization.returnClearedFromPending;
      default:
        return EnglishLocalization.returnClearedFromPending;
    }
  }

  String get returnRefundedToCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnRefundedToCustomer;
      case 'Marathi':
        return MarathiLocalization.returnRefundedToCustomer;
      default:
        return EnglishLocalization.returnRefundedToCustomer;
    }
  }

  String get refundAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.refundAmount;
      case 'Marathi':
        return MarathiLocalization.refundAmount;
      default:
        return EnglishLocalization.refundAmount;
    }
  }

  String get selectItemsToReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectItemsToReturn;
      case 'Marathi':
        return MarathiLocalization.selectItemsToReturn;
      default:
        return EnglishLocalization.selectItemsToReturn;
    }
  }

  String get itemsToReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.itemsToReturn;
      case 'Marathi':
        return MarathiLocalization.itemsToReturn;
      default:
        return EnglishLocalization.itemsToReturn;
    }
  }

  String get selectAll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectAll;
      case 'Marathi':
        return MarathiLocalization.selectAll;
      default:
        return EnglishLocalization.selectAll;
    }
  }

  String get clear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clear;
      case 'Marathi':
        return MarathiLocalization.clear;
      default:
        return EnglishLocalization.clear;
    }
  }

  String get confirmReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmReturn;
      case 'Marathi':
        return MarathiLocalization.confirmReturn;
      default:
        return EnglishLocalization.confirmReturn;
    }
  }

  String get confirmReturnMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmReturnMessage;
      case 'Marathi':
        return MarathiLocalization.confirmReturnMessage;
      default:
        return EnglishLocalization.confirmReturnMessage;
    }
  }

  String get restoreToInventory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.restoreToInventory;
      case 'Marathi':
        return MarathiLocalization.restoreToInventory;
      default:
        return EnglishLocalization.restoreToInventory;
    }
  }

  String get processReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.processReturn;
      case 'Marathi':
        return MarathiLocalization.processReturn;
      default:
        return EnglishLocalization.processReturn;
    }
  }

  String get processingReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.processingReturn;
      case 'Marathi':
        return MarathiLocalization.processingReturn;
      default:
        return EnglishLocalization.processingReturn;
    }
  }

  String get returnProcessedSuccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnProcessedSuccess;
      case 'Marathi':
        return MarathiLocalization.returnProcessedSuccess;
      default:
        return EnglishLocalization.returnProcessedSuccess;
    }
  }

  String get returnProcessedPrint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnProcessedPrint;
      case 'Marathi':
        return MarathiLocalization.returnProcessedPrint;
      default:
        return EnglishLocalization.returnProcessedPrint;
    }
  }

  String get failedToProcessReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToProcessReturn;
      case 'Marathi':
        return MarathiLocalization.failedToProcessReturn;
      default:
        return EnglishLocalization.failedToProcessReturn;
    }
  }

  String get errorProcessingReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorProcessingReturn;
      case 'Marathi':
        return MarathiLocalization.errorProcessingReturn;
      default:
        return EnglishLocalization.errorProcessingReturn;
    }
  }

  String get returnedOn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnedOn;
      case 'Marathi':
        return MarathiLocalization.returnedOn;
      default:
        return EnglishLocalization.returnedOn;
    }
  }

  String get refund {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.refund;
      case 'Marathi':
        return MarathiLocalization.refund;
      default:
        return EnglishLocalization.refund;
    }
  }

  // ═══════════════════════════════════════════════════ Billing Page (additional) ═══════════════════════════════════════════════════

  String get enterPhoneNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterPhoneNumber;
      case 'Marathi':
        return MarathiLocalization.enterPhoneNumber;
      default:
        return EnglishLocalization.enterPhoneNumber;
    }
  }

  String get enterCustomerPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterCustomerPhone;
      case 'Marathi':
        return MarathiLocalization.enterCustomerPhone;
      default:
        return EnglishLocalization.enterCustomerPhone;
    }
  }

  String get firstNameRequired2 {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.firstNameRequired2;
      case 'Marathi':
        return MarathiLocalization.firstNameRequired2;
      default:
        return EnglishLocalization.firstNameRequired2;
    }
  }

  String get lastNameRequired2 {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lastNameRequired2;
      case 'Marathi':
        return MarathiLocalization.lastNameRequired2;
      default:
        return EnglishLocalization.lastNameRequired2;
    }
  }

  String get saveAndAttach {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveAndAttach;
      case 'Marathi':
        return MarathiLocalization.saveAndAttach;
      default:
        return EnglishLocalization.saveAndAttach;
    }
  }

  String get skip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.skip;
      case 'Marathi':
        return MarathiLocalization.skip;
      default:
        return EnglishLocalization.skip;
    }
  }

  String get full {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.full;
      case 'Marathi':
        return MarathiLocalization.full;
      default:
        return EnglishLocalization.full;
    }
  }

  String get continuingWithoutCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.continuingWithoutCustomer;
      case 'Marathi':
        return MarathiLocalization.continuingWithoutCustomer;
      default:
        return EnglishLocalization.continuingWithoutCustomer;
    }
  }

  String get billProcessingFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billProcessingFailed;
      case 'Marathi':
        return MarathiLocalization.billProcessingFailed;
      default:
        return EnglishLocalization.billProcessingFailed;
    }
  }

  String get billLedgerFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billLedgerFailed;
      case 'Marathi':
        return MarathiLocalization.billLedgerFailed;
      default:
        return EnglishLocalization.billLedgerFailed;
    }
  }

  String get billRollbackFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billRollbackFailed;
      case 'Marathi':
        return MarathiLocalization.billRollbackFailed;
      default:
        return EnglishLocalization.billRollbackFailed;
    }
  }

  String get pleaseEnterValidContact {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidContact;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidContact;
      default:
        return EnglishLocalization.pleaseEnterValidContact;
    }
  }

  String get clearPhoneNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearPhoneNumber;
      case 'Marathi':
        return MarathiLocalization.clearPhoneNumber;
      default:
        return EnglishLocalization.clearPhoneNumber;
    }
  }

  String get phoneNumberOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.phoneNumberOptional;
      case 'Marathi':
        return MarathiLocalization.phoneNumberOptional;
      default:
        return EnglishLocalization.phoneNumberOptional;
    }
  }

  String get printBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printBill;
      case 'Marathi':
        return MarathiLocalization.printBill;
      default:
        return EnglishLocalization.printBill;
    }
  }

  String get customerNotFoundFor {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerNotFoundFor;
      case 'Marathi':
        return MarathiLocalization.customerNotFoundFor;
      default:
        return EnglishLocalization.customerNotFoundFor;
    }
  }

  String get customerColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerColon;
      case 'Marathi':
        return MarathiLocalization.customerColon;
      default:
        return EnglishLocalization.customerColon;
    }
  }

  String get discountWithPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.discountWithPercent;
      case 'Marathi':
        return MarathiLocalization.discountWithPercent;
      default:
        return EnglishLocalization.discountWithPercent;
    }
  }

  // ═══════════════════════════════════════════════════ Bill Settings Page ═══════════════════════════════════════════════════

  String get billingSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billingSettings;
      case 'Marathi':
        return MarathiLocalization.billingSettings;
      default:
        return EnglishLocalization.billingSettings;
    }
  }

  String get billType {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billType;
      case 'Marathi':
        return MarathiLocalization.billType;
      default:
        return EnglishLocalization.billType;
    }
  }

  String get selectDefaultBillType {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectDefaultBillType;
      case 'Marathi':
        return MarathiLocalization.selectDefaultBillType;
      default:
        return EnglishLocalization.selectDefaultBillType;
    }
  }

  String get normalBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.normalBill;
      case 'Marathi':
        return MarathiLocalization.normalBill;
      default:
        return EnglishLocalization.normalBill;
    }
  }

  String get thermalReceipt {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.thermalReceipt;
      case 'Marathi':
        return MarathiLocalization.thermalReceipt;
      default:
        return EnglishLocalization.thermalReceipt;
    }
  }

  String get selected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selected;
      case 'Marathi':
        return MarathiLocalization.selected;
      default:
        return EnglishLocalization.selected;
    }
  }

  String get printSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printSettings;
      case 'Marathi':
        return MarathiLocalization.printSettings;
      default:
        return EnglishLocalization.printSettings;
    }
  }

  String get posPrinter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.posPrinter;
      case 'Marathi':
        return MarathiLocalization.posPrinter;
      default:
        return EnglishLocalization.posPrinter;
    }
  }

  String get pdfFormat {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfFormat;
      case 'Marathi':
        return MarathiLocalization.pdfFormat;
      default:
        return EnglishLocalization.pdfFormat;
    }
  }

  String get showCustomerDetailsOnBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.showCustomerDetailsOnBill;
      case 'Marathi':
        return MarathiLocalization.showCustomerDetailsOnBill;
      default:
        return EnglishLocalization.showCustomerDetailsOnBill;
    }
  }

  String get displayCustomerOnBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.displayCustomerOnBill;
      case 'Marathi':
        return MarathiLocalization.displayCustomerOnBill;
      default:
        return EnglishLocalization.displayCustomerOnBill;
    }
  }

  String get generateBillViaContact {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generateBillViaContact;
      case 'Marathi':
        return MarathiLocalization.generateBillViaContact;
      default:
        return EnglishLocalization.generateBillViaContact;
    }
  }

  String get requireContactNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.requireContactNumber;
      case 'Marathi':
        return MarathiLocalization.requireContactNumber;
      default:
        return EnglishLocalization.requireContactNumber;
    }
  }

  String get contactNumberNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactNumberNote;
      case 'Marathi':
        return MarathiLocalization.contactNumberNote;
      default:
        return EnglishLocalization.contactNumberNote;
    }
  }

  String get settingsSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.settingsSaved;
      case 'Marathi':
        return MarathiLocalization.settingsSaved;
      default:
        return EnglishLocalization.settingsSaved;
    }
  }

  // ═══════════════════════════════════════════════════ Shop Details Page ═══════════════════════════════════════════════════

  String get shopDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopDetails;
      case 'Marathi':
        return MarathiLocalization.shopDetails;
      default:
        return EnglishLocalization.shopDetails;
    }
  }

  String get shopInformation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopInformation;
      case 'Marathi':
        return MarathiLocalization.shopInformation;
      default:
        return EnglishLocalization.shopInformation;
    }
  }

  String get shopName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopName;
      case 'Marathi':
        return MarathiLocalization.shopName;
      default:
        return EnglishLocalization.shopName;
    }
  }

  String get businessInformation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.businessInformation;
      case 'Marathi':
        return MarathiLocalization.businessInformation;
      default:
        return EnglishLocalization.businessInformation;
    }
  }

  String get gstNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNumber;
      case 'Marathi':
        return MarathiLocalization.gstNumber;
      default:
        return EnglishLocalization.gstNumber;
    }
  }

  String get contactInformation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactInformation;
      case 'Marathi':
        return MarathiLocalization.contactInformation;
      default:
        return EnglishLocalization.contactInformation;
    }
  }

  String get email {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.email;
      case 'Marathi':
        return MarathiLocalization.email;
      default:
        return EnglishLocalization.email;
    }
  }

  String get pincode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pincode;
      case 'Marathi':
        return MarathiLocalization.pincode;
      default:
        return EnglishLocalization.pincode;
    }
  }

  String get ownerName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.ownerName;
      case 'Marathi':
        return MarathiLocalization.ownerName;
      default:
        return EnglishLocalization.ownerName;
    }
  }

  String get saveShopDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveShopDetails;
      case 'Marathi':
        return MarathiLocalization.saveShopDetails;
      default:
        return EnglishLocalization.saveShopDetails;
    }
  }

  String get shopDetailsSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopDetailsSaved;
      case 'Marathi':
        return MarathiLocalization.shopDetailsSaved;
      default:
        return EnglishLocalization.shopDetailsSaved;
    }
  }

  String get shopDetailsPermissionDenied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopDetailsPermissionDenied;
      case 'Marathi':
        return MarathiLocalization.shopDetailsPermissionDenied;
      default:
        return EnglishLocalization.shopDetailsPermissionDenied;
    }
  }

  String get shopDetailsSaveUnavailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopDetailsSaveUnavailable;
      case 'Marathi':
        return MarathiLocalization.shopDetailsSaveUnavailable;
      default:
        return EnglishLocalization.shopDetailsSaveUnavailable;
    }
  }

  // Bank Details
  String get bankDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bankDetails;
      case 'Marathi':
        return MarathiLocalization.bankDetails;
      default:
        return EnglishLocalization.bankDetails;
    }
  }

  String get bankName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bankName;
      case 'Marathi':
        return MarathiLocalization.bankName;
      default:
        return EnglishLocalization.bankName;
    }
  }

  String get accountNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.accountNumber;
      case 'Marathi':
        return MarathiLocalization.accountNumber;
      default:
        return EnglishLocalization.accountNumber;
    }
  }

  String get ifscCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.ifscCode;
      case 'Marathi':
        return MarathiLocalization.ifscCode;
      default:
        return EnglishLocalization.ifscCode;
    }
  }

  String get accountHolderName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.accountHolderName;
      case 'Marathi':
        return MarathiLocalization.accountHolderName;
      default:
        return EnglishLocalization.accountHolderName;
    }
  }

  String get enterShopName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterShopName;
      case 'Marathi':
        return MarathiLocalization.enterShopName;
      default:
        return EnglishLocalization.enterShopName;
    }
  }

  String get enterOwnerName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterOwnerName;
      case 'Marathi':
        return MarathiLocalization.enterOwnerName;
      default:
        return EnglishLocalization.enterOwnerName;
    }
  }

  String get enterShopEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterShopEmail;
      case 'Marathi':
        return MarathiLocalization.enterShopEmail;
      default:
        return EnglishLocalization.enterShopEmail;
    }
  }

  String get enterShopPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterShopPhone;
      case 'Marathi':
        return MarathiLocalization.enterShopPhone;
      default:
        return EnglishLocalization.enterShopPhone;
    }
  }

  String get enterShopAddress {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterShopAddress;
      case 'Marathi':
        return MarathiLocalization.enterShopAddress;
      default:
        return EnglishLocalization.enterShopAddress;
    }
  }

  String get enterPincode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterPincode;
      case 'Marathi':
        return MarathiLocalization.enterPincode;
      default:
        return EnglishLocalization.enterPincode;
    }
  }

  String get enterGstNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterGstNumber;
      case 'Marathi':
        return MarathiLocalization.enterGstNumber;
      default:
        return EnglishLocalization.enterGstNumber;
    }
  }

  String get enterDrugLicenceNo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterDrugLicenceNo;
      case 'Marathi':
        return MarathiLocalization.enterDrugLicenceNo;
      default:
        return EnglishLocalization.enterDrugLicenceNo;
    }
  }

  String get enterBankName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterBankName;
      case 'Marathi':
        return MarathiLocalization.enterBankName;
      default:
        return EnglishLocalization.enterBankName;
    }
  }

  String get enterAccountNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterAccountNumber;
      case 'Marathi':
        return MarathiLocalization.enterAccountNumber;
      default:
        return EnglishLocalization.enterAccountNumber;
    }
  }

  String get enterIfscCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterIfscCode;
      case 'Marathi':
        return MarathiLocalization.enterIfscCode;
      default:
        return EnglishLocalization.enterIfscCode;
    }
  }

  String get enterAccountHolderName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterAccountHolderName;
      case 'Marathi':
        return MarathiLocalization.enterAccountHolderName;
      default:
        return EnglishLocalization.enterAccountHolderName;
    }
  }

  String get enterInvoiceTerms {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterInvoiceTerms;
      case 'Marathi':
        return MarathiLocalization.enterInvoiceTerms;
      default:
        return EnglishLocalization.enterInvoiceTerms;
    }
  }

  String get paymentQrCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentQrCode;
      case 'Marathi':
        return MarathiLocalization.paymentQrCode;
      default:
        return EnglishLocalization.paymentQrCode;
    }
  }

  String get upiId {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upiId;
      case 'Marathi':
        return MarathiLocalization.upiId;
      default:
        return EnglishLocalization.upiId;
    }
  }

  String get upiIdHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upiIdHint;
      case 'Marathi':
        return MarathiLocalization.upiIdHint;
      default:
        return EnglishLocalization.upiIdHint;
    }
  }

  String get upiIdHelper {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upiIdHelper;
      case 'Marathi':
        return MarathiLocalization.upiIdHelper;
      default:
        return EnglishLocalization.upiIdHelper;
    }
  }

  String get recordPaymentBeforePrintHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.recordPaymentBeforePrintHint;
      case 'Marathi':
        return MarathiLocalization.recordPaymentBeforePrintHint;
      default:
        return EnglishLocalization.recordPaymentBeforePrintHint;
    }
  }

  String get billSavedRecordPaymentHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billSavedRecordPaymentHint;
      case 'Marathi':
        return MarathiLocalization.billSavedRecordPaymentHint;
      default:
        return EnglishLocalization.billSavedRecordPaymentHint;
    }
  }

  String get enterReceivedAmountOrPayLater {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterReceivedAmountOrPayLater;
      case 'Marathi':
        return MarathiLocalization.enterReceivedAmountOrPayLater;
      default:
        return EnglishLocalization.enterReceivedAmountOrPayLater;
    }
  }

  String get confirmAndPrint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmAndPrint;
      case 'Marathi':
        return MarathiLocalization.confirmAndPrint;
      default:
        return EnglishLocalization.confirmAndPrint;
    }
  }

  String get viewQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewQr;
      case 'Marathi':
        return MarathiLocalization.viewQr;
      default:
        return EnglishLocalization.viewQr;
    }
  }

  String get paymentQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentQr;
      case 'Marathi':
        return MarathiLocalization.paymentQr;
      default:
        return EnglishLocalization.paymentQr;
    }
  }

  String get preparingPaymentQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.preparingPaymentQr;
      case 'Marathi':
        return MarathiLocalization.preparingPaymentQr;
      default:
        return EnglishLocalization.preparingPaymentQr;
    }
  }

  String get themeTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeTitle;
      case 'Marathi':
        return MarathiLocalization.themeTitle;
      default:
        return EnglishLocalization.themeTitle;
    }
  }

  String get themeLight {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeLight;
      case 'Marathi':
        return MarathiLocalization.themeLight;
      default:
        return EnglishLocalization.themeLight;
    }
  }

  String get themeDark {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeDark;
      case 'Marathi':
        return MarathiLocalization.themeDark;
      default:
        return EnglishLocalization.themeDark;
    }
  }

  String get themeSystem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeSystem;
      case 'Marathi':
        return MarathiLocalization.themeSystem;
      default:
        return EnglishLocalization.themeSystem;
    }
  }

  String get themeAccentLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeAccentLabel;
      case 'Marathi':
        return MarathiLocalization.themeAccentLabel;
      default:
        return EnglishLocalization.themeAccentLabel;
    }
  }

  String get themeApply {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeApply;
      case 'Marathi':
        return MarathiLocalization.themeApply;
      default:
        return EnglishLocalization.themeApply;
    }
  }

  String get themeSampleTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.themeSampleTotal;
      case 'Marathi':
        return MarathiLocalization.themeSampleTotal;
      default:
        return EnglishLocalization.themeSampleTotal;
    }
  }

  String get fontLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fontLabel;
      case 'Marathi':
        return MarathiLocalization.fontLabel;
      default:
        return EnglishLocalization.fontLabel;
    }
  }

  String get receivedQrAlreadyRecorded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receivedQrAlreadyRecorded;
      case 'Marathi':
        return MarathiLocalization.receivedQrAlreadyRecorded;
      default:
        return EnglishLocalization.receivedQrAlreadyRecorded;
    }
  }

  String get scanToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanToPay;
      case 'Marathi':
        return MarathiLocalization.scanToPay;
      default:
        return EnglishLocalization.scanToPay;
    }
  }

  String get scanAnyUpiAmountFilled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanAnyUpiAmountFilled;
      case 'Marathi':
        return MarathiLocalization.scanAnyUpiAmountFilled;
      default:
        return EnglishLocalization.scanAnyUpiAmountFilled;
    }
  }

  String get copyLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.copyLabel;
      case 'Marathi':
        return MarathiLocalization.copyLabel;
      default:
        return EnglishLocalization.copyLabel;
    }
  }

  String get shareQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareQr;
      case 'Marathi':
        return MarathiLocalization.shareQr;
      default:
        return EnglishLocalization.shareQr;
    }
  }

  String get markAmountReceivedTemplate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.markAmountReceivedTemplate;
      case 'Marathi':
        return MarathiLocalization.markAmountReceivedTemplate;
      default:
        return EnglishLocalization.markAmountReceivedTemplate;
    }
  }

  String get shareQrFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareQrFailed;
      case 'Marathi':
        return MarathiLocalization.shareQrFailed;
      default:
        return EnglishLocalization.shareQrFailed;
    }
  }

  /// [amount] already carries the rupee sign.
  String markAmountReceived(String amount) =>
      markAmountReceivedTemplate.replaceAll('{amount}', amount);

  String get fullyPaidLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fullyPaidLabel;
      case 'Marathi':
        return MarathiLocalization.fullyPaidLabel;
      default:
        return EnglishLocalization.fullyPaidLabel;
    }
  }

  String get markAsReceived {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.markAsReceived;
      case 'Marathi':
        return MarathiLocalization.markAsReceived;
      default:
        return EnglishLocalization.markAsReceived;
    }
  }

  String get confirmReceivedTemplate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmReceivedTemplate;
      case 'Marathi':
        return MarathiLocalization.confirmReceivedTemplate;
      default:
        return EnglishLocalization.confirmReceivedTemplate;
    }
  }

  /// [amount] already carries the rupee sign.
  String confirmReceived(String amount, String bill) => confirmReceivedTemplate
      .replaceAll('{amount}', amount)
      .replaceAll('{bill}', bill);

  String get scanQrToPayBillAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanQrToPayBillAmount;
      case 'Marathi':
        return MarathiLocalization.scanQrToPayBillAmount;
      default:
        return EnglishLocalization.scanQrToPayBillAmount;
    }
  }

  String get scanShopQrAndPayAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanShopQrAndPayAmount;
      case 'Marathi':
        return MarathiLocalization.scanShopQrAndPayAmount;
      default:
        return EnglishLocalization.scanShopQrAndPayAmount;
    }
  }

  String get addUpiIdInShopDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addUpiIdInShopDetails;
      case 'Marathi':
        return MarathiLocalization.addUpiIdInShopDetails;
      default:
        return EnglishLocalization.addUpiIdInShopDetails;
    }
  }

  String get noAmountToCollect {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noAmountToCollect;
      case 'Marathi':
        return MarathiLocalization.noAmountToCollect;
      default:
        return EnglishLocalization.noAmountToCollect;
    }
  }

  String get noAmountForOrderQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noAmountForOrderQr;
      case 'Marathi':
        return MarathiLocalization.noAmountForOrderQr;
      default:
        return EnglishLocalization.noAmountForOrderQr;
    }
  }

  String get selectQrAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectQrAmount;
      case 'Marathi':
        return MarathiLocalization.selectQrAmount;
      default:
        return EnglishLocalization.selectQrAmount;
    }
  }

  String get qrAmountAdvance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qrAmountAdvance;
      case 'Marathi':
        return MarathiLocalization.qrAmountAdvance;
      default:
        return EnglishLocalization.qrAmountAdvance;
    }
  }

  String get qrAmountPending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qrAmountPending;
      case 'Marathi':
        return MarathiLocalization.qrAmountPending;
      default:
        return EnglishLocalization.qrAmountPending;
    }
  }

  String get qrAmountTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qrAmountTotal;
      case 'Marathi':
        return MarathiLocalization.qrAmountTotal;
      default:
        return EnglishLocalization.qrAmountTotal;
    }
  }

  String get advanceCannotExceedTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.advanceCannotExceedTotal;
      case 'Marathi':
        return MarathiLocalization.advanceCannotExceedTotal;
      default:
        return EnglishLocalization.advanceCannotExceedTotal;
    }
  }

  String get printOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printOrder;
      case 'Marathi':
        return MarathiLocalization.printOrder;
      default:
        return EnglishLocalization.printOrder;
    }
  }

  String get failedToGenerateQr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToGenerateQr;
      case 'Marathi':
        return MarathiLocalization.failedToGenerateQr;
      default:
        return EnglishLocalization.failedToGenerateQr;
    }
  }

  String get upiIdCopied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upiIdCopied;
      case 'Marathi':
        return MarathiLocalization.upiIdCopied;
      default:
        return EnglishLocalization.upiIdCopied;
    }
  }

  String get paymentReceived {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentReceived;
      case 'Marathi':
        return MarathiLocalization.paymentReceived;
      default:
        return EnglishLocalization.paymentReceived;
    }
  }

  String get paymentReceivedReceiptReady {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentReceivedReceiptReady;
      case 'Marathi':
        return MarathiLocalization.paymentReceivedReceiptReady;
      default:
        return EnglishLocalization.paymentReceivedReceiptReady;
    }
  }

  String get paymentReceipt {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentReceipt;
      case 'Marathi':
        return MarathiLocalization.paymentReceipt;
      default:
        return EnglishLocalization.paymentReceipt;
    }
  }

  String get uploadQrCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadQrCode;
      case 'Marathi':
        return MarathiLocalization.uploadQrCode;
      default:
        return EnglishLocalization.uploadQrCode;
    }
  }

  String get removeQrCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.removeQrCode;
      case 'Marathi':
        return MarathiLocalization.removeQrCode;
      default:
        return EnglishLocalization.removeQrCode;
    }
  }

  String get qrCodeUploaded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qrCodeUploaded;
      case 'Marathi':
        return MarathiLocalization.qrCodeUploaded;
      default:
        return EnglishLocalization.qrCodeUploaded;
    }
  }

  String get qrCodeRemoved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qrCodeRemoved;
      case 'Marathi':
        return MarathiLocalization.qrCodeRemoved;
      default:
        return EnglishLocalization.qrCodeRemoved;
    }
  }

  String get uploadingQrCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadingQrCode;
      case 'Marathi':
        return MarathiLocalization.uploadingQrCode;
      default:
        return EnglishLocalization.uploadingQrCode;
    }
  }

  String get errorUploadingQrCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorUploadingQrCode;
      case 'Marathi':
        return MarathiLocalization.errorUploadingQrCode;
      default:
        return EnglishLocalization.errorUploadingQrCode;
    }
  }

  // Shop Logo & Signature
  String get shopLogo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopLogo;
      case 'Marathi':
        return MarathiLocalization.shopLogo;
      default:
        return EnglishLocalization.shopLogo;
    }
  }

  String get uploadLogo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadLogo;
      case 'Marathi':
        return MarathiLocalization.uploadLogo;
      default:
        return EnglishLocalization.uploadLogo;
    }
  }

  String get logoUploaded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logoUploaded;
      case 'Marathi':
        return MarathiLocalization.logoUploaded;
      default:
        return EnglishLocalization.logoUploaded;
    }
  }

  String get logoRemoved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logoRemoved;
      case 'Marathi':
        return MarathiLocalization.logoRemoved;
      default:
        return EnglishLocalization.logoRemoved;
    }
  }

  String get uploadingLogo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadingLogo;
      case 'Marathi':
        return MarathiLocalization.uploadingLogo;
      default:
        return EnglishLocalization.uploadingLogo;
    }
  }

  String get errorUploadingLogo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorUploadingLogo;
      case 'Marathi':
        return MarathiLocalization.errorUploadingLogo;
      default:
        return EnglishLocalization.errorUploadingLogo;
    }
  }

  String get signature {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signature;
      case 'Marathi':
        return MarathiLocalization.signature;
      default:
        return EnglishLocalization.signature;
    }
  }

  String get uploadSignature {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadSignature;
      case 'Marathi':
        return MarathiLocalization.uploadSignature;
      default:
        return EnglishLocalization.uploadSignature;
    }
  }

  String get signatureUploaded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signatureUploaded;
      case 'Marathi':
        return MarathiLocalization.signatureUploaded;
      default:
        return EnglishLocalization.signatureUploaded;
    }
  }

  String get signatureRemoved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signatureRemoved;
      case 'Marathi':
        return MarathiLocalization.signatureRemoved;
      default:
        return EnglishLocalization.signatureRemoved;
    }
  }

  String get uploadingSignature {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.uploadingSignature;
      case 'Marathi':
        return MarathiLocalization.uploadingSignature;
      default:
        return EnglishLocalization.uploadingSignature;
    }
  }

  String get errorUploadingSignature {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorUploadingSignature;
      case 'Marathi':
        return MarathiLocalization.errorUploadingSignature;
      default:
        return EnglishLocalization.errorUploadingSignature;
    }
  }

  // ═══════════════════════════════════════════════════ Flyout Menu ═══════════════════════════════════════════════════

  String get profile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.profile;
      case 'Marathi':
        return MarathiLocalization.profile;
      default:
        return EnglishLocalization.profile;
    }
  }

  String get settings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.settings;
      case 'Marathi':
        return MarathiLocalization.settings;
      default:
        return EnglishLocalization.settings;
    }
  }

  String get inventory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.inventory;
      case 'Marathi':
        return MarathiLocalization.inventory;
      default:
        return EnglishLocalization.inventory;
    }
  }

  String get clients {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clients;
      case 'Marathi':
        return MarathiLocalization.clients;
      default:
        return EnglishLocalization.clients;
    }
  }

  String get purchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchases;
      case 'Marathi':
        return MarathiLocalization.purchases;
      default:
        return EnglishLocalization.purchases;
    }
  }

  String get reports {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reports;
      case 'Marathi':
        return MarathiLocalization.reports;
      default:
        return EnglishLocalization.reports;
    }
  }

  String get businessReports {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.businessReports;
      case 'Marathi':
        return MarathiLocalization.businessReports;
      default:
        return EnglishLocalization.businessReports;
    }
  }

  String get reportsComingSoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportsComingSoon;
      case 'Marathi':
        return MarathiLocalization.reportsComingSoon;
      default:
        return EnglishLocalization.reportsComingSoon;
    }
  }

  String get invoicesComingSoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.invoicesComingSoon;
      case 'Marathi':
        return MarathiLocalization.invoicesComingSoon;
      default:
        return EnglishLocalization.invoicesComingSoon;
    }
  }

  String get logout {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logout;
      case 'Marathi':
        return MarathiLocalization.logout;
      default:
        return EnglishLocalization.logout;
    }
  }

  String get close {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.close;
      case 'Marathi':
        return MarathiLocalization.close;
      default:
        return EnglishLocalization.close;
    }
  }

  String get online {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.online;
      case 'Marathi':
        return MarathiLocalization.online;
      default:
        return EnglishLocalization.online;
    }
  }

  String get forgotPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.forgotPassword;
      case 'Marathi':
        return MarathiLocalization.forgotPassword;
      default:
        return EnglishLocalization.forgotPassword;
    }
  }

  String get changePassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.changePassword;
      case 'Marathi':
        return MarathiLocalization.changePassword;
      default:
        return EnglishLocalization.changePassword;
    }
  }

  String get biometricLock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.biometricLock;
      case 'Marathi':
        return MarathiLocalization.biometricLock;
      default:
        return EnglishLocalization.biometricLock;
    }
  }

  String get unlockWithBiometric {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unlockWithBiometric;
      case 'Marathi':
        return MarathiLocalization.unlockWithBiometric;
      default:
        return EnglishLocalization.unlockWithBiometric;
    }
  }

  String get biometricEnabled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.biometricEnabled;
      case 'Marathi':
        return MarathiLocalization.biometricEnabled;
      default:
        return EnglishLocalization.biometricEnabled;
    }
  }

  String get biometricDisabled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.biometricDisabled;
      case 'Marathi':
        return MarathiLocalization.biometricDisabled;
      default:
        return EnglishLocalization.biometricDisabled;
    }
  }

  String get biometricsNotAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.biometricsNotAvailable;
      case 'Marathi':
        return MarathiLocalization.biometricsNotAvailable;
      default:
        return EnglishLocalization.biometricsNotAvailable;
    }
  }

  String get version {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.version;
      case 'Marathi':
        return MarathiLocalization.version;
      default:
        return EnglishLocalization.version;
    }
  }

  String get user {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.user;
      case 'Marathi':
        return MarathiLocalization.user;
      default:
        return EnglishLocalization.user;
    }
  }

  String get logs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logs;
      case 'Marathi':
        return MarathiLocalization.logs;
      default:
        return EnglishLocalization.logs;
    }
  }

  // ═══════════════════════════════════════════════════ Profile Page ═══════════════════════════════════════════════════

  String get myProfile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.myProfile;
      case 'Marathi':
        return MarathiLocalization.myProfile;
      default:
        return EnglishLocalization.myProfile;
    }
  }

  String get fullName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fullName;
      case 'Marathi':
        return MarathiLocalization.fullName;
      default:
        return EnglishLocalization.fullName;
    }
  }

  String get enterFullName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterFullName;
      case 'Marathi':
        return MarathiLocalization.enterFullName;
      default:
        return EnglishLocalization.enterFullName;
    }
  }

  String get emailAddress {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emailAddress;
      case 'Marathi':
        return MarathiLocalization.emailAddress;
      default:
        return EnglishLocalization.emailAddress;
    }
  }

  String get yourEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.yourEmail;
      case 'Marathi':
        return MarathiLocalization.yourEmail;
      default:
        return EnglishLocalization.yourEmail;
    }
  }

  String get phoneNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.phoneNumber;
      case 'Marathi':
        return MarathiLocalization.phoneNumber;
      default:
        return EnglishLocalization.phoneNumber;
    }
  }

  String get enterPhoneNumberProfile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterPhoneNumberProfile;
      case 'Marathi':
        return MarathiLocalization.enterPhoneNumberProfile;
      default:
        return EnglishLocalization.enterPhoneNumberProfile;
    }
  }

  String get enterAddress {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterAddress;
      case 'Marathi':
        return MarathiLocalization.enterAddress;
      default:
        return EnglishLocalization.enterAddress;
    }
  }

  String get saveChanges {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveChanges;
      case 'Marathi':
        return MarathiLocalization.saveChanges;
      default:
        return EnglishLocalization.saveChanges;
    }
  }

  String get pleaseEnterName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterName;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterName;
      default:
        return EnglishLocalization.pleaseEnterName;
    }
  }

  String get profileUpdated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.profileUpdated;
      case 'Marathi':
        return MarathiLocalization.profileUpdated;
      default:
        return EnglishLocalization.profileUpdated;
    }
  }

  String get profileUpdatedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.profileUpdatedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.profileUpdatedSuccessfully;
      default:
        return EnglishLocalization.profileUpdatedSuccessfully;
    }
  }

  String get errorSavingProfile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingProfile;
      case 'Marathi':
        return MarathiLocalization.errorSavingProfile;
      default:
        return EnglishLocalization.errorSavingProfile;
    }
  }

  String get failedToPickImage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToPickImage;
      case 'Marathi':
        return MarathiLocalization.failedToPickImage;
      default:
        return EnglishLocalization.failedToPickImage;
    }
  }

  // ═══════════════════════════════════════════════════ Auth Pages (Login/Signup/Change Password) ═══════════════════════════════════════════════════

  String get welcomeBackLogin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.welcomeBackLogin;
      case 'Marathi':
        return MarathiLocalization.welcomeBackLogin;
      default:
        return EnglishLocalization.welcomeBackLogin;
    }
  }

  String get signInToAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signInToAccount;
      case 'Marathi':
        return MarathiLocalization.signInToAccount;
      default:
        return EnglishLocalization.signInToAccount;
    }
  }

  String get backboneOfBusiness {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.backboneOfBusiness;
      case 'Marathi':
        return MarathiLocalization.backboneOfBusiness;
      default:
        return EnglishLocalization.backboneOfBusiness;
    }
  }

  String get enterEmailPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterEmailPhone;
      case 'Marathi':
        return MarathiLocalization.enterEmailPhone;
      default:
        return EnglishLocalization.enterEmailPhone;
    }
  }

  String get password {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.password;
      case 'Marathi':
        return MarathiLocalization.password;
      default:
        return EnglishLocalization.password;
    }
  }

  String get forgotPasswordQuestion {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.forgotPasswordQuestion;
      case 'Marathi':
        return MarathiLocalization.forgotPasswordQuestion;
      default:
        return EnglishLocalization.forgotPasswordQuestion;
    }
  }

  String get rememberMe {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.rememberMe;
      case 'Marathi':
        return MarathiLocalization.rememberMe;
      default:
        return EnglishLocalization.rememberMe;
    }
  }

  String get signIn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signIn;
      case 'Marathi':
        return MarathiLocalization.signIn;
      default:
        return EnglishLocalization.signIn;
    }
  }

  String get continueWithGoogle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.continueWithGoogle;
      case 'Marathi':
        return MarathiLocalization.continueWithGoogle;
      default:
        return EnglishLocalization.continueWithGoogle;
    }
  }

  String get signUp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signUp;
      case 'Marathi':
        return MarathiLocalization.signUp;
      default:
        return EnglishLocalization.signUp;
    }
  }

  String get orDivider {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orDivider;
      case 'Marathi':
        return MarathiLocalization.orDivider;
      default:
        return EnglishLocalization.orDivider;
    }
  }

  String get dontHaveAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dontHaveAccount;
      case 'Marathi':
        return MarathiLocalization.dontHaveAccount;
      default:
        return EnglishLocalization.dontHaveAccount;
    }
  }

  String get cBillingAppLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cBillingAppLogs;
      case 'Marathi':
        return MarathiLocalization.cBillingAppLogs;
      default:
        return EnglishLocalization.cBillingAppLogs;
    }
  }

  String get loginSuccessful {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.loginSuccessful;
      case 'Marathi':
        return MarathiLocalization.loginSuccessful;
      default:
        return EnglishLocalization.loginSuccessful;
    }
  }

  String get authError {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.authError;
      case 'Marathi':
        return MarathiLocalization.authError;
      default:
        return EnglishLocalization.authError;
    }
  }

  String get sessionExpired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sessionExpired;
      case 'Marathi':
        return MarathiLocalization.sessionExpired;
      default:
        return EnglishLocalization.sessionExpired;
    }
  }

  String get alreadyLoggedInTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.alreadyLoggedInTitle;
      case 'Marathi':
        return MarathiLocalization.alreadyLoggedInTitle;
      default:
        return EnglishLocalization.alreadyLoggedInTitle;
    }
  }

  String alreadyLoggedInOnDevice(String deviceName) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.alreadyLoggedInOnDevice(deviceName);
      case 'Marathi':
        return MarathiLocalization.alreadyLoggedInOnDevice(deviceName);
      default:
        return EnglishLocalization.alreadyLoggedInOnDevice(deviceName);
    }
  }

  String get twoDevicesAtATimeEyebrow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.twoDevicesAtATimeEyebrow;
      case 'Marathi':
        return MarathiLocalization.twoDevicesAtATimeEyebrow;
      default:
        return EnglishLocalization.twoDevicesAtATimeEyebrow;
    }
  }

  String get signedInOnTwoDevicesBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signedInOnTwoDevicesBody;
      case 'Marathi':
        return MarathiLocalization.signedInOnTwoDevicesBody;
      default:
        return EnglishLocalization.signedInOnTwoDevicesBody;
    }
  }

  String get signedInToThisAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signedInToThisAccount;
      case 'Marathi':
        return MarathiLocalization.signedInToThisAccount;
      default:
        return EnglishLocalization.signedInToThisAccount;
    }
  }

  String get deviceActiveLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deviceActiveLabel;
      case 'Marathi':
        return MarathiLocalization.deviceActiveLabel;
      default:
        return EnglishLocalization.deviceActiveLabel;
    }
  }

  String get sessionRevokedOnThisDevice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sessionRevokedOnThisDevice;
      case 'Marathi':
        return MarathiLocalization.sessionRevokedOnThisDevice;
      default:
        return EnglishLocalization.sessionRevokedOnThisDevice;
    }
  }

  String get signOutOtherDeviceAndContinue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.signOutOtherDeviceAndContinue;
      case 'Marathi':
        return MarathiLocalization.signOutOtherDeviceAndContinue;
      default:
        return EnglishLocalization.signOutOtherDeviceAndContinue;
    }
  }

  String get unableToVerifyDeviceSession {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unableToVerifyDeviceSession;
      case 'Marathi':
        return MarathiLocalization.unableToVerifyDeviceSession;
      default:
        return EnglishLocalization.unableToVerifyDeviceSession;
    }
  }

  String get logoutSessionReleaseFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logoutSessionReleaseFailed;
      case 'Marathi':
        return MarathiLocalization.logoutSessionReleaseFailed;
      default:
        return EnglishLocalization.logoutSessionReleaseFailed;
    }
  }

  String get createAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createAccount;
      case 'Marathi':
        return MarathiLocalization.createAccount;
      default:
        return EnglishLocalization.createAccount;
    }
  }

  String get createYourAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createYourAccount;
      case 'Marathi':
        return MarathiLocalization.createYourAccount;
      default:
        return EnglishLocalization.createYourAccount;
    }
  }

  String get confirmPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmPassword;
      case 'Marathi':
        return MarathiLocalization.confirmPassword;
      default:
        return EnglishLocalization.confirmPassword;
    }
  }

  String get alreadyHaveAccount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.alreadyHaveAccount;
      case 'Marathi':
        return MarathiLocalization.alreadyHaveAccount;
      default:
        return EnglishLocalization.alreadyHaveAccount;
    }
  }

  String get accountCreated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.accountCreated;
      case 'Marathi':
        return MarathiLocalization.accountCreated;
      default:
        return EnglishLocalization.accountCreated;
    }
  }

  String get verifyYourEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.verifyYourEmail;
      case 'Marathi':
        return MarathiLocalization.verifyYourEmail;
      default:
        return EnglishLocalization.verifyYourEmail;
    }
  }

  String get verificationEmailSentTo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.verificationEmailSentTo;
      case 'Marathi':
        return MarathiLocalization.verificationEmailSentTo;
      default:
        return EnglishLocalization.verificationEmailSentTo;
    }
  }

  String get clickLinkInEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clickLinkInEmail;
      case 'Marathi':
        return MarathiLocalization.clickLinkInEmail;
      default:
        return EnglishLocalization.clickLinkInEmail;
    }
  }

  String get iHaveVerified {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.iHaveVerified;
      case 'Marathi':
        return MarathiLocalization.iHaveVerified;
      default:
        return EnglishLocalization.iHaveVerified;
    }
  }

  String get resendVerificationEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resendVerificationEmail;
      case 'Marathi':
        return MarathiLocalization.resendVerificationEmail;
      default:
        return EnglishLocalization.resendVerificationEmail;
    }
  }

  String get resendIn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resendIn;
      case 'Marathi':
        return MarathiLocalization.resendIn;
      default:
        return EnglishLocalization.resendIn;
    }
  }

  String get verificationEmailSent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.verificationEmailSent;
      case 'Marathi':
        return MarathiLocalization.verificationEmailSent;
      default:
        return EnglishLocalization.verificationEmailSent;
    }
  }

  String get failedToSendVerificationEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToSendVerificationEmail;
      case 'Marathi':
        return MarathiLocalization.failedToSendVerificationEmail;
      default:
        return EnglishLocalization.failedToSendVerificationEmail;
    }
  }

  String get emailNotVerifiedYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emailNotVerifiedYet;
      case 'Marathi':
        return MarathiLocalization.emailNotVerifiedYet;
      default:
        return EnglishLocalization.emailNotVerifiedYet;
    }
  }

  String get emailVerifiedSuccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emailVerifiedSuccess;
      case 'Marathi':
        return MarathiLocalization.emailVerifiedSuccess;
      default:
        return EnglishLocalization.emailVerifiedSuccess;
    }
  }

  String get backToLogin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.backToLogin;
      case 'Marathi':
        return MarathiLocalization.backToLogin;
      default:
        return EnglishLocalization.backToLogin;
    }
  }

  String get verifyEmailBeforeLogin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.verifyEmailBeforeLogin;
      case 'Marathi':
        return MarathiLocalization.verifyEmailBeforeLogin;
      default:
        return EnglishLocalization.verifyEmailBeforeLogin;
    }
  }

  String get twoStepVerification {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.twoStepVerification;
      case 'Marathi':
        return MarathiLocalization.twoStepVerification;
      default:
        return EnglishLocalization.twoStepVerification;
    }
  }

  String get twoStepDescription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.twoStepDescription;
      case 'Marathi':
        return MarathiLocalization.twoStepDescription;
      default:
        return EnglishLocalization.twoStepDescription;
    }
  }

  String get twoStepEnabled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.twoStepEnabled;
      case 'Marathi':
        return MarathiLocalization.twoStepEnabled;
      default:
        return EnglishLocalization.twoStepEnabled;
    }
  }

  String get twoStepDisabled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.twoStepDisabled;
      case 'Marathi':
        return MarathiLocalization.twoStepDisabled;
      default:
        return EnglishLocalization.twoStepDisabled;
    }
  }

  String get enterCodeSentToEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterCodeSentToEmail;
      case 'Marathi':
        return MarathiLocalization.enterCodeSentToEmail;
      default:
        return EnglishLocalization.enterCodeSentToEmail;
    }
  }

  String get confirmAndEnable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmAndEnable;
      case 'Marathi':
        return MarathiLocalization.confirmAndEnable;
      default:
        return EnglishLocalization.confirmAndEnable;
    }
  }

  String get enterSixDigitCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterSixDigitCode;
      case 'Marathi':
        return MarathiLocalization.enterSixDigitCode;
      default:
        return EnglishLocalization.enterSixDigitCode;
    }
  }

  String get enterLoginCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterLoginCode;
      case 'Marathi':
        return MarathiLocalization.enterLoginCode;
      default:
        return EnglishLocalization.enterLoginCode;
    }
  }

  String get codeSentTo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.codeSentTo;
      case 'Marathi':
        return MarathiLocalization.codeSentTo;
      default:
        return EnglishLocalization.codeSentTo;
    }
  }

  String get verifyAndContinue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.verifyAndContinue;
      case 'Marathi':
        return MarathiLocalization.verifyAndContinue;
      default:
        return EnglishLocalization.verifyAndContinue;
    }
  }

  String get resendCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resendCode;
      case 'Marathi':
        return MarathiLocalization.resendCode;
      default:
        return EnglishLocalization.resendCode;
    }
  }

  String get accountCreationFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.accountCreationFailed;
      case 'Marathi':
        return MarathiLocalization.accountCreationFailed;
      default:
        return EnglishLocalization.accountCreationFailed;
    }
  }

  String get passwordsDoNotMatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.passwordsDoNotMatch;
      case 'Marathi':
        return MarathiLocalization.passwordsDoNotMatch;
      default:
        return EnglishLocalization.passwordsDoNotMatch;
    }
  }

  String get pleaseFillAllFields {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseFillAllFields;
      case 'Marathi':
        return MarathiLocalization.pleaseFillAllFields;
      default:
        return EnglishLocalization.pleaseFillAllFields;
    }
  }

  String get enterValid10DigitPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterValid10DigitPhone;
      case 'Marathi':
        return MarathiLocalization.enterValid10DigitPhone;
      default:
        return EnglishLocalization.enterValid10DigitPhone;
    }
  }

  String get changePasswordTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.changePasswordTitle;
      case 'Marathi':
        return MarathiLocalization.changePasswordTitle;
      default:
        return EnglishLocalization.changePasswordTitle;
    }
  }

  String get updateYourPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.updateYourPassword;
      case 'Marathi':
        return MarathiLocalization.updateYourPassword;
      default:
        return EnglishLocalization.updateYourPassword;
    }
  }

  String get enterOldAndNew {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterOldAndNew;
      case 'Marathi':
        return MarathiLocalization.enterOldAndNew;
      default:
        return EnglishLocalization.enterOldAndNew;
    }
  }

  String get oldPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.oldPassword;
      case 'Marathi':
        return MarathiLocalization.oldPassword;
      default:
        return EnglishLocalization.oldPassword;
    }
  }

  String get enterOldPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterOldPassword;
      case 'Marathi':
        return MarathiLocalization.enterOldPassword;
      default:
        return EnglishLocalization.enterOldPassword;
    }
  }

  String get newPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newPassword;
      case 'Marathi':
        return MarathiLocalization.newPassword;
      default:
        return EnglishLocalization.newPassword;
    }
  }

  String get enterNewPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterNewPassword;
      case 'Marathi':
        return MarathiLocalization.enterNewPassword;
      default:
        return EnglishLocalization.enterNewPassword;
    }
  }

  String get reenterNewPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reenterNewPassword;
      case 'Marathi':
        return MarathiLocalization.reenterNewPassword;
      default:
        return EnglishLocalization.reenterNewPassword;
    }
  }

  String get updatePassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.updatePassword;
      case 'Marathi':
        return MarathiLocalization.updatePassword;
      default:
        return EnglishLocalization.updatePassword;
    }
  }

  String get pleaseEnterOldPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterOldPassword;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterOldPassword;
      default:
        return EnglishLocalization.pleaseEnterOldPassword;
    }
  }

  String get pleaseEnterNewPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterNewPassword;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterNewPassword;
      default:
        return EnglishLocalization.pleaseEnterNewPassword;
    }
  }

  String get pleaseConfirmNewPassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseConfirmNewPassword;
      case 'Marathi':
        return MarathiLocalization.pleaseConfirmNewPassword;
      default:
        return EnglishLocalization.pleaseConfirmNewPassword;
    }
  }

  String get newPasswordDoNotMatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newPasswordDoNotMatch;
      case 'Marathi':
        return MarathiLocalization.newPasswordDoNotMatch;
      default:
        return EnglishLocalization.newPasswordDoNotMatch;
    }
  }

  String get newPasswordTooWeak {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newPasswordTooWeak;
      case 'Marathi':
        return MarathiLocalization.newPasswordTooWeak;
      default:
        return EnglishLocalization.newPasswordTooWeak;
    }
  }

  String get newPasswordMustDiffer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newPasswordMustDiffer;
      case 'Marathi':
        return MarathiLocalization.newPasswordMustDiffer;
      default:
        return EnglishLocalization.newPasswordMustDiffer;
    }
  }

  String get oldPasswordIncorrect {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.oldPasswordIncorrect;
      case 'Marathi':
        return MarathiLocalization.oldPasswordIncorrect;
      default:
        return EnglishLocalization.oldPasswordIncorrect;
    }
  }

  String get passwordUpdated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.passwordUpdated;
      case 'Marathi':
        return MarathiLocalization.passwordUpdated;
      default:
        return EnglishLocalization.passwordUpdated;
    }
  }

  String get failedToUpdatePassword {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToUpdatePassword;
      case 'Marathi':
        return MarathiLocalization.failedToUpdatePassword;
      default:
        return EnglishLocalization.failedToUpdatePassword;
    }
  }

  String get noUserLoggedIn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noUserLoggedIn;
      case 'Marathi':
        return MarathiLocalization.noUserLoggedIn;
      default:
        return EnglishLocalization.noUserLoggedIn;
    }
  }

  String get pleaseRelogin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseRelogin;
      case 'Marathi':
        return MarathiLocalization.pleaseRelogin;
      default:
        return EnglishLocalization.pleaseRelogin;
    }
  }

  String get passwordMinLength {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.passwordMinLength;
      case 'Marathi':
        return MarathiLocalization.passwordMinLength;
      default:
        return EnglishLocalization.passwordMinLength;
    }
  }

  String get passwordTips {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.passwordTips;
      case 'Marathi':
        return MarathiLocalization.passwordTips;
      default:
        return EnglishLocalization.passwordTips;
    }
  }

  String get useAtLeast6Chars {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useAtLeast6Chars;
      case 'Marathi':
        return MarathiLocalization.useAtLeast6Chars;
      default:
        return EnglishLocalization.useAtLeast6Chars;
    }
  }

  String get includeUpperLower {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includeUpperLower;
      case 'Marathi':
        return MarathiLocalization.includeUpperLower;
      default:
        return EnglishLocalization.includeUpperLower;
    }
  }

  String get addNumbersSpecial {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNumbersSpecial;
      case 'Marathi':
        return MarathiLocalization.addNumbersSpecial;
      default:
        return EnglishLocalization.addNumbersSpecial;
    }
  }

  String get avoidPersonalInfo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.avoidPersonalInfo;
      case 'Marathi':
        return MarathiLocalization.avoidPersonalInfo;
      default:
        return EnglishLocalization.avoidPersonalInfo;
    }
  }

  // ═══════════════════════════════════════════════════ Logs Viewer Page ═══════════════════════════════════════════════════

  String get appLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.appLogs;
      case 'Marathi':
        return MarathiLocalization.appLogs;
      default:
        return EnglishLocalization.appLogs;
    }
  }

  String get searchLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchLogs;
      case 'Marathi':
        return MarathiLocalization.searchLogs;
      default:
        return EnglishLocalization.searchLogs;
    }
  }

  String get clearLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearLogs;
      case 'Marathi':
        return MarathiLocalization.clearLogs;
      default:
        return EnglishLocalization.clearLogs;
    }
  }

  String get clearLogsConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearLogsConfirm;
      case 'Marathi':
        return MarathiLocalization.clearLogsConfirm;
      default:
        return EnglishLocalization.clearLogsConfirm;
    }
  }

  String get clearLogsMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearLogsMessage;
      case 'Marathi':
        return MarathiLocalization.clearLogsMessage;
      default:
        return EnglishLocalization.clearLogsMessage;
    }
  }

  String get shareLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareLogs;
      case 'Marathi':
        return MarathiLocalization.shareLogs;
      default:
        return EnglishLocalization.shareLogs;
    }
  }

  String get copyLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.copyLogs;
      case 'Marathi':
        return MarathiLocalization.copyLogs;
      default:
        return EnglishLocalization.copyLogs;
    }
  }

  String get logsCopied {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.logsCopied;
      case 'Marathi':
        return MarathiLocalization.logsCopied;
      default:
        return EnglishLocalization.logsCopied;
    }
  }

  String get enableAutoScroll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enableAutoScroll;
      case 'Marathi':
        return MarathiLocalization.enableAutoScroll;
      default:
        return EnglishLocalization.enableAutoScroll;
    }
  }

  String get disableAutoScroll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.disableAutoScroll;
      case 'Marathi':
        return MarathiLocalization.disableAutoScroll;
      default:
        return EnglishLocalization.disableAutoScroll;
    }
  }

  String get noLogsToDisplay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noLogsToDisplay;
      case 'Marathi':
        return MarathiLocalization.noLogsToDisplay;
      default:
        return EnglishLocalization.noLogsToDisplay;
    }
  }

  String get errorSharingLogs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSharingLogs;
      case 'Marathi':
        return MarathiLocalization.errorSharingLogs;
      default:
        return EnglishLocalization.errorSharingLogs;
    }
  }

  String get appLogsExported {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.appLogsExported;
      case 'Marathi':
        return MarathiLocalization.appLogsExported;
      default:
        return EnglishLocalization.appLogsExported;
    }
  }

  String get debug {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.debug;
      case 'Marathi':
        return MarathiLocalization.debug;
      default:
        return EnglishLocalization.debug;
    }
  }

  String get info {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.info;
      case 'Marathi':
        return MarathiLocalization.info;
      default:
        return EnglishLocalization.info;
    }
  }

  String get warn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.warn;
      case 'Marathi':
        return MarathiLocalization.warn;
      default:
        return EnglishLocalization.warn;
    }
  }

  String get level {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.level;
      case 'Marathi':
        return MarathiLocalization.level;
      default:
        return EnglishLocalization.level;
    }
  }

  String get stackTrace {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stackTrace;
      case 'Marathi':
        return MarathiLocalization.stackTrace;
      default:
        return EnglishLocalization.stackTrace;
    }
  }

  // Action Menu
  String get options {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.options;
      case 'Marathi':
        return MarathiLocalization.options;
      default:
        return EnglishLocalization.options;
    }
  }

  String get expandAction => _tokenText(
        EnglishLocalization.expandAction,
        HindiLocalization.expandAction,
        MarathiLocalization.expandAction,
      );

  String get downloadAction => _tokenText(
        EnglishLocalization.downloadAction,
        HindiLocalization.downloadAction,
        MarathiLocalization.downloadAction,
      );

  String get reportIssue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportIssue;
      case 'Marathi':
        return MarathiLocalization.reportIssue;
      default:
        return EnglishLocalization.reportIssue;
    }
  }

  // ═══════════════════════════════════════════════════ Purchase History Screen ═══════════════════════════════════════════════════
  String get purchaseHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseHistory;
      case 'Marathi':
        return MarathiLocalization.purchaseHistory;
      default:
        return EnglishLocalization.purchaseHistory;
    }
  }

  String get noPurchasesFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noPurchasesFound;
      case 'Marathi':
        return MarathiLocalization.noPurchasesFound;
      default:
        return EnglishLocalization.noPurchasesFound;
    }
  }

  String get addNewPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNewPurchase;
      case 'Marathi':
        return MarathiLocalization.addNewPurchase;
      default:
        return EnglishLocalization.addNewPurchase;
    }
  }

  // ═══════════════════════════════════════════════════ GST / Tax Settings ═══════════════════════════════════════════════════
  String get taxSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxSettings;
      case 'Marathi':
        return MarathiLocalization.taxSettings;
      default:
        return EnglishLocalization.taxSettings;
    }
  }

  String get taxConfiguration {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxConfiguration;
      case 'Marathi':
        return MarathiLocalization.taxConfiguration;
      default:
        return EnglishLocalization.taxConfiguration;
    }
  }

  String get enableCgst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enableCgst;
      case 'Marathi':
        return MarathiLocalization.enableCgst;
      default:
        return EnglishLocalization.enableCgst;
    }
  }

  String get enableSgst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enableSgst;
      case 'Marathi':
        return MarathiLocalization.enableSgst;
      default:
        return EnglishLocalization.enableSgst;
    }
  }

  String get enableOtherTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enableOtherTax;
      case 'Marathi':
        return MarathiLocalization.enableOtherTax;
      default:
        return EnglishLocalization.enableOtherTax;
    }
  }

  String get cgstPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cgstPercent;
      case 'Marathi':
        return MarathiLocalization.cgstPercent;
      default:
        return EnglishLocalization.cgstPercent;
    }
  }

  String get sgstPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sgstPercent;
      case 'Marathi':
        return MarathiLocalization.sgstPercent;
      default:
        return EnglishLocalization.sgstPercent;
    }
  }

  String get igstPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.igstPercent;
      case 'Marathi':
        return MarathiLocalization.igstPercent;
      default:
        return EnglishLocalization.igstPercent;
    }
  }

  String get otherTaxName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.otherTaxName;
      case 'Marathi':
        return MarathiLocalization.otherTaxName;
      default:
        return EnglishLocalization.otherTaxName;
    }
  }

  String get otherTaxPercent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.otherTaxPercent;
      case 'Marathi':
        return MarathiLocalization.otherTaxPercent;
      default:
        return EnglishLocalization.otherTaxPercent;
    }
  }

  String get defaultGstMode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultGstMode;
      case 'Marathi':
        return MarathiLocalization.defaultGstMode;
      default:
        return EnglishLocalization.defaultGstMode;
    }
  }

  String get includeGstInTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includeGstInTotal;
      case 'Marathi':
        return MarathiLocalization.includeGstInTotal;
      default:
        return EnglishLocalization.includeGstInTotal;
    }
  }

  String get excludeGstFromTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludeGstFromTotal;
      case 'Marathi':
        return MarathiLocalization.excludeGstFromTotal;
      default:
        return EnglishLocalization.excludeGstFromTotal;
    }
  }

  String get includeGstSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includeGstSubtitle;
      case 'Marathi':
        return MarathiLocalization.includeGstSubtitle;
      default:
        return EnglishLocalization.includeGstSubtitle;
    }
  }

  String get excludeGstSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludeGstSubtitle;
      case 'Marathi':
        return MarathiLocalization.excludeGstSubtitle;
      default:
        return EnglishLocalization.excludeGstSubtitle;
    }
  }

  String get billWithoutGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billWithoutGst;
      case 'Marathi':
        return MarathiLocalization.billWithoutGst;
      default:
        return EnglishLocalization.billWithoutGst;
    }
  }

  String get billWithGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billWithGst;
      case 'Marathi':
        return MarathiLocalization.billWithGst;
      default:
        return EnglishLocalization.billWithGst;
    }
  }

  String get gstCalculationMode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCalculationMode;
      case 'Marathi':
        return MarathiLocalization.gstCalculationMode;
      default:
        return EnglishLocalization.gstCalculationMode;
    }
  }

  String get taxMode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxMode;
      case 'Marathi':
        return MarathiLocalization.taxMode;
      default:
        return EnglishLocalization.taxMode;
    }
  }

  String get cgst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cgst;
      case 'Marathi':
        return MarathiLocalization.cgst;
      default:
        return EnglishLocalization.cgst;
    }
  }

  String get sgst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sgst;
      case 'Marathi':
        return MarathiLocalization.sgst;
      default:
        return EnglishLocalization.sgst;
    }
  }

  String get totalTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalTax;
      case 'Marathi':
        return MarathiLocalization.totalTax;
      default:
        return EnglishLocalization.totalTax;
    }
  }

  String get taxableValue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxableValue;
      case 'Marathi':
        return MarathiLocalization.taxableValue;
      default:
        return EnglishLocalization.taxableValue;
    }
  }

  String get pricesInclusiveOfGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pricesInclusiveOfGst;
      case 'Marathi':
        return MarathiLocalization.pricesInclusiveOfGst;
      default:
        return EnglishLocalization.pricesInclusiveOfGst;
    }
  }

  String get gstExtra {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExtra;
      case 'Marathi':
        return MarathiLocalization.gstExtra;
      default:
        return EnglishLocalization.gstExtra;
    }
  }

  String get enterValidPercentage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterValidPercentage;
      case 'Marathi':
        return MarathiLocalization.enterValidPercentage;
      default:
        return EnglishLocalization.enterValidPercentage;
    }
  }

  String get taxPercentageInputs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxPercentageInputs;
      case 'Marathi':
        return MarathiLocalization.taxPercentageInputs;
      default:
        return EnglishLocalization.taxPercentageInputs;
    }
  }

  String get taxToggles {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.taxToggles;
      case 'Marathi':
        return MarathiLocalization.taxToggles;
      default:
        return EnglishLocalization.taxToggles;
    }
  }

  // ═══════════════════════════════════════════════════ Billing Module Extended ═══════════════════════════════════════════════════
  String get linkCustomerToBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.linkCustomerToBill;
      case 'Marathi':
        return MarathiLocalization.linkCustomerToBill;
      default:
        return EnglishLocalization.linkCustomerToBill;
    }
  }

  String get autoLinkByPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.autoLinkByPhone;
      case 'Marathi':
        return MarathiLocalization.autoLinkByPhone;
      default:
        return EnglishLocalization.autoLinkByPhone;
    }
  }

  String get quickAddByCodeOrSearch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quickAddByCodeOrSearch;
      case 'Marathi':
        return MarathiLocalization.quickAddByCodeOrSearch;
      default:
        return EnglishLocalization.quickAddByCodeOrSearch;
    }
  }

  String get enterValidAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterValidAmount;
      case 'Marathi':
        return MarathiLocalization.enterValidAmount;
      default:
        return EnglishLocalization.enterValidAmount;
    }
  }

  String get pleaseEnterValidPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterValidPrice;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterValidPrice;
      default:
        return EnglishLocalization.pleaseEnterValidPrice;
    }
  }

  String get applyDiscountToBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.applyDiscountToBill;
      case 'Marathi':
        return MarathiLocalization.applyDiscountToBill;
      default:
        return EnglishLocalization.applyDiscountToBill;
    }
  }

  String get selectTaxMethod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectTaxMethod;
      case 'Marathi':
        return MarathiLocalization.selectTaxMethod;
      default:
        return EnglishLocalization.selectTaxMethod;
    }
  }

  String get noGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noGst;
      case 'Marathi':
        return MarathiLocalization.noGst;
      default:
        return EnglishLocalization.noGst;
    }
  }

  String get incl {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.incl;
      case 'Marathi':
        return MarathiLocalization.incl;
      default:
        return EnglishLocalization.incl;
    }
  }

  String get excl {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excl;
      case 'Marathi':
        return MarathiLocalization.excl;
      default:
        return EnglishLocalization.excl;
    }
  }

  String get selectPaymentMethod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectPaymentMethod;
      case 'Marathi':
        return MarathiLocalization.selectPaymentMethod;
      default:
        return EnglishLocalization.selectPaymentMethod;
    }
  }

  String get quickActions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quickActions;
      case 'Marathi':
        return MarathiLocalization.quickActions;
      default:
        return EnglishLocalization.quickActions;
    }
  }

  String get jumpToAnySection {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.jumpToAnySection;
      case 'Marathi':
        return MarathiLocalization.jumpToAnySection;
      default:
        return EnglishLocalization.jumpToAnySection;
    }
  }

  String get quotations {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotations;
      case 'Marathi':
        return MarathiLocalization.quotations;
      default:
        return EnglishLocalization.quotations;
    }
  }

  String get quotation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotation;
      case 'Marathi':
        return MarathiLocalization.quotation;
      default:
        return EnglishLocalization.quotation;
    }
  }

  String get newQuotation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newQuotation;
      case 'Marathi':
        return MarathiLocalization.newQuotation;
      default:
        return EnglishLocalization.newQuotation;
    }
  }

  String get quotationSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationSaved;
      case 'Marathi':
        return MarathiLocalization.quotationSaved;
      default:
        return EnglishLocalization.quotationSaved;
    }
  }

  String get quotationUpdated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationUpdated;
      case 'Marathi':
        return MarathiLocalization.quotationUpdated;
      default:
        return EnglishLocalization.quotationUpdated;
    }
  }

  String get noQuotationsFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noQuotationsFound;
      case 'Marathi':
        return MarathiLocalization.noQuotationsFound;
      default:
        return EnglishLocalization.noQuotationsFound;
    }
  }

  String get validUntil {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.validUntil;
      case 'Marathi':
        return MarathiLocalization.validUntil;
      default:
        return EnglishLocalization.validUntil;
    }
  }

  String get eventOrderDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.eventOrderDate;
      case 'Marathi':
        return MarathiLocalization.eventOrderDate;
      default:
        return EnglishLocalization.eventOrderDate;
    }
  }

  String get quotationOfflineOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationOfflineOnly;
      case 'Marathi':
        return MarathiLocalization.quotationOfflineOnly;
      default:
        return EnglishLocalization.quotationOfflineOnly;
    }
  }

  String get quotationOfflineOnlyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationOfflineOnlyHint;
      case 'Marathi':
        return MarathiLocalization.quotationOfflineOnlyHint;
      default:
        return EnglishLocalization.quotationOfflineOnlyHint;
    }
  }

  String get saveQuotation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveQuotation;
      case 'Marathi':
        return MarathiLocalization.saveQuotation;
      default:
        return EnglishLocalization.saveQuotation;
    }
  }

  String get quotationCustomerRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationCustomerRequired;
      case 'Marathi':
        return MarathiLocalization.quotationCustomerRequired;
      default:
        return EnglishLocalization.quotationCustomerRequired;
    }
  }

  String get searchQuotations {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchQuotations;
      case 'Marathi':
        return MarathiLocalization.searchQuotations;
      default:
        return EnglishLocalization.searchQuotations;
    }
  }

  String get quotationSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationSettings;
      case 'Marathi':
        return MarathiLocalization.quotationSettings;
      default:
        return EnglishLocalization.quotationSettings;
    }
  }

  String get quotationFormat {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quotationFormat;
      case 'Marathi':
        return MarathiLocalization.quotationFormat;
      default:
        return EnglishLocalization.quotationFormat;
    }
  }

  String get chooseQuotationFormat {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.chooseQuotationFormat;
      case 'Marathi':
        return MarathiLocalization.chooseQuotationFormat;
      default:
        return EnglishLocalization.chooseQuotationFormat;
    }
  }

  String get customizePrintedQuotation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customizePrintedQuotation;
      case 'Marathi':
        return MarathiLocalization.customizePrintedQuotation;
      default:
        return EnglishLocalization.customizePrintedQuotation;
    }
  }

  String get displayCustomerOnQuotation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.displayCustomerOnQuotation;
      case 'Marathi':
        return MarathiLocalization.displayCustomerOnQuotation;
      default:
        return EnglishLocalization.displayCustomerOnQuotation;
    }
  }

  String get productsOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsOnly;
      case 'Marathi':
        return MarathiLocalization.productsOnly;
      default:
        return EnglishLocalization.productsOnly;
    }
  }

  String get eventOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.eventOnly;
      case 'Marathi':
        return MarathiLocalization.eventOnly;
      default:
        return EnglishLocalization.eventOnly;
    }
  }

  String get eventAndProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.eventAndProducts;
      case 'Marathi':
        return MarathiLocalization.eventAndProducts;
      default:
        return EnglishLocalization.eventAndProducts;
    }
  }

  String get barcode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.barcode;
      case 'Marathi':
        return MarathiLocalization.barcode;
      default:
        return EnglishLocalization.barcode;
    }
  }

  String get createAndPrintInvoices {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createAndPrintInvoices;
      case 'Marathi':
        return MarathiLocalization.createAndPrintInvoices;
      default:
        return EnglishLocalization.createAndPrintInvoices;
    }
  }

  String get printColumnSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printColumnSettings;
      case 'Marathi':
        return MarathiLocalization.printColumnSettings;
      default:
        return EnglishLocalization.printColumnSettings;
    }
  }

  String get pdfCreationFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfCreationFailed;
      case 'Marathi':
        return MarathiLocalization.pdfCreationFailed;
      default:
        return EnglishLocalization.pdfCreationFailed;
    }
  }

  String get pdfFileEmpty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfFileEmpty;
      case 'Marathi':
        return MarathiLocalization.pdfFileEmpty;
      default:
        return EnglishLocalization.pdfFileEmpty;
    }
  }

  String get failedToGeneratePdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToGeneratePdf;
      case 'Marathi':
        return MarathiLocalization.failedToGeneratePdf;
      default:
        return EnglishLocalization.failedToGeneratePdf;
    }
  }

  String get partial {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.partial;
      case 'Marathi':
        return MarathiLocalization.partial;
      default:
        return EnglishLocalization.partial;
    }
  }

  String get customerOptionalHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerOptionalHint;
      case 'Marathi':
        return MarathiLocalization.customerOptionalHint;
      default:
        return EnglishLocalization.customerOptionalHint;
    }
  }

  String get billOptionsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billOptionsTitle;
      case 'Marathi':
        return MarathiLocalization.billOptionsTitle;
      default:
        return EnglishLocalization.billOptionsTitle;
    }
  }

  String billOptionsSubtitle(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billOptionsSubtitle(count);
      case 'Marathi':
        return MarathiLocalization.billOptionsSubtitle(count);
      default:
        return EnglishLocalization.billOptionsSubtitle(count);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════ Availability Module Extended ═══════════════════════════════════════════════════════════════════════════

  String get exporting {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.exporting;
      case 'Marathi':
        return MarathiLocalization.exporting;
      default:
        return EnglishLocalization.exporting;
    }
  }

  String get productsWillBeIncluded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsWillBeIncluded;
      case 'Marathi':
        return MarathiLocalization.productsWillBeIncluded;
      default:
        return EnglishLocalization.productsWillBeIncluded;
    }
  }

  String get previewAndGenerate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.previewAndGenerate;
      case 'Marathi':
        return MarathiLocalization.previewAndGenerate;
      default:
        return EnglishLocalization.previewAndGenerate;
    }
  }

  String get noProductsForFilter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsForFilter;
      case 'Marathi':
        return MarathiLocalization.noProductsForFilter;
      default:
        return EnglishLocalization.noProductsForFilter;
    }
  }

  String get errorOpeningPreview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorOpeningPreview;
      case 'Marathi':
        return MarathiLocalization.errorOpeningPreview;
      default:
        return EnglishLocalization.errorOpeningPreview;
    }
  }

  String get expiredProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiredProducts;
      case 'Marathi':
        return MarathiLocalization.expiredProducts;
      default:
        return EnglishLocalization.expiredProducts;
    }
  }

  String get clearFilter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearFilter;
      case 'Marathi':
        return MarathiLocalization.clearFilter;
      default:
        return EnglishLocalization.clearFilter;
    }
  }

  String get addProductsToSeeInventory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addProductsToSeeInventory;
      case 'Marathi':
        return MarathiLocalization.addProductsToSeeInventory;
      default:
        return EnglishLocalization.addProductsToSeeInventory;
    }
  }

  String get tryDifferentSearchTerm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tryDifferentSearchTerm;
      case 'Marathi':
        return MarathiLocalization.tryDifferentSearchTerm;
      default:
        return EnglishLocalization.tryDifferentSearchTerm;
    }
  }

  String get sell {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sell;
      case 'Marathi':
        return MarathiLocalization.sell;
      default:
        return EnglishLocalization.sell;
    }
  }

  String get expired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expired;
      case 'Marathi':
        return MarathiLocalization.expired;
      default:
        return EnglishLocalization.expired;
    }
  }

  String get expiringSoon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiringSoon;
      case 'Marathi':
        return MarathiLocalization.expiringSoon;
      default:
        return EnglishLocalization.expiringSoon;
    }
  }

  String get emptyBatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.emptyBatch;
      case 'Marathi':
        return MarathiLocalization.emptyBatch;
      default:
        return EnglishLocalization.emptyBatch;
    }
  }

  String get batchExpiredRemove {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.batchExpiredRemove;
      case 'Marathi':
        return MarathiLocalization.batchExpiredRemove;
      default:
        return EnglishLocalization.batchExpiredRemove;
    }
  }

  String get reportPreview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportPreview;
      case 'Marathi':
        return MarathiLocalization.reportPreview;
      default:
        return EnglishLocalization.reportPreview;
    }
  }

  String get allSelected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allSelected;
      case 'Marathi':
        return MarathiLocalization.allSelected;
      default:
        return EnglishLocalization.allSelected;
    }
  }

  String get tapItemsToIncludeExclude {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapItemsToIncludeExclude;
      case 'Marathi':
        return MarathiLocalization.tapItemsToIncludeExclude;
      default:
        return EnglishLocalization.tapItemsToIncludeExclude;
    }
  }

  String get noItemsToDisplay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noItemsToDisplay;
      case 'Marathi':
        return MarathiLocalization.noItemsToDisplay;
      default:
        return EnglishLocalization.noItemsToDisplay;
    }
  }

  String get addProductsToGenerateReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addProductsToGenerateReport;
      case 'Marathi':
        return MarathiLocalization.addProductsToGenerateReport;
      default:
        return EnglishLocalization.addProductsToGenerateReport;
    }
  }

  String get hsn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.hsn;
      case 'Marathi':
        return MarathiLocalization.hsn;
      default:
        return EnglishLocalization.hsn;
    }
  }

  String get value {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.value;
      case 'Marathi':
        return MarathiLocalization.value;
      default:
        return EnglishLocalization.value;
    }
  }

  String get orderQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderQuantity;
      case 'Marathi':
        return MarathiLocalization.orderQuantity;
      default:
        return EnglishLocalization.orderQuantity;
    }
  }

  String get enterQuantityToOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterQuantityToOrder;
      case 'Marathi':
        return MarathiLocalization.enterQuantityToOrder;
      default:
        return EnglishLocalization.enterQuantityToOrder;
    }
  }

  String get generating {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generating;
      case 'Marathi':
        return MarathiLocalization.generating;
      default:
        return EnglishLocalization.generating;
    }
  }

  String get generate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generate;
      case 'Marathi':
        return MarathiLocalization.generate;
      default:
        return EnglishLocalization.generate;
    }
  }

  String get pleaseSelectAtLeastOneItem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseSelectAtLeastOneItem;
      case 'Marathi':
        return MarathiLocalization.pleaseSelectAtLeastOneItem;
      default:
        return EnglishLocalization.pleaseSelectAtLeastOneItem;
    }
  }

  String get selling {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selling;
      case 'Marathi':
        return MarathiLocalization.selling;
      default:
        return EnglishLocalization.selling;
    }
  }

  // ═══════════════════════════════════════════════════ Purchase Module Extended Getters ═══════════════════════════════════════════════════

  String get createNewProductRecord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createNewProductRecord;
      case 'Marathi':
        return MarathiLocalization.createNewProductRecord;
      default:
        return EnglishLocalization.createNewProductRecord;
    }
  }

  String get hsnCodeRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.hsnCodeRequired;
      case 'Marathi':
        return MarathiLocalization.hsnCodeRequired;
      default:
        return EnglishLocalization.hsnCodeRequired;
    }
  }

  String get hsnCode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.hsnCode;
      case 'Marathi':
        return MarathiLocalization.hsnCode;
      default:
        return EnglishLocalization.hsnCode;
    }
  }

  String get applyGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.applyGst;
      case 'Marathi':
        return MarathiLocalization.applyGst;
      default:
        return EnglishLocalization.applyGst;
    }
  }

  String get applyGstHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.applyGstHint;
      case 'Marathi':
        return MarathiLocalization.applyGstHint;
      default:
        return EnglishLocalization.applyGstHint;
    }
  }

  String get productPricesGstSetOnPurchaseHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productPricesGstSetOnPurchaseHint;
      case 'Marathi':
        return MarathiLocalization.productPricesGstSetOnPurchaseHint;
      default:
        return EnglishLocalization.productPricesGstSetOnPurchaseHint;
    }
  }

  String get tapToSelect {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapToSelect;
      case 'Marathi':
        return MarathiLocalization.tapToSelect;
      default:
        return EnglishLocalization.tapToSelect;
    }
  }

  String get perUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.perUnit;
      case 'Marathi':
        return MarathiLocalization.perUnit;
      default:
        return EnglishLocalization.perUnit;
    }
  }

  String get expiryDateAfterProduction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiryDateAfterProduction;
      case 'Marathi':
        return MarathiLocalization.expiryDateAfterProduction;
      default:
        return EnglishLocalization.expiryDateAfterProduction;
    }
  }

  String get purchaseProcessingFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseProcessingFailed;
      case 'Marathi':
        return MarathiLocalization.purchaseProcessingFailed;
      default:
        return EnglishLocalization.purchaseProcessingFailed;
    }
  }

  String get createNewSupplierRecord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createNewSupplierRecord;
      case 'Marathi':
        return MarathiLocalization.createNewSupplierRecord;
      default:
        return EnglishLocalization.createNewSupplierRecord;
    }
  }

  String get enterTenDigitNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterTenDigitNumber;
      case 'Marathi':
        return MarathiLocalization.enterTenDigitNumber;
      default:
        return EnglishLocalization.enterTenDigitNumber;
    }
  }

  String get createNewCompanyRecord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.createNewCompanyRecord;
      case 'Marathi':
        return MarathiLocalization.createNewCompanyRecord;
      default:
        return EnglishLocalization.createNewCompanyRecord;
    }
  }

  String get addPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addPurchase;
      case 'Marathi':
        return MarathiLocalization.addPurchase;
      default:
        return EnglishLocalization.addPurchase;
    }
  }

  String get purchaseCartTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseCartTitle;
      case 'Marathi':
        return MarathiLocalization.purchaseCartTitle;
      default:
        return EnglishLocalization.purchaseCartTitle;
    }
  }

  String get addProductToCart {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addProductToCart;
      case 'Marathi':
        return MarathiLocalization.addProductToCart;
      default:
        return EnglishLocalization.addProductToCart;
    }
  }

  String get addToCart {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addToCart;
      case 'Marathi':
        return MarathiLocalization.addToCart;
      default:
        return EnglishLocalization.addToCart;
    }
  }

  String get payAndSave {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payAndSave;
      case 'Marathi':
        return MarathiLocalization.payAndSave;
      default:
        return EnglishLocalization.payAndSave;
    }
  }

  String get saveOnCredit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saveOnCredit;
      case 'Marathi':
        return MarathiLocalization.saveOnCredit;
      default:
        return EnglishLocalization.saveOnCredit;
    }
  }

  String get amountDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.amountDue;
      case 'Marathi':
        return MarathiLocalization.amountDue;
      default:
        return EnglishLocalization.amountDue;
    }
  }

  String get previousPendingPayable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.previousPendingPayable;
      case 'Marathi':
        return MarathiLocalization.previousPendingPayable;
      default:
        return EnglishLocalization.previousPendingPayable;
    }
  }

  String get cartGrandTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cartGrandTotal;
      case 'Marathi':
        return MarathiLocalization.cartGrandTotal;
      default:
        return EnglishLocalization.cartGrandTotal;
    }
  }

  String get cartEmptyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cartEmptyHint;
      case 'Marathi':
        return MarathiLocalization.cartEmptyHint;
      default:
        return EnglishLocalization.cartEmptyHint;
    }
  }

  String get yourCartIsEmpty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.yourCartIsEmpty;
      case 'Marathi':
        return MarathiLocalization.yourCartIsEmpty;
      default:
        return EnglishLocalization.yourCartIsEmpty;
    }
  }

  String get amountDueBreakdown {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.amountDueBreakdown;
      case 'Marathi':
        return MarathiLocalization.amountDueBreakdown;
      default:
        return EnglishLocalization.amountDueBreakdown;
    }
  }

  String cartEmptyForSupplier(String supplierName) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cartEmptyForSupplier(supplierName);
      case 'Marathi':
        return MarathiLocalization.cartEmptyForSupplier(supplierName);
      default:
        return EnglishLocalization.cartEmptyForSupplier(supplierName);
    }
  }

  String cartItemsBadge(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cartItemsBadge(count);
      case 'Marathi':
        return MarathiLocalization.cartItemsBadge(count);
      default:
        return EnglishLocalization.cartItemsBadge(count);
    }
  }

  String get discardCartConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.discardCartConfirm;
      case 'Marathi':
        return MarathiLocalization.discardCartConfirm;
      default:
        return EnglishLocalization.discardCartConfirm;
    }
  }

  String get purchasePaymentCheck {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePaymentCheck;
      case 'Marathi':
        return MarathiLocalization.purchasePaymentCheck;
      default:
        return EnglishLocalization.purchasePaymentCheck;
    }
  }

  String get selectSupplierToPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectSupplierToPurchase;
      case 'Marathi':
        return MarathiLocalization.selectSupplierToPurchase;
      default:
        return EnglishLocalization.selectSupplierToPurchase;
    }
  }

  String get purchaseCartSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseCartSaved;
      case 'Marathi':
        return MarathiLocalization.purchaseCartSaved;
      default:
        return EnglishLocalization.purchaseCartSaved;
    }
  }

  String get purchaseCartPaidSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseCartPaidSaved;
      case 'Marathi':
        return MarathiLocalization.purchaseCartPaidSaved;
      default:
        return EnglishLocalization.purchaseCartPaidSaved;
    }
  }

  String get returnCartTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCartTitle;
      case 'Marathi':
        return MarathiLocalization.returnCartTitle;
      default:
        return EnglishLocalization.returnCartTitle;
    }
  }

  String get addProductToReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addProductToReturn;
      case 'Marathi':
        return MarathiLocalization.addProductToReturn;
      default:
        return EnglishLocalization.addProductToReturn;
    }
  }

  String get yourReturnCartIsEmpty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.yourReturnCartIsEmpty;
      case 'Marathi':
        return MarathiLocalization.yourReturnCartIsEmpty;
      default:
        return EnglishLocalization.yourReturnCartIsEmpty;
    }
  }

  String returnCartEmptyForSupplier(String supplierName) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCartEmptyForSupplier(supplierName);
      case 'Marathi':
        return MarathiLocalization.returnCartEmptyForSupplier(supplierName);
      default:
        return EnglishLocalization.returnCartEmptyForSupplier(supplierName);
    }
  }

  String get returnCartTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCartTotal;
      case 'Marathi':
        return MarathiLocalization.returnCartTotal;
      default:
        return EnglishLocalization.returnCartTotal;
    }
  }

  String get returnOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnOnly;
      case 'Marathi':
        return MarathiLocalization.returnOnly;
      default:
        return EnglishLocalization.returnOnly;
    }
  }

  String get returnAndUpdateLedger {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnAndUpdateLedger;
      case 'Marathi':
        return MarathiLocalization.returnAndUpdateLedger;
      default:
        return EnglishLocalization.returnAndUpdateLedger;
    }
  }

  String get updateSupplierLedger {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.updateSupplierLedger;
      case 'Marathi':
        return MarathiLocalization.updateSupplierLedger;
      default:
        return EnglishLocalization.updateSupplierLedger;
    }
  }

  String get ledgerCreditAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.ledgerCreditAmount;
      case 'Marathi':
        return MarathiLocalization.ledgerCreditAmount;
      default:
        return EnglishLocalization.ledgerCreditAmount;
    }
  }

  String get startPurchaseReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.startPurchaseReturn;
      case 'Marathi':
        return MarathiLocalization.startPurchaseReturn;
      default:
        return EnglishLocalization.startPurchaseReturn;
    }
  }

  String get selectSupplierToReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectSupplierToReturn;
      case 'Marathi':
        return MarathiLocalization.selectSupplierToReturn;
      default:
        return EnglishLocalization.selectSupplierToReturn;
    }
  }

  String get availableToReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.availableToReturn;
      case 'Marathi':
        return MarathiLocalization.availableToReturn;
      default:
        return EnglishLocalization.availableToReturn;
    }
  }

  String get discardReturnCartConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.discardReturnCartConfirm;
      case 'Marathi':
        return MarathiLocalization.discardReturnCartConfirm;
      default:
        return EnglishLocalization.discardReturnCartConfirm;
    }
  }

  String get returnCartProcessed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCartProcessed;
      case 'Marathi':
        return MarathiLocalization.returnCartProcessed;
      default:
        return EnglishLocalization.returnCartProcessed;
    }
  }

  String get returnCartProcessedWithLedger {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnCartProcessedWithLedger;
      case 'Marathi':
        return MarathiLocalization.returnCartProcessedWithLedger;
      default:
        return EnglishLocalization.returnCartProcessedWithLedger;
    }
  }

  String get noReturnableProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noReturnableProducts;
      case 'Marathi':
        return MarathiLocalization.noReturnableProducts;
      default:
        return EnglishLocalization.noReturnableProducts;
    }
  }

  String get purchaseReturnCreditEntry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseReturnCreditEntry;
      case 'Marathi':
        return MarathiLocalization.purchaseReturnCreditEntry;
      default:
        return EnglishLocalization.purchaseReturnCreditEntry;
    }
  }

  String get recordNewInventoryPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.recordNewInventoryPurchase;
      case 'Marathi':
        return MarathiLocalization.recordNewInventoryPurchase;
      default:
        return EnglishLocalization.recordNewInventoryPurchase;
    }
  }

  String get selectionDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectionDetails;
      case 'Marathi':
        return MarathiLocalization.selectionDetails;
      default:
        return EnglishLocalization.selectionDetails;
    }
  }

  String get mfgDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.mfgDate;
      case 'Marathi':
        return MarathiLocalization.mfgDate;
      default:
        return EnglishLocalization.mfgDate;
    }
  }

  String get purchaseQuantity {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseQuantity;
      case 'Marathi':
        return MarathiLocalization.purchaseQuantity;
      default:
        return EnglishLocalization.purchaseQuantity;
    }
  }

  String get measurementUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.measurementUnit;
      case 'Marathi':
        return MarathiLocalization.measurementUnit;
      default:
        return EnglishLocalization.measurementUnit;
    }
  }

  String get selectUnit => _tokenText(
        EnglishLocalization.selectUnit,
        HindiLocalization.selectUnit,
        MarathiLocalization.selectUnit,
      );

  String get searchUnits => _tokenText(
        EnglishLocalization.searchUnits,
        HindiLocalization.searchUnits,
        MarathiLocalization.searchUnits,
      );

  String get noUnitsFound => _tokenText(
        EnglishLocalization.noUnitsFound,
        HindiLocalization.noUnitsFound,
        MarathiLocalization.noUnitsFound,
      );

  String get noUnitsAvailable => _tokenText(
        EnglishLocalization.noUnitsAvailable,
        HindiLocalization.noUnitsAvailable,
        MarathiLocalization.noUnitsAvailable,
      );

  String get warrantyPeriod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.warrantyPeriod;
      case 'Marathi':
        return MarathiLocalization.warrantyPeriod;
      default:
        return EnglishLocalization.warrantyPeriod;
    }
  }

  String get selectText {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectText;
      case 'Marathi':
        return MarathiLocalization.selectText;
      default:
        return EnglishLocalization.selectText;
    }
  }

  String get pricing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pricing;
      case 'Marathi':
        return MarathiLocalization.pricing;
      default:
        return EnglishLocalization.pricing;
    }
  }

  String get totalAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalAmount;
      case 'Marathi':
        return MarathiLocalization.totalAmount;
      default:
        return EnglishLocalization.totalAmount;
    }
  }

  String get addNotesAboutPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addNotesAboutPurchase;
      case 'Marathi':
        return MarathiLocalization.addNotesAboutPurchase;
      default:
        return EnglishLocalization.addNotesAboutPurchase;
    }
  }

  String get productsAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsAvailable;
      case 'Marathi':
        return MarathiLocalization.productsAvailable;
      default:
        return EnglishLocalization.productsAvailable;
    }
  }

  String get suppliersAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.suppliersAvailable;
      case 'Marathi':
        return MarathiLocalization.suppliersAvailable;
      default:
        return EnglishLocalization.suppliersAvailable;
    }
  }

  String get companiesAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.companiesAvailable;
      case 'Marathi':
        return MarathiLocalization.companiesAvailable;
      default:
        return EnglishLocalization.companiesAvailable;
    }
  }

  String get viewDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewDetails;
      case 'Marathi':
        return MarathiLocalization.viewDetails;
      default:
        return EnglishLocalization.viewDetails;
    }
  }

  String get editPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editPurchase;
      case 'Marathi':
        return MarathiLocalization.editPurchase;
      default:
        return EnglishLocalization.editPurchase;
    }
  }

  String get unit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unit;
      case 'Marathi':
        return MarathiLocalization.unit;
      default:
        return EnglishLocalization.unit;
    }
  }

  String get purchaseDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseDate;
      case 'Marathi':
        return MarathiLocalization.purchaseDate;
      default:
        return EnglishLocalization.purchaseDate;
    }
  }

  String get warrantyMonths {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.warrantyMonths;
      case 'Marathi':
        return MarathiLocalization.warrantyMonths;
      default:
        return EnglishLocalization.warrantyMonths;
    }
  }

  String get notSet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notSet;
      case 'Marathi':
        return MarathiLocalization.notSet;
      default:
        return EnglishLocalization.notSet;
    }
  }

  String get customFields {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customFields;
      case 'Marathi':
        return MarathiLocalization.customFields;
      default:
        return EnglishLocalization.customFields;
    }
  }

  String get yes {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.yes;
      case 'Marathi':
        return MarathiLocalization.yes;
      default:
        return EnglishLocalization.yes;
    }
  }

  String get no {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.no;
      case 'Marathi':
        return MarathiLocalization.no;
      default:
        return EnglishLocalization.no;
    }
  }

  String get quantityCannotBeLess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.quantityCannotBeLess;
      case 'Marathi':
        return MarathiLocalization.quantityCannotBeLess;
      default:
        return EnglishLocalization.quantityCannotBeLess;
    }
  }

  String get alreadySold {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.alreadySold;
      case 'Marathi':
        return MarathiLocalization.alreadySold;
      default:
        return EnglishLocalization.alreadySold;
    }
  }

  String get purchaseUpdatedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseUpdatedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.purchaseUpdatedSuccessfully;
      default:
        return EnglishLocalization.purchaseUpdatedSuccessfully;
    }
  }

  String get errorUpdatingPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorUpdatingPurchase;
      case 'Marathi':
        return MarathiLocalization.errorUpdatingPurchase;
      default:
        return EnglishLocalization.errorUpdatingPurchase;
    }
  }

  String get activeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.activeLabel;
      case 'Marathi':
        return MarathiLocalization.activeLabel;
      default:
        return EnglishLocalization.activeLabel;
    }
  }

  String get unknownText {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unknownText;
      case 'Marathi':
        return MarathiLocalization.unknownText;
      default:
        return EnglishLocalization.unknownText;
    }
  }

  String get clearText {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearText;
      case 'Marathi':
        return MarathiLocalization.clearText;
      default:
        return EnglishLocalization.clearText;
    }
  }

  String get searchSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchSupplier;
      case 'Marathi':
        return MarathiLocalization.searchSupplier;
      default:
        return EnglishLocalization.searchSupplier;
    }
  }

  String get unknownSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unknownSupplier;
      case 'Marathi':
        return MarathiLocalization.unknownSupplier;
      default:
        return EnglishLocalization.unknownSupplier;
    }
  }

  String get purchaseHistoryWillAppear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseHistoryWillAppear;
      case 'Marathi':
        return MarathiLocalization.purchaseHistoryWillAppear;
      default:
        return EnglishLocalization.purchaseHistoryWillAppear;
    }
  }

  String get noMatchingPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noMatchingPurchases;
      case 'Marathi':
        return MarathiLocalization.noMatchingPurchases;
      default:
        return EnglishLocalization.noMatchingPurchases;
    }
  }

  String get tryAdjustingFilters {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tryAdjustingFilters;
      case 'Marathi':
        return MarathiLocalization.tryAdjustingFilters;
      default:
        return EnglishLocalization.tryAdjustingFilters;
    }
  }

  String get tapToAddFirstPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapToAddFirstPurchase;
      case 'Marathi':
        return MarathiLocalization.tapToAddFirstPurchase;
      default:
        return EnglishLocalization.tapToAddFirstPurchase;
    }
  }

  String get totalQty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalQty;
      case 'Marathi':
        return MarathiLocalization.totalQty;
      default:
        return EnglishLocalization.totalQty;
    }
  }

  String get totalValue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalValue;
      case 'Marathi':
        return MarathiLocalization.totalValue;
      default:
        return EnglishLocalization.totalValue;
    }
  }

  String get purchaseReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseReturn;
      case 'Marathi':
        return MarathiLocalization.purchaseReturn;
      default:
        return EnglishLocalization.purchaseReturn;
    }
  }

  String get returnStockToSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnStockToSupplier;
      case 'Marathi':
        return MarathiLocalization.returnStockToSupplier;
      default:
        return EnglishLocalization.returnStockToSupplier;
    }
  }

  String get fullBatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.fullBatch;
      case 'Marathi':
        return MarathiLocalization.fullBatch;
      default:
        return EnglishLocalization.fullBatch;
    }
  }

  String get newReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newReturn;
      case 'Marathi':
        return MarathiLocalization.newReturn;
      default:
        return EnglishLocalization.newReturn;
    }
  }

  String get returnHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnHistory;
      case 'Marathi':
        return MarathiLocalization.returnHistory;
      default:
        return EnglishLocalization.returnHistory;
    }
  }

  String get expiry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiry;
      case 'Marathi':
        return MarathiLocalization.expiry;
      default:
        return EnglishLocalization.expiry;
    }
  }

  String get productText {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productText;
      case 'Marathi':
        return MarathiLocalization.productText;
      default:
        return EnglishLocalization.productText;
    }
  }

  String get deletePurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deletePurchase;
      case 'Marathi':
        return MarathiLocalization.deletePurchase;
      default:
        return EnglishLocalization.deletePurchase;
    }
  }

  String get confirmDeletePurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmDeletePurchase;
      case 'Marathi':
        return MarathiLocalization.confirmDeletePurchase;
      default:
        return EnglishLocalization.confirmDeletePurchase;
    }
  }

  String get purchaseDeletedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseDeletedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.purchaseDeletedSuccessfully;
      default:
        return EnglishLocalization.purchaseDeletedSuccessfully;
    }
  }

  String get errorDeletingPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorDeletingPurchase;
      case 'Marathi':
        return MarathiLocalization.errorDeletingPurchase;
      default:
        return EnglishLocalization.errorDeletingPurchase;
    }
  }

  String get noProductsMatchSearch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noProductsMatchSearch;
      case 'Marathi':
        return MarathiLocalization.noProductsMatchSearch;
      default:
        return EnglishLocalization.noProductsMatchSearch;
    }
  }

  String get productsLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsLabel;
      case 'Marathi':
        return MarathiLocalization.productsLabel;
      default:
        return EnglishLocalization.productsLabel;
    }
  }

  String get itemsLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.itemsLabel;
      case 'Marathi':
        return MarathiLocalization.itemsLabel;
      default:
        return EnglishLocalization.itemsLabel;
    }
  }

  String get noReturnsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noReturnsYet;
      case 'Marathi':
        return MarathiLocalization.noReturnsYet;
      default:
        return EnglishLocalization.noReturnsYet;
    }
  }

  String get processFirstReturn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.processFirstReturn;
      case 'Marathi':
        return MarathiLocalization.processFirstReturn;
      default:
        return EnglishLocalization.processFirstReturn;
    }
  }

  String get returnProcessedSuccessfully {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnProcessedSuccessfully;
      case 'Marathi':
        return MarathiLocalization.returnProcessedSuccessfully;
      default:
        return EnglishLocalization.returnProcessedSuccessfully;
    }
  }

  // Dashboard Extended
  String get upcomingEvents {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upcomingEvents;
      case 'Marathi':
        return MarathiLocalization.upcomingEvents;
      default:
        return EnglishLocalization.upcomingEvents;
    }
  }

  String get upcoming {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.upcoming;
      case 'Marathi':
        return MarathiLocalization.upcoming;
      default:
        return EnglishLocalization.upcoming;
    }
  }

  String get margin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.margin;
      case 'Marathi':
        return MarathiLocalization.margin;
      default:
        return EnglishLocalization.margin;
    }
  }

  String get itemsReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.itemsReturned;
      case 'Marathi':
        return MarathiLocalization.itemsReturned;
      default:
        return EnglishLocalization.itemsReturned;
    }
  }

  String get purchaseReturnShort {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseReturnShort;
      case 'Marathi':
        return MarathiLocalization.purchaseReturnShort;
      default:
        return EnglishLocalization.purchaseReturnShort;
    }
  }

  // Customer Extended
  String get deleteCustomerConfirmation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.deleteCustomerConfirmation;
      case 'Marathi':
        return MarathiLocalization.deleteCustomerConfirmation;
      default:
        return EnglishLocalization.deleteCustomerConfirmation;
    }
  }

  String get customerUpdatedSuccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerUpdatedSuccess;
      case 'Marathi':
        return MarathiLocalization.customerUpdatedSuccess;
      default:
        return EnglishLocalization.customerUpdatedSuccess;
    }
  }

  String get customerSavedOffline {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerSavedOffline;
      case 'Marathi':
        return MarathiLocalization.customerSavedOffline;
      default:
        return EnglishLocalization.customerSavedOffline;
    }
  }

  String get errorSavingCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingCustomer;
      case 'Marathi':
        return MarathiLocalization.errorSavingCustomer;
      default:
        return EnglishLocalization.errorSavingCustomer;
    }
  }

  String get customerDeletedSuccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerDeletedSuccess;
      case 'Marathi':
        return MarathiLocalization.customerDeletedSuccess;
      default:
        return EnglishLocalization.customerDeletedSuccess;
    }
  }

  String get errorDeletingCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorDeletingCustomer;
      case 'Marathi':
        return MarathiLocalization.errorDeletingCustomer;
      default:
        return EnglishLocalization.errorDeletingCustomer;
    }
  }

  String get synced {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.synced;
      case 'Marathi':
        return MarathiLocalization.synced;
      default:
        return EnglishLocalization.synced;
    }
  }

  String get syncPending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.syncPending;
      case 'Marathi':
        return MarathiLocalization.syncPending;
      default:
        return EnglishLocalization.syncPending;
    }
  }

  String get contactMustBe10Digits {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactMustBe10Digits;
      case 'Marathi':
        return MarathiLocalization.contactMustBe10Digits;
      default:
        return EnglishLocalization.contactMustBe10Digits;
    }
  }

  String get errorLoadingCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingCustomers;
      case 'Marathi':
        return MarathiLocalization.errorLoadingCustomers;
      default:
        return EnglishLocalization.errorLoadingCustomers;
    }
  }

  String get unsynced {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unsynced;
      case 'Marathi':
        return MarathiLocalization.unsynced;
      default:
        return EnglishLocalization.unsynced;
    }
  }

  String get allSynced {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allSynced;
      case 'Marathi':
        return MarathiLocalization.allSynced;
      default:
        return EnglishLocalization.allSynced;
    }
  }

  String get sortByName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sortByName;
      case 'Marathi':
        return MarathiLocalization.sortByName;
      default:
        return EnglishLocalization.sortByName;
    }
  }

  String get sortByDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sortByDate;
      case 'Marathi':
        return MarathiLocalization.sortByDate;
      default:
        return EnglishLocalization.sortByDate;
    }
  }

  String get financeHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.financeHistory;
      case 'Marathi':
        return MarathiLocalization.financeHistory;
      default:
        return EnglishLocalization.financeHistory;
    }
  }

  String get clearBalance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearBalance;
      case 'Marathi':
        return MarathiLocalization.clearBalance;
      default:
        return EnglishLocalization.clearBalance;
    }
  }

  String get totalBilled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.totalBilled;
      case 'Marathi':
        return MarathiLocalization.totalBilled;
      default:
        return EnglishLocalization.totalBilled;
    }
  }

  String get noBillsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noBillsYet;
      case 'Marathi':
        return MarathiLocalization.noBillsYet;
      default:
        return EnglishLocalization.noBillsYet;
    }
  }

  String get billsWillAppearHere {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billsWillAppearHere;
      case 'Marathi':
        return MarathiLocalization.billsWillAppearHere;
      default:
        return EnglishLocalization.billsWillAppearHere;
    }
  }

  String get noEventsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noEventsYet;
      case 'Marathi':
        return MarathiLocalization.noEventsYet;
      default:
        return EnglishLocalization.noEventsYet;
    }
  }

  String get eventsWillAppearHere {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.eventsWillAppearHere;
      case 'Marathi':
        return MarathiLocalization.eventsWillAppearHere;
      default:
        return EnglishLocalization.eventsWillAppearHere;
    }
  }

  String get customerCredit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerCredit;
      case 'Marathi':
        return MarathiLocalization.customerCredit;
      default:
        return EnglishLocalization.customerCredit;
    }
  }

  String get customerWallet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerWallet;
      case 'Marathi':
        return MarathiLocalization.customerWallet;
      default:
        return EnglishLocalization.customerWallet;
    }
  }

  String get customerHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerHistory;
      case 'Marathi':
        return MarathiLocalization.customerHistory;
      default:
        return EnglishLocalization.customerHistory;
    }
  }

  String get financeTotalOrders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.financeTotalOrders;
      case 'Marathi':
        return MarathiLocalization.financeTotalOrders;
      default:
        return EnglishLocalization.financeTotalOrders;
    }
  }

  String get financeAdvance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.financeAdvance;
      case 'Marathi':
        return MarathiLocalization.financeAdvance;
      default:
        return EnglishLocalization.financeAdvance;
    }
  }

  String get financeRemaining {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.financeRemaining;
      case 'Marathi':
        return MarathiLocalization.financeRemaining;
      default:
        return EnglishLocalization.financeRemaining;
    }
  }

  // Events & Orders Extended
  String get orderUpdated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderUpdated;
      case 'Marathi':
        return MarathiLocalization.orderUpdated;
      default:
        return EnglishLocalization.orderUpdated;
    }
  }

  String get orderSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderSaved;
      case 'Marathi':
        return MarathiLocalization.orderSaved;
      default:
        return EnglishLocalization.orderSaved;
    }
  }

  String get errorSavingOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorSavingOrder;
      case 'Marathi':
        return MarathiLocalization.errorSavingOrder;
      default:
        return EnglishLocalization.errorSavingOrder;
    }
  }

  String get editOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.editOrder;
      case 'Marathi':
        return MarathiLocalization.editOrder;
      default:
        return EnglishLocalization.editOrder;
    }
  }

  String get newOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.newOrder;
      case 'Marathi':
        return MarathiLocalization.newOrder;
      default:
        return EnglishLocalization.newOrder;
    }
  }

  String get salesOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salesOrder;
      case 'Marathi':
        return MarathiLocalization.salesOrder;
      default:
        return EnglishLocalization.salesOrder;
    }
  }

  String get customerDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerDetails;
      case 'Marathi':
        return MarathiLocalization.customerDetails;
      default:
        return EnglishLocalization.customerDetails;
    }
  }

  String get customerNameRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerNameRequired;
      case 'Marathi':
        return MarathiLocalization.customerNameRequired;
      default:
        return EnglishLocalization.customerNameRequired;
    }
  }

  String get orderDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderDetails;
      case 'Marathi':
        return MarathiLocalization.orderDetails;
      default:
        return EnglishLocalization.orderDetails;
    }
  }

  String get orderName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderName;
      case 'Marathi':
        return MarathiLocalization.orderName;
      default:
        return EnglishLocalization.orderName;
    }
  }

  String get nameIsRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.nameIsRequired;
      case 'Marathi':
        return MarathiLocalization.nameIsRequired;
      default:
        return EnglishLocalization.nameIsRequired;
    }
  }

  String get descriptionOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.descriptionOptional;
      case 'Marathi':
        return MarathiLocalization.descriptionOptional;
      default:
        return EnglishLocalization.descriptionOptional;
    }
  }

  String get locationVenueOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.locationVenueOptional;
      case 'Marathi':
        return MarathiLocalization.locationVenueOptional;
      default:
        return EnglishLocalization.locationVenueOptional;
    }
  }

  String get dateRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dateRequired;
      case 'Marathi':
        return MarathiLocalization.dateRequired;
      default:
        return EnglishLocalization.dateRequired;
    }
  }

  String get timeRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.timeRequired;
      case 'Marathi':
        return MarathiLocalization.timeRequired;
      default:
        return EnglishLocalization.timeRequired;
    }
  }

  String get subEvents {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subEvents;
      case 'Marathi':
        return MarathiLocalization.subEvents;
      default:
        return EnglishLocalization.subEvents;
    }
  }

  String get noSubEventsAdded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSubEventsAdded;
      case 'Marathi':
        return MarathiLocalization.noSubEventsAdded;
      default:
        return EnglishLocalization.noSubEventsAdded;
    }
  }

  String get scheduleToggleHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scheduleToggleHint;
      case 'Marathi':
        return MarathiLocalization.scheduleToggleHint;
      default:
        return EnglishLocalization.scheduleToggleHint;
    }
  }

  String get tapToAddSubEvents {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapToAddSubEvents;
      case 'Marathi':
        return MarathiLocalization.tapToAddSubEvents;
      default:
        return EnglishLocalization.tapToAddSubEvents;
    }
  }

  String get manageYourEventsAndOrders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.manageYourEventsAndOrders;
      case 'Marathi':
        return MarathiLocalization.manageYourEventsAndOrders;
      default:
        return EnglishLocalization.manageYourEventsAndOrders;
    }
  }

  String get searchEventsOrOrders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.searchEventsOrOrders;
      case 'Marathi':
        return MarathiLocalization.searchEventsOrOrders;
      default:
        return EnglishLocalization.searchEventsOrOrders;
    }
  }

  String get ordersCount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.ordersCount;
      case 'Marathi':
        return MarathiLocalization.ordersCount;
      default:
        return EnglishLocalization.ordersCount;
    }
  }

  String get clearStatus {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.clearStatus;
      case 'Marathi':
        return MarathiLocalization.clearStatus;
      default:
        return EnglishLocalization.clearStatus;
    }
  }

  String get noOrdersFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noOrdersFound;
      case 'Marathi':
        return MarathiLocalization.noOrdersFound;
      default:
        return EnglishLocalization.noOrdersFound;
    }
  }

  String get tapToCreateFirstOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.tapToCreateFirstOrder;
      case 'Marathi':
        return MarathiLocalization.tapToCreateFirstOrder;
      default:
        return EnglishLocalization.tapToCreateFirstOrder;
    }
  }

  String get errorLoadingOrders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorLoadingOrders;
      case 'Marathi':
        return MarathiLocalization.errorLoadingOrders;
      default:
        return EnglishLocalization.errorLoadingOrders;
    }
  }

  String get pleaseTryAgain {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseTryAgain;
      case 'Marathi':
        return MarathiLocalization.pleaseTryAgain;
      default:
        return EnglishLocalization.pleaseTryAgain;
    }
  }

  String get syncing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.syncing;
      case 'Marathi':
        return MarathiLocalization.syncing;
      default:
        return EnglishLocalization.syncing;
    }
  }
  String get networkLost {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.networkLost;
      case 'Marathi':
        return MarathiLocalization.networkLost;
      default:
        return EnglishLocalization.networkLost;
    }
  }

  String get poorNetwork {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.poorNetwork;
      case 'Marathi':
        return MarathiLocalization.poorNetwork;
      default:
        return EnglishLocalization.poorNetwork;
    }
  }


  String get sales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sales;
      case 'Marathi':
        return MarathiLocalization.sales;
      default:
        return EnglishLocalization.sales;
    }
  }

  String get confirmed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.confirmed;
      case 'Marathi':
        return MarathiLocalization.confirmed;
      default:
        return EnglishLocalization.confirmed;
    }
  }

  String get cancelled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelled;
      case 'Marathi':
        return MarathiLocalization.cancelled;
      default:
        return EnglishLocalization.cancelled;
    }
  }

  String get productsCount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsCount;
      case 'Marathi':
        return MarathiLocalization.productsCount;
      default:
        return EnglishLocalization.productsCount;
    }
  }

  String get addColumn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addColumn;
      case 'Marathi':
        return MarathiLocalization.addColumn;
      default:
        return EnglishLocalization.addColumn;
    }
  }

  String get addCustomFieldsDesc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCustomFieldsDesc;
      case 'Marathi':
        return MarathiLocalization.addCustomFieldsDesc;
      default:
        return EnglishLocalization.addCustomFieldsDesc;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════ Bill History Extended ═══════════════════════════════════════════════════════════════════════════

  String get errorGeneratingPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.errorGeneratingPdf;
      case 'Marathi':
        return MarathiLocalization.errorGeneratingPdf;
      default:
        return EnglishLocalization.errorGeneratingPdf;
    }
  }

  String get noBillDataForReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noBillDataForReport;
      case 'Marathi':
        return MarathiLocalization.noBillDataForReport;
      default:
        return EnglishLocalization.noBillDataForReport;
    }
  }

  String get generatingBillReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generatingBillReport;
      case 'Marathi':
        return MarathiLocalization.generatingBillReport;
      default:
        return EnglishLocalization.generatingBillReport;
    }
  }

  String get failedToGenerateReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToGenerateReport;
      case 'Marathi':
        return MarathiLocalization.failedToGenerateReport;
      default:
        return EnglishLocalization.failedToGenerateReport;
    }
  }

  String get noExpensesToReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noExpensesToReport;
      case 'Marathi':
        return MarathiLocalization.noExpensesToReport;
      default:
        return EnglishLocalization.noExpensesToReport;
    }
  }

  String get generatingExpenseReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generatingExpenseReport;
      case 'Marathi':
        return MarathiLocalization.generatingExpenseReport;
      default:
        return EnglishLocalization.generatingExpenseReport;
    }
  }

  String get returnedBillsOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnedBillsOnly;
      case 'Marathi':
        return MarathiLocalization.returnedBillsOnly;
      default:
        return EnglishLocalization.returnedBillsOnly;
    }
  }

  String get returnsOnly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnsOnly;
      case 'Marathi':
        return MarathiLocalization.returnsOnly;
      default:
        return EnglishLocalization.returnsOnly;
    }
  }

  String get filtered {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.filtered;
      case 'Marathi':
        return MarathiLocalization.filtered;
      default:
        return EnglishLocalization.filtered;
    }
  }

  String get activeFilters {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.activeFilters;
      case 'Marathi':
        return MarathiLocalization.activeFilters;
      default:
        return EnglishLocalization.activeFilters;
    }
  }

  String get reportSettings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportSettings;
      case 'Marathi':
        return MarathiLocalization.reportSettings;
      default:
        return EnglishLocalization.reportSettings;
    }
  }

  String get billReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billReport;
      case 'Marathi':
        return MarathiLocalization.billReport;
      default:
        return EnglishLocalization.billReport;
    }
  }

  String get resetToDefaults {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resetToDefaults;
      case 'Marathi':
        return MarathiLocalization.resetToDefaults;
      default:
        return EnglishLocalization.resetToDefaults;
    }
  }

  String get resetColumnVisibilityConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resetColumnVisibilityConfirm;
      case 'Marathi':
        return MarathiLocalization.resetColumnVisibilityConfirm;
      default:
        return EnglishLocalization.resetColumnVisibilityConfirm;
    }
  }

  String get resetButton {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.resetButton;
      case 'Marathi':
        return MarathiLocalization.resetButton;
      default:
        return EnglishLocalization.resetButton;
    }
  }

  String get settingsResetToDefaults {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.settingsResetToDefaults;
      case 'Marathi':
        return MarathiLocalization.settingsResetToDefaults;
      default:
        return EnglishLocalization.settingsResetToDefaults;
    }
  }

  String get productInformation {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productInformation;
      case 'Marathi':
        return MarathiLocalization.productInformation;
      default:
        return EnglishLocalization.productInformation;
    }
  }

  String get pricingAndAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pricingAndAmount;
      case 'Marathi':
        return MarathiLocalization.pricingAndAmount;
      default:
        return EnglishLocalization.pricingAndAmount;
    }
  }

  String get productCustomFields {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productCustomFields;
      case 'Marathi':
        return MarathiLocalization.productCustomFields;
      default:
        return EnglishLocalization.productCustomFields;
    }
  }

  String get productCustomFieldsHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productCustomFieldsHint;
      case 'Marathi':
        return MarathiLocalization.productCustomFieldsHint;
      default:
        return EnglishLocalization.productCustomFieldsHint;
    }
  }

  String get customColumns {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customColumns;
      case 'Marathi':
        return MarathiLocalization.customColumns;
      default:
        return EnglishLocalization.customColumns;
    }
  }

  String get noCustomColumnsInBillReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noCustomColumnsInBillReport;
      case 'Marathi':
        return MarathiLocalization.noCustomColumnsInBillReport;
      default:
        return EnglishLocalization.noCustomColumnsInBillReport;
    }
  }

  String get customColumnBillReportDesc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customColumnBillReportDesc;
      case 'Marathi':
        return MarathiLocalization.customColumnBillReportDesc;
      default:
        return EnglishLocalization.customColumnBillReportDesc;
    }
  }

  String get columnsVisible {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.columnsVisible;
      case 'Marathi':
        return MarathiLocalization.columnsVisible;
      default:
        return EnglishLocalization.columnsVisible;
    }
  }

  String get toggleColumnsDescription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.toggleColumnsDescription;
      case 'Marathi':
        return MarathiLocalization.toggleColumnsDescription;
      default:
        return EnglishLocalization.toggleColumnsDescription;
    }
  }

  String get proTip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.proTip;
      case 'Marathi':
        return MarathiLocalization.proTip;
      default:
        return EnglishLocalization.proTip;
    }
  }

  String get columnSelectionTip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.columnSelectionTip;
      case 'Marathi':
        return MarathiLocalization.columnSelectionTip;
      default:
        return EnglishLocalization.columnSelectionTip;
    }
  }

  String get billPrintMaxColumnsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billPrintMaxColumnsTitle;
      case 'Marathi':
        return MarathiLocalization.billPrintMaxColumnsTitle;
      default:
        return EnglishLocalization.billPrintMaxColumnsTitle;
    }
  }

  String get billPrintMaxColumnsMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billPrintMaxColumnsMessage;
      case 'Marathi':
        return MarathiLocalization.billPrintMaxColumnsMessage;
      default:
        return EnglishLocalization.billPrintMaxColumnsMessage;
    }
  }

  String get billPrintDragHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billPrintDragHint;
      case 'Marathi':
        return MarathiLocalization.billPrintDragHint;
      default:
        return EnglishLocalization.billPrintDragHint;
    }
  }

  String get billPrintRequiredColumn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.billPrintRequiredColumn;
      case 'Marathi':
        return MarathiLocalization.billPrintRequiredColumn;
      default:
        return EnglishLocalization.billPrintRequiredColumn;
    }
  }

  String get qtyLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.qtyLabel;
      case 'Marathi':
        return MarathiLocalization.qtyLabel;
      default:
        return EnglishLocalization.qtyLabel;
    }
  }

  String get walkInCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.walkInCustomer;
      case 'Marathi':
        return MarathiLocalization.walkInCustomer;
      default:
        return EnglishLocalization.walkInCustomer;
    }
  }

  String get returnedCount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnedCount;
      case 'Marathi':
        return MarathiLocalization.returnedCount;
      default:
        return EnglishLocalization.returnedCount;
    }
  }

  String get previewBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.previewBill;
      case 'Marathi':
        return MarathiLocalization.previewBill;
      default:
        return EnglishLocalization.previewBill;
    }
  }

  String get generatingLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generatingLabel;
      case 'Marathi':
        return MarathiLocalization.generatingLabel;
      default:
        return EnglishLocalization.generatingLabel;
    }
  }

  String get selectLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.selectLabel;
      case 'Marathi':
        return MarathiLocalization.selectLabel;
      default:
        return EnglishLocalization.selectLabel;
    }
  }

  String get cannotReturnMoreThanSold {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cannotReturnMoreThanSold;
      case 'Marathi':
        return MarathiLocalization.cannotReturnMoreThanSold;
      default:
        return EnglishLocalization.cannotReturnMoreThanSold;
    }
  }

  String get refundAmountLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.refundAmountLabel;
      case 'Marathi':
        return MarathiLocalization.refundAmountLabel;
      default:
        return EnglishLocalization.refundAmountLabel;
    }
  }

  String get printSharePrompt {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.printSharePrompt;
      case 'Marathi':
        return MarathiLocalization.printSharePrompt;
      default:
        return EnglishLocalization.printSharePrompt;
    }
  }

  String get returnQtyLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnQtyLabel;
      case 'Marathi':
        return MarathiLocalization.returnQtyLabel;
      default:
        return EnglishLocalization.returnQtyLabel;
    }
  }

  String get allReturnLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allReturnLabel;
      case 'Marathi':
        return MarathiLocalization.allReturnLabel;
      default:
        return EnglishLocalization.allReturnLabel;
    }
  }

  String get shareErrorLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shareErrorLabel;
      case 'Marathi':
        return MarathiLocalization.shareErrorLabel;
      default:
        return EnglishLocalization.shareErrorLabel;
    }
  }

  String get subtotalColonLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subtotalColonLabel;
      case 'Marathi':
        return MarathiLocalization.subtotalColonLabel;
      default:
        return EnglishLocalization.subtotalColonLabel;
    }
  }

  String get finalAmountColonLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.finalAmountColonLabel;
      case 'Marathi':
        return MarathiLocalization.finalAmountColonLabel;
      default:
        return EnglishLocalization.finalAmountColonLabel;
    }
  }

  String get discountPercentLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.discountPercentLabel;
      case 'Marathi':
        return MarathiLocalization.discountPercentLabel;
      default:
        return EnglishLocalization.discountPercentLabel;
    }
  }

  String get customerPendingReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerPendingReport;
      case 'Marathi':
        return MarathiLocalization.customerPendingReport;
      default:
        return EnglishLocalization.customerPendingReport;
    }
  }

  String get customerReportFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportFailed;
      case 'Marathi':
        return MarathiLocalization.customerReportFailed;
      default:
        return EnglishLocalization.customerReportFailed;
    }
  }

  String get whatsAppNotInstalled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.whatsAppNotInstalled;
      case 'Marathi':
        return MarathiLocalization.whatsAppNotInstalled;
      default:
        return EnglishLocalization.whatsAppNotInstalled;
    }
  }

  String get customerReportAttachHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportAttachHint;
      case 'Marathi':
        return MarathiLocalization.customerReportAttachHint;
      default:
        return EnglishLocalization.customerReportAttachHint;
    }
  }

  String customerPendingWhatsAppMessage(
    String name,
    String shop,
    String amount,
    String date,
  ) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerPendingWhatsAppMessage(
          name,
          shop,
          amount,
          date,
        );
      case 'Marathi':
        return MarathiLocalization.customerPendingWhatsAppMessage(
          name,
          shop,
          amount,
          date,
        );
      default:
        return EnglishLocalization.customerPendingWhatsAppMessage(
          name,
          shop,
          amount,
          date,
        );
    }
  }

  String get customerReportSendPdfTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendPdfTitle;
      case 'Marathi':
        return MarathiLocalization.customerReportSendPdfTitle;
      default:
        return EnglishLocalization.customerReportSendPdfTitle;
    }
  }

  String get customerReportSendPdfBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendPdfBody;
      case 'Marathi':
        return MarathiLocalization.customerReportSendPdfBody;
      default:
        return EnglishLocalization.customerReportSendPdfBody;
    }
  }

  String get customerReportSendPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendPdf;
      case 'Marathi':
        return MarathiLocalization.customerReportSendPdf;
      default:
        return EnglishLocalization.customerReportSendPdf;
    }
  }

  String get customerReportSendMessageTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendMessageTitle;
      case 'Marathi':
        return MarathiLocalization.customerReportSendMessageTitle;
      default:
        return EnglishLocalization.customerReportSendMessageTitle;
    }
  }
  String get customerReportSendMessageBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendMessageBody;
      case 'Marathi':
        return MarathiLocalization.customerReportSendMessageBody;
      default:
        return EnglishLocalization.customerReportSendMessageBody;
    }
  }
  String get customerReportSendMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendMessage;
      case 'Marathi':
        return MarathiLocalization.customerReportSendMessage;
      default:
        return EnglishLocalization.customerReportSendMessage;
    }
  }

  String get customerBirthDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerBirthDate;
      case 'Marathi':
        return MarathiLocalization.customerBirthDate;
      default:
        return EnglishLocalization.customerBirthDate;
    }
  }

  String get birthDateSelectYear {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateSelectYear;
      case 'Marathi':
        return MarathiLocalization.birthDateSelectYear;
      default:
        return EnglishLocalization.birthDateSelectYear;
    }
  }

  String get birthDateSelectMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateSelectMonth;
      case 'Marathi':
        return MarathiLocalization.birthDateSelectMonth;
      default:
        return EnglishLocalization.birthDateSelectMonth;
    }
  }

  String get birthDateSelectDay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateSelectDay;
      case 'Marathi':
        return MarathiLocalization.birthDateSelectDay;
      default:
        return EnglishLocalization.birthDateSelectDay;
    }
  }

  String get birthDateYearStep {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateYearStep;
      case 'Marathi':
        return MarathiLocalization.birthDateYearStep;
      default:
        return EnglishLocalization.birthDateYearStep;
    }
  }

  String get birthDateMonthStep {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateMonthStep;
      case 'Marathi':
        return MarathiLocalization.birthDateMonthStep;
      default:
        return EnglishLocalization.birthDateMonthStep;
    }
  }

  String get birthDateDayStep {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateDayStep;
      case 'Marathi':
        return MarathiLocalization.birthDateDayStep;
      default:
        return EnglishLocalization.birthDateDayStep;
    }
  }

  List<String> get birthDateMonthNames {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateMonthNames;
      case 'Marathi':
        return MarathiLocalization.birthDateMonthNames;
      default:
        return EnglishLocalization.birthDateMonthNames;
    }
  }

  List<String> get birthDateWeekdayShortNames {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.birthDateWeekdayShortNames;
      case 'Marathi':
        return MarathiLocalization.birthDateWeekdayShortNames;
      default:
        return EnglishLocalization.birthDateWeekdayShortNames;
    }
  }

  String get customerInvalidEmail {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerInvalidEmail;
      case 'Marathi':
        return MarathiLocalization.customerInvalidEmail;
      default:
        return EnglishLocalization.customerInvalidEmail;
    }
  }

  String get customerBasicDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerBasicDetails;
      case 'Marathi':
        return MarathiLocalization.customerBasicDetails;
      default:
        return EnglishLocalization.customerBasicDetails;
    }
  }

  String get customerContactDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerContactDetails;
      case 'Marathi':
        return MarathiLocalization.customerContactDetails;
      default:
        return EnglishLocalization.customerContactDetails;
    }
  }

  String get customerBirthdayToday {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerBirthdayToday;
      case 'Marathi':
        return MarathiLocalization.customerBirthdayToday;
      default:
        return EnglishLocalization.customerBirthdayToday;
    }
  }

  String get agencyName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.agencyName;
      case 'Marathi':
        return MarathiLocalization.agencyName;
      default:
        return EnglishLocalization.agencyName;
    }
  }

  String get enterAgencyName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterAgencyName;
      case 'Marathi':
        return MarathiLocalization.enterAgencyName;
      default:
        return EnglishLocalization.enterAgencyName;
    }
  }

  String get supplierPerson {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierPerson;
      case 'Marathi':
        return MarathiLocalization.supplierPerson;
      default:
        return EnglishLocalization.supplierPerson;
    }
  }

  String get enterSupplierPerson {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterSupplierPerson;
      case 'Marathi':
        return MarathiLocalization.enterSupplierPerson;
      default:
        return EnglishLocalization.enterSupplierPerson;
    }
  }

  String get contactPerson {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.contactPerson;
      case 'Marathi':
        return MarathiLocalization.contactPerson;
      default:
        return EnglishLocalization.contactPerson;
    }
  }

  String get invalidEmailAddress {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.invalidEmailAddress;
      case 'Marathi':
        return MarathiLocalization.invalidEmailAddress;
      default:
        return EnglishLocalization.invalidEmailAddress;
    }
  }

  String get invalidGstNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.invalidGstNumber;
      case 'Marathi':
        return MarathiLocalization.invalidGstNumber;
      default:
        return EnglishLocalization.invalidGstNumber;
    }
  }

  String get sectionBasicDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sectionBasicDetails;
      case 'Marathi':
        return MarathiLocalization.sectionBasicDetails;
      default:
        return EnglishLocalization.sectionBasicDetails;
    }
  }

  String get sectionContactDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sectionContactDetails;
      case 'Marathi':
        return MarathiLocalization.sectionContactDetails;
      default:
        return EnglishLocalization.sectionContactDetails;
    }
  }

  String get sectionBusinessDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sectionBusinessDetails;
      case 'Marathi':
        return MarathiLocalization.sectionBusinessDetails;
      default:
        return EnglishLocalization.sectionBusinessDetails;
    }
  }

  String get sectionStockAndUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sectionStockAndUnit;
      case 'Marathi':
        return MarathiLocalization.sectionStockAndUnit;
      default:
        return EnglishLocalization.sectionStockAndUnit;
    }
  }

  String get sectionTaxDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sectionTaxDetails;
      case 'Marathi':
        return MarathiLocalization.sectionTaxDetails;
      default:
        return EnglishLocalization.sectionTaxDetails;
    }
  }

  String get minStockLevelHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.minStockLevelHint;
      case 'Marathi':
        return MarathiLocalization.minStockLevelHint;
      default:
        return EnglishLocalization.minStockLevelHint;
    }
  }

  String get customerReportOpeningMessage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportOpeningMessage;
      case 'Marathi':
        return MarathiLocalization.customerReportOpeningMessage;
      default:
        return EnglishLocalization.customerReportOpeningMessage;
    }
  }

  String get customerReportOpeningPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportOpeningPdf;
      case 'Marathi':
        return MarathiLocalization.customerReportOpeningPdf;
      default:
        return EnglishLocalization.customerReportOpeningPdf;
    }
  }

  String get customerReportSendPdfHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.customerReportSendPdfHint;
      case 'Marathi':
        return MarathiLocalization.customerReportSendPdfHint;
      default:
        return EnglishLocalization.customerReportSendPdfHint;
    }
  }

  String get dashEventsBooked {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashEventsBooked;
      case 'Marathi':
        return MarathiLocalization.dashEventsBooked;
      default:
        return EnglishLocalization.dashEventsBooked;
    }
  }

  String get dashEventsAdvance {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashEventsAdvance;
      case 'Marathi':
        return MarathiLocalization.dashEventsAdvance;
      default:
        return EnglishLocalization.dashEventsAdvance;
    }
  }

  String get dashEventsDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashEventsDue;
      case 'Marathi':
        return MarathiLocalization.dashEventsDue;
      default:
        return EnglishLocalization.dashEventsDue;
    }
  }

  String get dashEventsBookings {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashEventsBookings;
      case 'Marathi':
        return MarathiLocalization.dashEventsBookings;
      default:
        return EnglishLocalization.dashEventsBookings;
    }
  }

  String get dashExpenses {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashExpenses;
      case 'Marathi':
        return MarathiLocalization.dashExpenses;
      default:
        return EnglishLocalization.dashExpenses;
    }
  }

  String get dashProfitAfterExpenses {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashProfitAfterExpenses;
      case 'Marathi':
        return MarathiLocalization.dashProfitAfterExpenses;
      default:
        return EnglishLocalization.dashProfitAfterExpenses;
    }
  }

  String get dashExpenseEntries {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.dashExpenseEntries;
      case 'Marathi':
        return MarathiLocalization.dashExpenseEntries;
      default:
        return EnglishLocalization.dashExpenseEntries;
    }
  }

  String get expPaidVia {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expPaidVia;
      case 'Marathi':
        return MarathiLocalization.expPaidVia;
      default:
        return EnglishLocalization.expPaidVia;
    }
  }

  String get expAmountLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expAmountLabel;
      case 'Marathi':
        return MarathiLocalization.expAmountLabel;
      default:
        return EnglishLocalization.expAmountLabel;
    }
  }

  String get expPaidToOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expPaidToOptional;
      case 'Marathi':
        return MarathiLocalization.expPaidToOptional;
      default:
        return EnglishLocalization.expPaidToOptional;
    }
  }

  String get expRecentPayees {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expRecentPayees;
      case 'Marathi':
        return MarathiLocalization.expRecentPayees;
      default:
        return EnglishLocalization.expRecentPayees;
    }
  }

  String get expQuickPick {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expQuickPick;
      case 'Marathi':
        return MarathiLocalization.expQuickPick;
      default:
        return EnglishLocalization.expQuickPick;
    }
  }

  String get expMoreDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expMoreDetails;
      case 'Marathi':
        return MarathiLocalization.expMoreDetails;
      default:
        return EnglishLocalization.expMoreDetails;
    }
  }

  String get expReceiptNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expReceiptNumber;
      case 'Marathi':
        return MarathiLocalization.expReceiptNumber;
      default:
        return EnglishLocalization.expReceiptNumber;
    }
  }

  String get expNotesLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expNotesLabel;
      case 'Marathi':
        return MarathiLocalization.expNotesLabel;
      default:
        return EnglishLocalization.expNotesLabel;
    }
  }

  String get expEditAction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expEditAction;
      case 'Marathi':
        return MarathiLocalization.expEditAction;
      default:
        return EnglishLocalization.expEditAction;
    }
  }

  String get expDeleteAction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expDeleteAction;
      case 'Marathi':
        return MarathiLocalization.expDeleteAction;
      default:
        return EnglishLocalization.expDeleteAction;
    }
  }

  String get expPaidHow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expPaidHow;
      case 'Marathi':
        return MarathiLocalization.expPaidHow;
      default:
        return EnglishLocalization.expPaidHow;
    }
  }

  String get expTitleHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expTitleHint;
      case 'Marathi':
        return MarathiLocalization.expTitleHint;
      default:
        return EnglishLocalization.expTitleHint;
    }
  }

  String get expYesterday {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expYesterday;
      case 'Marathi':
        return MarathiLocalization.expYesterday;
      default:
        return EnglishLocalization.expYesterday;
    }
  }

  String get cancelOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrder;
      case 'Marathi':
        return MarathiLocalization.cancelOrder;
      default:
        return EnglishLocalization.cancelOrder;
    }
  }

  String get cancelOrderTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrderTitle;
      case 'Marathi':
        return MarathiLocalization.cancelOrderTitle;
      default:
        return EnglishLocalization.cancelOrderTitle;
    }
  }

  String get cancelOrderReasonLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrderReasonLabel;
      case 'Marathi':
        return MarathiLocalization.cancelOrderReasonLabel;
      default:
        return EnglishLocalization.cancelOrderReasonLabel;
    }
  }

  String get cancelOrderReasonHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrderReasonHint;
      case 'Marathi':
        return MarathiLocalization.cancelOrderReasonHint;
      default:
        return EnglishLocalization.cancelOrderReasonHint;
    }
  }

  String get cancelOrderReasonRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrderReasonRequired;
      case 'Marathi':
        return MarathiLocalization.cancelOrderReasonRequired;
      default:
        return EnglishLocalization.cancelOrderReasonRequired;
    }
  }

  String get cancelOrderConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancelOrderConfirm;
      case 'Marathi':
        return MarathiLocalization.cancelOrderConfirm;
      default:
        return EnglishLocalization.cancelOrderConfirm;
    }
  }

  String get returnAdvanceToCustomer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnAdvanceToCustomer;
      case 'Marathi':
        return MarathiLocalization.returnAdvanceToCustomer;
      default:
        return EnglishLocalization.returnAdvanceToCustomer;
    }
  }

  String get returnAdvanceHelp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.returnAdvanceHelp;
      case 'Marathi':
        return MarathiLocalization.returnAdvanceHelp;
      default:
        return EnglishLocalization.returnAdvanceHelp;
    }
  }

  String get orderCancelled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderCancelled;
      case 'Marathi':
        return MarathiLocalization.orderCancelled;
      default:
        return EnglishLocalization.orderCancelled;
    }
  }

  String get orderCancelledWithRefund {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderCancelledWithRefund;
      case 'Marathi':
        return MarathiLocalization.orderCancelledWithRefund;
      default:
        return EnglishLocalization.orderCancelledWithRefund;
    }
  }

  String get failedToCancelOrder {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.failedToCancelOrder;
      case 'Marathi':
        return MarathiLocalization.failedToCancelOrder;
      default:
        return EnglishLocalization.failedToCancelOrder;
    }
  }

  String get cancellationReasonLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cancellationReasonLabel;
      case 'Marathi':
        return MarathiLocalization.cancellationReasonLabel;
      default:
        return EnglishLocalization.cancellationReasonLabel;
    }
  }

  String get otherServiceCharges {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.otherServiceCharges;
      case 'Marathi':
        return MarathiLocalization.otherServiceCharges;
      default:
        return EnglishLocalization.otherServiceCharges;
    }
  }

  String get optionalServiceChargesHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.optionalServiceChargesHint;
      case 'Marathi':
        return MarathiLocalization.optionalServiceChargesHint;
      default:
        return EnglishLocalization.optionalServiceChargesHint;
    }
  }

  String get servicesTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.servicesTotal;
      case 'Marathi':
        return MarathiLocalization.servicesTotal;
      default:
        return EnglishLocalization.servicesTotal;
    }
  }

  String get remove {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.remove;
      case 'Marathi':
        return MarathiLocalization.remove;
      default:
        return EnglishLocalization.remove;
    }
  }

  String get addServiceCharge {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addServiceCharge;
      case 'Marathi':
        return MarathiLocalization.addServiceCharge;
      default:
        return EnglishLocalization.addServiceCharge;
    }
  }

  String get addServiceChargeSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addServiceChargeSubtitle;
      case 'Marathi':
        return MarathiLocalization.addServiceChargeSubtitle;
      default:
        return EnglishLocalization.addServiceChargeSubtitle;
    }
  }

  String get addServiceChargeHelp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addServiceChargeHelp;
      case 'Marathi':
        return MarathiLocalization.addServiceChargeHelp;
      default:
        return EnglishLocalization.addServiceChargeHelp;
    }
  }

  String get serviceDescription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.serviceDescription;
      case 'Marathi':
        return MarathiLocalization.serviceDescription;
      default:
        return EnglishLocalization.serviceDescription;
    }
  }

  String get serviceDescriptionHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.serviceDescriptionHint;
      case 'Marathi':
        return MarathiLocalization.serviceDescriptionHint;
      default:
        return EnglishLocalization.serviceDescriptionHint;
    }
  }

  String get serviceChargesAmountLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.serviceChargesAmountLabel;
      case 'Marathi':
        return MarathiLocalization.serviceChargesAmountLabel;
      default:
        return EnglishLocalization.serviceChargesAmountLabel;
    }
  }

  String get enterServiceDescription {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterServiceDescription;
      case 'Marathi':
        return MarathiLocalization.enterServiceDescription;
      default:
        return EnglishLocalization.enterServiceDescription;
    }
  }

  String get collapseOverview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.collapseOverview;
      case 'Marathi':
        return MarathiLocalization.collapseOverview;
      default:
        return EnglishLocalization.collapseOverview;
    }
  }

  String get expandOverview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expandOverview;
      case 'Marathi':
        return MarathiLocalization.expandOverview;
      default:
        return EnglishLocalization.expandOverview;
    }
  }

  String get includingGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includingGst;
      case 'Marathi':
        return MarathiLocalization.includingGst;
      default:
        return EnglishLocalization.includingGst;
    }
  }

  String get excludingGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludingGst;
      case 'Marathi':
        return MarathiLocalization.excludingGst;
      default:
        return EnglishLocalization.excludingGst;
    }
  }

  String get shopDefault {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopDefault;
      case 'Marathi':
        return MarathiLocalization.shopDefault;
      default:
        return EnglishLocalization.shopDefault;
    }
  }

  String get purchaseGstMode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseGstMode;
      case 'Marathi':
        return MarathiLocalization.purchaseGstMode;
      default:
        return EnglishLocalization.purchaseGstMode;
    }
  }

  String get saleGstMode {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.saleGstMode;
      case 'Marathi':
        return MarathiLocalization.saleGstMode;
      default:
        return EnglishLocalization.saleGstMode;
    }
  }

  String get purchaseGstSettingsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseGstSettingsTitle;
      case 'Marathi':
        return MarathiLocalization.purchaseGstSettingsTitle;
      default:
        return EnglishLocalization.purchaseGstSettingsTitle;
    }
  }

  String get purchaseGstSettingsSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseGstSettingsSubtitle;
      case 'Marathi':
        return MarathiLocalization.purchaseGstSettingsSubtitle;
      default:
        return EnglishLocalization.purchaseGstSettingsSubtitle;
    }
  }

  String get includingGstPurchaseHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.includingGstPurchaseHint;
      case 'Marathi':
        return MarathiLocalization.includingGstPurchaseHint;
      default:
        return EnglishLocalization.includingGstPurchaseHint;
    }
  }

  String get excludingGstPurchaseHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludingGstPurchaseHint;
      case 'Marathi':
        return MarathiLocalization.excludingGstPurchaseHint;
      default:
        return EnglishLocalization.excludingGstPurchaseHint;
    }
  }

  String get excludeGstToggle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludeGstToggle;
      case 'Marathi':
        return MarathiLocalization.excludeGstToggle;
      default:
        return EnglishLocalization.excludeGstToggle;
    }
  }

  String get excludeGstToggleHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.excludeGstToggleHint;
      case 'Marathi':
        return MarathiLocalization.excludeGstToggleHint;
      default:
        return EnglishLocalization.excludeGstToggleHint;
    }
  }

  String get packSalePricesEnterHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packSalePricesEnterHint;
      case 'Marathi':
        return MarathiLocalization.packSalePricesEnterHint;
      default:
        return EnglishLocalization.packSalePricesEnterHint;
    }
  }

  String packBasePurchaseAutoHint({
    required String packLabel,
    required String unitLabel,
    required int unitsPerPack,
    required double packCost,
    required double unitCost,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packBasePurchaseAutoHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      case 'Marathi':
        return MarathiLocalization.packBasePurchaseAutoHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      default:
        return EnglishLocalization.packBasePurchaseAutoHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
    }
  }

  String get useExclusiveCogsForInclusive {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useExclusiveCogsForInclusive;
      case 'Marathi':
        return MarathiLocalization.useExclusiveCogsForInclusive;
      default:
        return EnglishLocalization.useExclusiveCogsForInclusive;
    }
  }

  String get useExclusiveCogsForInclusiveHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.useExclusiveCogsForInclusiveHint;
      case 'Marathi':
        return MarathiLocalization.useExclusiveCogsForInclusiveHint;
      default:
        return EnglishLocalization.useExclusiveCogsForInclusiveHint;
    }
  }

  String get autoApplyGstTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.autoApplyGstTitle;
      case 'Marathi':
        return MarathiLocalization.autoApplyGstTitle;
      default:
        return EnglishLocalization.autoApplyGstTitle;
    }
  }

  String get autoApplyGstHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.autoApplyGstHint;
      case 'Marathi':
        return MarathiLocalization.autoApplyGstHint;
      default:
        return EnglishLocalization.autoApplyGstHint;
    }
  }

  String get defaultGstRateTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultGstRateTitle;
      case 'Marathi':
        return MarathiLocalization.defaultGstRateTitle;
      default:
        return EnglishLocalization.defaultGstRateTitle;
    }
  }

  String get defaultGstRateHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultGstRateHint;
      case 'Marathi':
        return MarathiLocalization.defaultGstRateHint;
      default:
        return EnglishLocalization.defaultGstRateHint;
    }
  }

  String get lineGstToggle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lineGstToggle;
      case 'Marathi':
        return MarathiLocalization.lineGstToggle;
      default:
        return EnglishLocalization.lineGstToggle;
    }
  }

  String get lineGstOnHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lineGstOnHint;
      case 'Marathi':
        return MarathiLocalization.lineGstOnHint;
      default:
        return EnglishLocalization.lineGstOnHint;
    }
  }

  String get lineGstOffHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lineGstOffHint;
      case 'Marathi':
        return MarathiLocalization.lineGstOffHint;
      default:
        return EnglishLocalization.lineGstOffHint;
    }
  }

  String get gstModuleTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstModuleTitle;
      case 'Marathi':
        return MarathiLocalization.gstModuleTitle;
      default:
        return EnglishLocalization.gstModuleTitle;
    }
  }

  String get gstModuleSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstModuleSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstModuleSubtitle;
      default:
        return EnglishLocalization.gstModuleSubtitle;
    }
  }

  String get gstTabSummary {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTabSummary;
      case 'Marathi':
        return MarathiLocalization.gstTabSummary;
      default:
        return EnglishLocalization.gstTabSummary;
    }
  }

  String get gstTabSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTabSales;
      case 'Marathi':
        return MarathiLocalization.gstTabSales;
      default:
        return EnglishLocalization.gstTabSales;
    }
  }

  String get gstTabPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTabPurchases;
      case 'Marathi':
        return MarathiLocalization.gstTabPurchases;
      default:
        return EnglishLocalization.gstTabPurchases;
    }
  }

  String get gstTabHsn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTabHsn;
      case 'Marathi':
        return MarathiLocalization.gstTabHsn;
      default:
        return EnglishLocalization.gstTabHsn;
    }
  }

  String get gstOutputTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOutputTax;
      case 'Marathi':
        return MarathiLocalization.gstOutputTax;
      default:
        return EnglishLocalization.gstOutputTax;
    }
  }

  String get gstInputItc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstInputItc;
      case 'Marathi':
        return MarathiLocalization.gstInputItc;
      default:
        return EnglishLocalization.gstInputItc;
    }
  }

  String get gstNetPayable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNetPayable;
      case 'Marathi':
        return MarathiLocalization.gstNetPayable;
      default:
        return EnglishLocalization.gstNetPayable;
    }
  }

  String get gstItcCredit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstItcCredit;
      case 'Marathi':
        return MarathiLocalization.gstItcCredit;
      default:
        return EnglishLocalization.gstItcCredit;
    }
  }

  String get gstExportReport {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportReport;
      case 'Marathi':
        return MarathiLocalization.gstExportReport;
      default:
        return EnglishLocalization.gstExportReport;
    }
  }

  String get gstThisMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstThisMonth;
      case 'Marathi':
        return MarathiLocalization.gstThisMonth;
      default:
        return EnglishLocalization.gstThisMonth;
    }
  }

  String get gstLastMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstLastMonth;
      case 'Marathi':
        return MarathiLocalization.gstLastMonth;
      default:
        return EnglishLocalization.gstLastMonth;
    }
  }

  String get gstThisQuarter {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstThisQuarter;
      case 'Marathi':
        return MarathiLocalization.gstThisQuarter;
      default:
        return EnglishLocalization.gstThisQuarter;
    }
  }

  String get gstThisFy {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstThisFy;
      case 'Marathi':
        return MarathiLocalization.gstThisFy;
      default:
        return EnglishLocalization.gstThisFy;
    }
  }

  String get gstAuditChecks {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstAuditChecks;
      case 'Marathi':
        return MarathiLocalization.gstAuditChecks;
      default:
        return EnglishLocalization.gstAuditChecks;
    }
  }

  String get gstAllChecksPassed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstAllChecksPassed;
      case 'Marathi':
        return MarathiLocalization.gstAllChecksPassed;
      default:
        return EnglishLocalization.gstAllChecksPassed;
    }
  }

  String get gstWithGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstWithGst;
      case 'Marathi':
        return MarathiLocalization.gstWithGst;
      default:
        return EnglishLocalization.gstWithGst;
    }
  }

  String get gstWithoutGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstWithoutGst;
      case 'Marathi':
        return MarathiLocalization.gstWithoutGst;
      default:
        return EnglishLocalization.gstWithoutGst;
    }
  }

  String get gstAllBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstAllBills;
      case 'Marathi':
        return MarathiLocalization.gstAllBills;
      default:
        return EnglishLocalization.gstAllBills;
    }
  }

  String get gstTotalSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTotalSales;
      case 'Marathi':
        return MarathiLocalization.gstTotalSales;
      default:
        return EnglishLocalization.gstTotalSales;
    }
  }

  String get gstSalesAndPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSalesAndPurchases;
      case 'Marathi':
        return MarathiLocalization.gstSalesAndPurchases;
      default:
        return EnglishLocalization.gstSalesAndPurchases;
    }
  }

  String get gstCreditUsed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCreditUsed;
      case 'Marathi':
        return MarathiLocalization.gstCreditUsed;
      default:
        return EnglishLocalization.gstCreditUsed;
    }
  }

  String get gstNoGstNoteTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoGstNoteTitle;
      case 'Marathi':
        return MarathiLocalization.gstNoGstNoteTitle;
      default:
        return EnglishLocalization.gstNoGstNoteTitle;
    }
  }

  String get gstNoGstNoteBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoGstNoteBody;
      case 'Marathi':
        return MarathiLocalization.gstNoGstNoteBody;
      default:
        return EnglishLocalization.gstNoGstNoteBody;
    }
  }

  String get gstSeeTheseBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSeeTheseBills;
      case 'Marathi':
        return MarathiLocalization.gstSeeTheseBills;
      default:
        return EnglishLocalization.gstSeeTheseBills;
    }
  }

  String get gstExplainNoGstBills {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExplainNoGstBills;
      case 'Marathi':
        return MarathiLocalization.gstExplainNoGstBills;
      default:
        return EnglishLocalization.gstExplainNoGstBills;
    }
  }

  String get gstFileSalesBy {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstFileSalesBy;
      case 'Marathi':
        return MarathiLocalization.gstFileSalesBy;
      default:
        return EnglishLocalization.gstFileSalesBy;
    }
  }

  String get gstFileCmp08By {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstFileCmp08By;
      case 'Marathi':
        return MarathiLocalization.gstFileCmp08By;
      default:
        return EnglishLocalization.gstFileCmp08By;
    }
  }

  String get gstCompositionTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCompositionTax;
      case 'Marathi':
        return MarathiLocalization.gstCompositionTax;
      default:
        return EnglishLocalization.gstCompositionTax;
    }
  }

  String get gstBusinessCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstBusinessCustomers;
      case 'Marathi':
        return MarathiLocalization.gstBusinessCustomers;
      default:
        return EnglishLocalization.gstBusinessCustomers;
    }
  }

  String get gstOtherCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOtherCustomers;
      case 'Marathi':
        return MarathiLocalization.gstOtherCustomers;
      default:
        return EnglishLocalization.gstOtherCustomers;
    }
  }

  String get gstNoBillsHere {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoBillsHere;
      case 'Marathi':
        return MarathiLocalization.gstNoBillsHere;
      default:
        return EnglishLocalization.gstNoBillsHere;
    }
  }

  String get gstMixedRates {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstMixedRates;
      case 'Marathi':
        return MarathiLocalization.gstMixedRates;
      default:
        return EnglishLocalization.gstMixedRates;
    }
  }

  String get gstNoRecordsInPeriod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoRecordsInPeriod;
      case 'Marathi':
        return MarathiLocalization.gstNoRecordsInPeriod;
      default:
        return EnglishLocalization.gstNoRecordsInPeriod;
    }
  }

  String get gstEmptyPeriodHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstEmptyPeriodHint;
      case 'Marathi':
        return MarathiLocalization.gstEmptyPeriodHint;
      default:
        return EnglishLocalization.gstEmptyPeriodHint;
    }
  }

  String get gstNonGstOnlyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNonGstOnlyHint;
      case 'Marathi':
        return MarathiLocalization.gstNonGstOnlyHint;
      default:
        return EnglishLocalization.gstNonGstOnlyHint;
    }
  }

  String get gstExportNilTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportNilTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportNilTitle;
      default:
        return EnglishLocalization.gstExportNilTitle;
    }
  }

  String get gstExportNilBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportNilBody;
      case 'Marathi':
        return MarathiLocalization.gstExportNilBody;
      default:
        return EnglishLocalization.gstExportNilBody;
    }
  }

  String get gstExportNilConfirm {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportNilConfirm;
      case 'Marathi':
        return MarathiLocalization.gstExportNilConfirm;
      default:
        return EnglishLocalization.gstExportNilConfirm;
    }
  }

  String get gstHowWeGotThis {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstHowWeGotThis;
      case 'Marathi':
        return MarathiLocalization.gstHowWeGotThis;
      default:
        return EnglishLocalization.gstHowWeGotThis;
    }
  }

  String get gstSeeTaxDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSeeTaxDetails;
      case 'Marathi':
        return MarathiLocalization.gstSeeTaxDetails;
      default:
        return EnglishLocalization.gstSeeTaxDetails;
    }
  }

  String get gstFixTheseNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstFixTheseNow;
      case 'Marathi':
        return MarathiLocalization.gstFixTheseNow;
      default:
        return EnglishLocalization.gstFixTheseNow;
    }
  }

  String get gstMustFix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstMustFix;
      case 'Marathi':
        return MarathiLocalization.gstMustFix;
      default:
        return EnglishLocalization.gstMustFix;
    }
  }

  String get gstShouldFix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstShouldFix;
      case 'Marathi':
        return MarathiLocalization.gstShouldFix;
      default:
        return EnglishLocalization.gstShouldFix;
    }
  }

  String get gstProtectsItc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstProtectsItc;
      case 'Marathi':
        return MarathiLocalization.gstProtectsItc;
      default:
        return EnglishLocalization.gstProtectsItc;
    }
  }

  String get gstFilingDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstFilingDue;
      case 'Marathi':
        return MarathiLocalization.gstFilingDue;
      default:
        return EnglishLocalization.gstFilingDue;
    }
  }

  String get gstDaysLeft {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDaysLeft;
      case 'Marathi':
        return MarathiLocalization.gstDaysLeft;
      default:
        return EnglishLocalization.gstDaysLeft;
    }
  }

  String get gstSimpleWords {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSimpleWords;
      case 'Marathi':
        return MarathiLocalization.gstSimpleWords;
      default:
        return EnglishLocalization.gstSimpleWords;
    }
  }

  String get gstCaTerms {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCaTerms;
      case 'Marathi':
        return MarathiLocalization.gstCaTerms;
      default:
        return EnglishLocalization.gstCaTerms;
    }
  }

  String get gstTaxDetailsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTaxDetailsTitle;
      case 'Marathi':
        return MarathiLocalization.gstTaxDetailsTitle;
      default:
        return EnglishLocalization.gstTaxDetailsTitle;
    }
  }

  String get gstFixIssuesTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstFixIssuesTitle;
      case 'Marathi':
        return MarathiLocalization.gstFixIssuesTitle;
      default:
        return EnglishLocalization.gstFixIssuesTitle;
    }
  }

  String get gstDisclaimer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDisclaimer;
      case 'Marathi':
        return MarathiLocalization.gstDisclaimer;
      default:
        return EnglishLocalization.gstDisclaimer;
    }
  }
  String get gstCustom {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCustom;
      case 'Marathi':
        return MarathiLocalization.gstCustom;
      default:
        return EnglishLocalization.gstCustom;
    }
  }
  String get gstSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSales;
      case 'Marathi':
        return MarathiLocalization.gstSales;
      default:
        return EnglishLocalization.gstSales;
    }
  }
  String get gstPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstPurchases;
      case 'Marathi':
        return MarathiLocalization.gstPurchases;
      default:
        return EnglishLocalization.gstPurchases;
    }
  }
  String get gstBillsWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstBillsWord;
      case 'Marathi':
        return MarathiLocalization.gstBillsWord;
      default:
        return EnglishLocalization.gstBillsWord;
    }
  }
  String get gstDueDatesTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDueDatesTitle;
      case 'Marathi':
        return MarathiLocalization.gstDueDatesTitle;
      default:
        return EnglishLocalization.gstDueDatesTitle;
    }
  }

  String get gstDueToday {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDueToday;
      case 'Marathi':
        return MarathiLocalization.gstDueToday;
      default:
        return EnglishLocalization.gstDueToday;
    }
  }
  String get gstOverdueBy {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOverdueBy;
      case 'Marathi':
        return MarathiLocalization.gstOverdueBy;
      default:
        return EnglishLocalization.gstOverdueBy;
    }
  }
  String get gstDaysWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDaysWord;
      case 'Marathi':
        return MarathiLocalization.gstDaysWord;
      default:
        return EnglishLocalization.gstDaysWord;
    }
  }
  String get gstMoreFormats {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstMoreFormats;
      case 'Marathi':
        return MarathiLocalization.gstMoreFormats;
      default:
        return EnglishLocalization.gstMoreFormats;
    }
  }
  String get gstProfitTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstProfitTitle;
      case 'Marathi':
        return MarathiLocalization.gstProfitTitle;
      default:
        return EnglishLocalization.gstProfitTitle;
    }
  }
  String get gstPurchaseCost {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstPurchaseCost;
      case 'Marathi':
        return MarathiLocalization.gstPurchaseCost;
      default:
        return EnglishLocalization.gstPurchaseCost;
    }
  }
  String get gstExpenseCost {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExpenseCost;
      case 'Marathi':
        return MarathiLocalization.gstExpenseCost;
      default:
        return EnglishLocalization.gstExpenseCost;
    }
  }
  String get gstSalaryCost {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSalaryCost;
      case 'Marathi':
        return MarathiLocalization.gstSalaryCost;
      default:
        return EnglishLocalization.gstSalaryCost;
    }
  }
  String get gstNetProfit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNetProfit;
      case 'Marathi':
        return MarathiLocalization.gstNetProfit;
      default:
        return EnglishLocalization.gstNetProfit;
    }
  }
  String get gstNothingToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNothingToPay;
      case 'Marathi':
        return MarathiLocalization.gstNothingToPay;
      default:
        return EnglishLocalization.gstNothingToPay;
    }
  }
  String get gstExplainOweNothing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExplainOweNothing;
      case 'Marathi':
        return MarathiLocalization.gstExplainOweNothing;
      default:
        return EnglishLocalization.gstExplainOweNothing;
    }
  }
  String get gstExplainCovered {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExplainCovered;
      case 'Marathi':
        return MarathiLocalization.gstExplainCovered;
      default:
        return EnglishLocalization.gstExplainCovered;
    }
  }
  String get gstExplainPayCash {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExplainPayCash;
      case 'Marathi':
        return MarathiLocalization.gstExplainPayCash;
      default:
        return EnglishLocalization.gstExplainPayCash;
    }
  }
  String get gstChecksReadyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstChecksReadyHint;
      case 'Marathi':
        return MarathiLocalization.gstChecksReadyHint;
      default:
        return EnglishLocalization.gstChecksReadyHint;
    }
  }
  String get gstItcCarryForwardHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstItcCarryForwardHint;
      case 'Marathi':
        return MarathiLocalization.gstItcCarryForwardHint;
      default:
        return EnglishLocalization.gstItcCarryForwardHint;
    }
  }
  String get gstCentralGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCentralGst;
      case 'Marathi':
        return MarathiLocalization.gstCentralGst;
      default:
        return EnglishLocalization.gstCentralGst;
    }
  }
  String get gstStateGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstStateGst;
      case 'Marathi':
        return MarathiLocalization.gstStateGst;
      default:
        return EnglishLocalization.gstStateGst;
    }
  }
  String get gstOtherStateGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOtherStateGst;
      case 'Marathi':
        return MarathiLocalization.gstOtherStateGst;
      default:
        return EnglishLocalization.gstOtherStateGst;
    }
  }
  String get gstYouCollected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstYouCollected;
      case 'Marathi':
        return MarathiLocalization.gstYouCollected;
      default:
        return EnglishLocalization.gstYouCollected;
    }
  }
  String get gstYouPaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstYouPaid;
      case 'Marathi':
        return MarathiLocalization.gstYouPaid;
      default:
        return EnglishLocalization.gstYouPaid;
    }
  }
  String get gstNetPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNetPay;
      case 'Marathi':
        return MarathiLocalization.gstNetPay;
      default:
        return EnglishLocalization.gstNetPay;
    }
  }
  String get gstByType {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstByType;
      case 'Marathi':
        return MarathiLocalization.gstByType;
      default:
        return EnglishLocalization.gstByType;
    }
  }
  String get gstByTaxHead {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstByTaxHead;
      case 'Marathi':
        return MarathiLocalization.gstByTaxHead;
      default:
        return EnglishLocalization.gstByTaxHead;
    }
  }
  String get gstColType {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstColType;
      case 'Marathi':
        return MarathiLocalization.gstColType;
      default:
        return EnglishLocalization.gstColType;
    }
  }
  String get gstColTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstColTotal;
      case 'Marathi':
        return MarathiLocalization.gstColTotal;
      default:
        return EnglishLocalization.gstColTotal;
    }
  }
  String get gstHowWorkedOut {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstHowWorkedOut;
      case 'Marathi':
        return MarathiLocalization.gstHowWorkedOut;
      default:
        return EnglishLocalization.gstHowWorkedOut;
    }
  }
  String get gstSetOffWorking {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSetOffWorking;
      case 'Marathi':
        return MarathiLocalization.gstSetOffWorking;
      default:
        return EnglishLocalization.gstSetOffWorking;
    }
  }
  String get gstOutputTaxCa {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOutputTaxCa;
      case 'Marathi':
        return MarathiLocalization.gstOutputTaxCa;
      default:
        return EnglishLocalization.gstOutputTaxCa;
    }
  }
  String get gstItcUsedCa {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstItcUsedCa;
      case 'Marathi':
        return MarathiLocalization.gstItcUsedCa;
      default:
        return EnglishLocalization.gstItcUsedCa;
    }
  }
  String get gstCollectedFromCustomers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCollectedFromCustomers;
      case 'Marathi':
        return MarathiLocalization.gstCollectedFromCustomers;
      default:
        return EnglishLocalization.gstCollectedFromCustomers;
    }
  }
  String get gstPaidOnPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstPaidOnPurchases;
      case 'Marathi':
        return MarathiLocalization.gstPaidOnPurchases;
      default:
        return EnglishLocalization.gstPaidOnPurchases;
    }
  }
  String get gstNetPayableCa {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNetPayableCa;
      case 'Marathi':
        return MarathiLocalization.gstNetPayableCa;
      default:
        return EnglishLocalization.gstNetPayableCa;
    }
  }
  String get gstCashToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCashToPay;
      case 'Marathi':
        return MarathiLocalization.gstCashToPay;
      default:
        return EnglishLocalization.gstCashToPay;
    }
  }
  String get gstCarryForwardCa {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCarryForwardCa;
      case 'Marathi':
        return MarathiLocalization.gstCarryForwardCa;
      default:
        return EnglishLocalization.gstCarryForwardCa;
    }
  }
  String get gstSavedNextMonth {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstSavedNextMonth;
      case 'Marathi':
        return MarathiLocalization.gstSavedNextMonth;
      default:
        return EnglishLocalization.gstSavedNextMonth;
    }
  }
  String get gstNoB2b {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoB2b;
      case 'Marathi':
        return MarathiLocalization.gstNoB2b;
      default:
        return EnglishLocalization.gstNoB2b;
    }
  }
  String get gstNoB2cs {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoB2cs;
      case 'Marathi':
        return MarathiLocalization.gstNoB2cs;
      default:
        return EnglishLocalization.gstNoB2cs;
    }
  }
  String get gstNoCreditNotes {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoCreditNotes;
      case 'Marathi':
        return MarathiLocalization.gstNoCreditNotes;
      default:
        return EnglishLocalization.gstNoCreditNotes;
    }
  }
  String get gstNoPurchaseItc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoPurchaseItc;
      case 'Marathi':
        return MarathiLocalization.gstNoPurchaseItc;
      default:
        return EnglishLocalization.gstNoPurchaseItc;
    }
  }
  String get gstNoHsn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstNoHsn;
      case 'Marathi':
        return MarathiLocalization.gstNoHsn;
      default:
        return EnglishLocalization.gstNoHsn;
    }
  }
  String get gstMissing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstMissing;
      case 'Marathi':
        return MarathiLocalization.gstMissing;
      default:
        return EnglishLocalization.gstMissing;
    }
  }
  String get gstTaxWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTaxWord;
      case 'Marathi':
        return MarathiLocalization.gstTaxWord;
      default:
        return EnglishLocalization.gstTaxWord;
    }
  }
  String get gstTaxableWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstTaxableWord;
      case 'Marathi':
        return MarathiLocalization.gstTaxableWord;
      default:
        return EnglishLocalization.gstTaxableWord;
    }
  }
  String get gstItcWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstItcWord;
      case 'Marathi':
        return MarathiLocalization.gstItcWord;
      default:
        return EnglishLocalization.gstItcWord;
    }
  }
  String get gstReturns {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstReturns;
      case 'Marathi':
        return MarathiLocalization.gstReturns;
      default:
        return EnglishLocalization.gstReturns;
    }
  }
  String get gstOpenShopDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOpenShopDetails;
      case 'Marathi':
        return MarathiLocalization.gstOpenShopDetails;
      default:
        return EnglishLocalization.gstOpenShopDetails;
    }
  }
  String get gstOpenProducts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOpenProducts;
      case 'Marathi':
        return MarathiLocalization.gstOpenProducts;
      default:
        return EnglishLocalization.gstOpenProducts;
    }
  }
  String get gstOpenSuppliers {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOpenSuppliers;
      case 'Marathi':
        return MarathiLocalization.gstOpenSuppliers;
      default:
        return EnglishLocalization.gstOpenSuppliers;
    }
  }
  String get gstReviewSales {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstReviewSales;
      case 'Marathi':
        return MarathiLocalization.gstReviewSales;
      default:
        return EnglishLocalization.gstReviewSales;
    }
  }
  String get gstIssuesToReview {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstIssuesToReview;
      case 'Marathi':
        return MarathiLocalization.gstIssuesToReview;
      default:
        return EnglishLocalization.gstIssuesToReview;
    }
  }
  String get gstExportPdfTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportPdfTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportPdfTitle;
      default:
        return EnglishLocalization.gstExportPdfTitle;
    }
  }
  String get gstExportPdfSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportPdfSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstExportPdfSubtitle;
      default:
        return EnglishLocalization.gstExportPdfSubtitle;
    }
  }
  String get gstExportExcelTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportExcelTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportExcelTitle;
      default:
        return EnglishLocalization.gstExportExcelTitle;
    }
  }
  String get gstExportExcelSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportExcelSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstExportExcelSubtitle;
      default:
        return EnglishLocalization.gstExportExcelSubtitle;
    }
  }
  String get gstExportTallyXmlTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportTallyXmlTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportTallyXmlTitle;
      default:
        return EnglishLocalization.gstExportTallyXmlTitle;
    }
  }
  String get gstExportTallyXmlSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportTallyXmlSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstExportTallyXmlSubtitle;
      default:
        return EnglishLocalization.gstExportTallyXmlSubtitle;
    }
  }
  String get gstExportTallyCsvTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportTallyCsvTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportTallyCsvTitle;
      default:
        return EnglishLocalization.gstExportTallyCsvTitle;
    }
  }
  String get gstExportTallyCsvSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportTallyCsvSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstExportTallyCsvSubtitle;
      default:
        return EnglishLocalization.gstExportTallyCsvSubtitle;
    }
  }
  String get gstExportJsonTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportJsonTitle;
      case 'Marathi':
        return MarathiLocalization.gstExportJsonTitle;
      default:
        return EnglishLocalization.gstExportJsonTitle;
    }
  }
  String get gstExportJsonSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportJsonSubtitle;
      case 'Marathi':
        return MarathiLocalization.gstExportJsonSubtitle;
      default:
        return EnglishLocalization.gstExportJsonSubtitle;
    }
  }
  String get gstInvoicesWord {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstInvoicesWord;
      case 'Marathi':
        return MarathiLocalization.gstInvoicesWord;
      default:
        return EnglishLocalization.gstInvoicesWord;
    }
  }
  String get gstQtyShort {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstQtyShort;
      case 'Marathi':
        return MarathiLocalization.gstQtyShort;
      default:
        return EnglishLocalization.gstQtyShort;
    }
  }
  String get gstPosLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstPosLabel;
      case 'Marathi':
        return MarathiLocalization.gstPosLabel;
      default:
        return EnglishLocalization.gstPosLabel;
    }
  }
  String get gstLoadFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstLoadFailed;
      case 'Marathi':
        return MarathiLocalization.gstLoadFailed;
      default:
        return EnglishLocalization.gstLoadFailed;
    }
  }
  String get gstExportFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstExportFailed;
      case 'Marathi':
        return MarathiLocalization.gstExportFailed;
      default:
        return EnglishLocalization.gstExportFailed;
    }
  }
  String get gstDownloaded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstDownloaded;
      case 'Marathi':
        return MarathiLocalization.gstDownloaded;
      default:
        return EnglishLocalization.gstDownloaded;
    }
  }
  String get gstOutputGstr31 {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstOutputGstr31;
      case 'Marathi':
        return MarathiLocalization.gstOutputGstr31;
      default:
        return EnglishLocalization.gstOutputGstr31;
    }
  }
  String get gstEligibleItc4A {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstEligibleItc4A;
      case 'Marathi':
        return MarathiLocalization.gstEligibleItc4A;
      default:
        return EnglishLocalization.gstEligibleItc4A;
    }
  }

  String get claimItc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.claimItc;
      case 'Marathi':
        return MarathiLocalization.claimItc;
      default:
        return EnglishLocalization.claimItc;
    }
  }

  String get claimItcHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.claimItcHint;
      case 'Marathi':
        return MarathiLocalization.claimItcHint;
      default:
        return EnglishLocalization.claimItcHint;
    }
  }

  String get compositionDealer {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.compositionDealer;
      case 'Marathi':
        return MarathiLocalization.compositionDealer;
      default:
        return EnglishLocalization.compositionDealer;
    }
  }

  String get compositionDealerHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.compositionDealerHint;
      case 'Marathi':
        return MarathiLocalization.compositionDealerHint;
      default:
        return EnglishLocalization.compositionDealerHint;
    }
  }

  String get compositionBillingNoGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.compositionBillingNoGst;
      case 'Marathi':
        return MarathiLocalization.compositionBillingNoGst;
      default:
        return EnglishLocalization.compositionBillingNoGst;
    }
  }

  String get expenseApplyGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expenseApplyGst;
      case 'Marathi':
        return MarathiLocalization.expenseApplyGst;
      default:
        return EnglishLocalization.expenseApplyGst;
    }
  }

  String get expenseInterstateGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expenseInterstateGst;
      case 'Marathi':
        return MarathiLocalization.expenseInterstateGst;
      default:
        return EnglishLocalization.expenseInterstateGst;
    }
  }

  String get expenseGstRate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expenseGstRate;
      case 'Marathi':
        return MarathiLocalization.expenseGstRate;
      default:
        return EnglishLocalization.expenseGstRate;
    }
  }

  String get expenseSupplierGstin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expenseSupplierGstin;
      case 'Marathi':
        return MarathiLocalization.expenseSupplierGstin;
      default:
        return EnglishLocalization.expenseSupplierGstin;
    }
  }

  String get salarySlipsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salarySlipsTitle;
      case 'Marathi':
        return MarathiLocalization.salarySlipsTitle;
      default:
        return EnglishLocalization.salarySlipsTitle;
    }
  }

  String get generateSalarySlip {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.generateSalarySlip;
      case 'Marathi':
        return MarathiLocalization.generateSalarySlip;
      default:
        return EnglishLocalization.generateSalarySlip;
    }
  }

  String get salaryPeriod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryPeriod;
      case 'Marathi':
        return MarathiLocalization.salaryPeriod;
      default:
        return EnglishLocalization.salaryPeriod;
    }
  }

  String get changeSalaryPeriod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.changeSalaryPeriod;
      case 'Marathi':
        return MarathiLocalization.changeSalaryPeriod;
      default:
        return EnglishLocalization.changeSalaryPeriod;
    }
  }

  String get salaryPaymentDone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryPaymentDone;
      case 'Marathi':
        return MarathiLocalization.salaryPaymentDone;
      default:
        return EnglishLocalization.salaryPaymentDone;
    }
  }

  String get salaryUnpaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryUnpaid;
      case 'Marathi':
        return MarathiLocalization.salaryUnpaid;
      default:
        return EnglishLocalization.salaryUnpaid;
    }
  }

  String get salaryPayCash {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryPayCash;
      case 'Marathi':
        return MarathiLocalization.salaryPayCash;
      default:
        return EnglishLocalization.salaryPayCash;
    }
  }

  String get salaryPayOnline {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryPayOnline;
      case 'Marathi':
        return MarathiLocalization.salaryPayOnline;
      default:
        return EnglishLocalization.salaryPayOnline;
    }
  }

  String get salaryGrossRequired {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryGrossRequired;
      case 'Marathi':
        return MarathiLocalization.salaryGrossRequired;
      default:
        return EnglishLocalization.salaryGrossRequired;
    }
  }

  String get salarySlipCreated {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salarySlipCreated;
      case 'Marathi':
        return MarathiLocalization.salarySlipCreated;
      default:
        return EnglishLocalization.salarySlipCreated;
    }
  }

  String get noSalarySlipsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSalarySlipsYet;
      case 'Marathi':
        return MarathiLocalization.noSalarySlipsYet;
      default:
        return EnglishLocalization.noSalarySlipsYet;
    }
  }

  String get salaryEmployeePf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryEmployeePf;
      case 'Marathi':
        return MarathiLocalization.salaryEmployeePf;
      default:
        return EnglishLocalization.salaryEmployeePf;
    }
  }

  String get salaryEmployeeEsi {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryEmployeeEsi;
      case 'Marathi':
        return MarathiLocalization.salaryEmployeeEsi;
      default:
        return EnglishLocalization.salaryEmployeeEsi;
    }
  }

  String get salaryTds {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryTds;
      case 'Marathi':
        return MarathiLocalization.salaryTds;
      default:
        return EnglishLocalization.salaryTds;
    }
  }

  String get salaryEmployerPf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryEmployerPf;
      case 'Marathi':
        return MarathiLocalization.salaryEmployerPf;
      default:
        return EnglishLocalization.salaryEmployerPf;
    }
  }

  String get salaryEmployerEsi {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryEmployerEsi;
      case 'Marathi':
        return MarathiLocalization.salaryEmployerEsi;
      default:
        return EnglishLocalization.salaryEmployerEsi;
    }
  }

  String get markSalaryPaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.markSalaryPaid;
      case 'Marathi':
        return MarathiLocalization.markSalaryPaid;
      default:
        return EnglishLocalization.markSalaryPaid;
    }
  }

  String get salaryMarkedPaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salaryMarkedPaid;
      case 'Marathi':
        return MarathiLocalization.salaryMarkedPaid;
      default:
        return EnglishLocalization.salaryMarkedPaid;
    }
  }

  String get gstCompositionNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.gstCompositionNote;
      case 'Marathi':
        return MarathiLocalization.gstCompositionNote;
      default:
        return EnglishLocalization.gstCompositionNote;
    }
  }

  String get reportGenProgressTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenProgressTitle;
      case 'Marathi':
        return MarathiLocalization.reportGenProgressTitle;
      default:
        return EnglishLocalization.reportGenProgressTitle;
    }
  }

  String get reportGenPreparing {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenPreparing;
      case 'Marathi':
        return MarathiLocalization.reportGenPreparing;
      default:
        return EnglishLocalization.reportGenPreparing;
    }
  }

  String get reportGenBuilding {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenBuilding;
      case 'Marathi':
        return MarathiLocalization.reportGenBuilding;
      default:
        return EnglishLocalization.reportGenBuilding;
    }
  }

  String get reportGenSaving {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenSaving;
      case 'Marathi':
        return MarathiLocalization.reportGenSaving;
      default:
        return EnglishLocalization.reportGenSaving;
    }
  }

  String get reportGenOpening {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenOpening;
      case 'Marathi':
        return MarathiLocalization.reportGenOpening;
      default:
        return EnglishLocalization.reportGenOpening;
    }
  }

  String get reportGenAlmostDone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reportGenAlmostDone;
      case 'Marathi':
        return MarathiLocalization.reportGenAlmostDone;
      default:
        return EnglishLocalization.reportGenAlmostDone;
    }
  }


  // Bill PDF labels

  String get pdfBillPropPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPropPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillPropPrefix;
      default:
        return EnglishLocalization.pdfBillPropPrefix;
    }
  }

  String get pdfBillPhPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPhPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillPhPrefix;
      default:
        return EnglishLocalization.pdfBillPhPrefix;
    }
  }

  String get pdfBillGstin {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillGstin;
      case 'Marathi':
        return MarathiLocalization.pdfBillGstin;
      default:
        return EnglishLocalization.pdfBillGstin;
    }
  }

  String get pdfBillGstinColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillGstinColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillGstinColon;
      default:
        return EnglishLocalization.pdfBillGstinColon;
    }
  }

  String get pdfBillDateColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDateColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillDateColon;
      default:
        return EnglishLocalization.pdfBillDateColon;
    }
  }

  String get pdfBillDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDate;
      case 'Marathi':
        return MarathiLocalization.pdfBillDate;
      default:
        return EnglishLocalization.pdfBillDate;
    }
  }

  String get pdfBillTime {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTime;
      case 'Marathi':
        return MarathiLocalization.pdfBillTime;
      default:
        return EnglishLocalization.pdfBillTime;
    }
  }

  String get pdfBillTokenColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTokenColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillTokenColon;
      default:
        return EnglishLocalization.pdfBillTokenColon;
    }
  }

  String get pdfBillTitleColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTitleColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillTitleColon;
      default:
        return EnglishLocalization.pdfBillTitleColon;
    }
  }

  String get pdfBillEventDateColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillEventDateColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillEventDateColon;
      default:
        return EnglishLocalization.pdfBillEventDateColon;
    }
  }

  String get pdfBillEventDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillEventDate;
      case 'Marathi':
        return MarathiLocalization.pdfBillEventDate;
      default:
        return EnglishLocalization.pdfBillEventDate;
    }
  }

  String get pdfBillBillTo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillBillTo;
      case 'Marathi':
        return MarathiLocalization.pdfBillBillTo;
      default:
        return EnglishLocalization.pdfBillBillTo;
    }
  }

  String get pdfBillCash {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillCash;
      case 'Marathi':
        return MarathiLocalization.pdfBillCash;
      default:
        return EnglishLocalization.pdfBillCash;
    }
  }

  String get pdfBillMobileColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillMobileColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillMobileColon;
      default:
        return EnglishLocalization.pdfBillMobileColon;
    }
  }

  String get pdfBillMobilePrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillMobilePrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillMobilePrefix;
      default:
        return EnglishLocalization.pdfBillMobilePrefix;
    }
  }

  String get pdfBillItem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillItem;
      case 'Marathi':
        return MarathiLocalization.pdfBillItem;
      default:
        return EnglishLocalization.pdfBillItem;
    }
  }

  String get pdfBillQty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillQty;
      case 'Marathi':
        return MarathiLocalization.pdfBillQty;
      default:
        return EnglishLocalization.pdfBillQty;
    }
  }

  String get pdfBillRate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillRate;
      case 'Marathi':
        return MarathiLocalization.pdfBillRate;
      default:
        return EnglishLocalization.pdfBillRate;
    }
  }

  String get pdfBillAmt {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAmt;
      case 'Marathi':
        return MarathiLocalization.pdfBillAmt;
      default:
        return EnglishLocalization.pdfBillAmt;
    }
  }

  String get pdfBillSr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillSr;
      case 'Marathi':
        return MarathiLocalization.pdfBillSr;
      default:
        return EnglishLocalization.pdfBillSr;
    }
  }

  String get pdfBillParticulars {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillParticulars;
      case 'Marathi':
        return MarathiLocalization.pdfBillParticulars;
      default:
        return EnglishLocalization.pdfBillParticulars;
    }
  }

  String get pdfBillHsn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillHsn;
      case 'Marathi':
        return MarathiLocalization.pdfBillHsn;
      default:
        return EnglishLocalization.pdfBillHsn;
    }
  }

  String get pdfBillCompany {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillCompany;
      case 'Marathi':
        return MarathiLocalization.pdfBillCompany;
      default:
        return EnglishLocalization.pdfBillCompany;
    }
  }

  String get pdfBillUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillUnit;
      case 'Marathi':
        return MarathiLocalization.pdfBillUnit;
      default:
        return EnglishLocalization.pdfBillUnit;
    }
  }

  String get pdfBillDisc {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDisc;
      case 'Marathi':
        return MarathiLocalization.pdfBillDisc;
      default:
        return EnglishLocalization.pdfBillDisc;
    }
  }

  String get pdfBillTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTax;
      case 'Marathi':
        return MarathiLocalization.pdfBillTax;
      default:
        return EnglishLocalization.pdfBillTax;
    }
  }

  String get pdfBillAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAmount;
      case 'Marathi':
        return MarathiLocalization.pdfBillAmount;
      default:
        return EnglishLocalization.pdfBillAmount;
    }
  }

  String get pdfBillTotalItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTotalItems;
      case 'Marathi':
        return MarathiLocalization.pdfBillTotalItems;
      default:
        return EnglishLocalization.pdfBillTotalItems;
    }
  }

  String get pdfBillQtyLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillQtyLabel;
      case 'Marathi':
        return MarathiLocalization.pdfBillQtyLabel;
      default:
        return EnglishLocalization.pdfBillQtyLabel;
    }
  }

  String get pdfBillReturned {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillReturned;
      case 'Marathi':
        return MarathiLocalization.pdfBillReturned;
      default:
        return EnglishLocalization.pdfBillReturned;
    }
  }

  String get pdfBillSubtotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillSubtotal;
      case 'Marathi':
        return MarathiLocalization.pdfBillSubtotal;
      default:
        return EnglishLocalization.pdfBillSubtotal;
    }
  }

  String get pdfBillSubTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillSubTotal;
      case 'Marathi':
        return MarathiLocalization.pdfBillSubTotal;
      default:
        return EnglishLocalization.pdfBillSubTotal;
    }
  }

  String get pdfBillDiscount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDiscount;
      case 'Marathi':
        return MarathiLocalization.pdfBillDiscount;
      default:
        return EnglishLocalization.pdfBillDiscount;
    }
  }

  String get pdfBillTotalTax {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTotalTax;
      case 'Marathi':
        return MarathiLocalization.pdfBillTotalTax;
      default:
        return EnglishLocalization.pdfBillTotalTax;
    }
  }

  String get pdfBillRoundOff {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillRoundOff;
      case 'Marathi':
        return MarathiLocalization.pdfBillRoundOff;
      default:
        return EnglishLocalization.pdfBillRoundOff;
    }
  }

  String get pdfBillPricesInclusiveGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPricesInclusiveGst;
      case 'Marathi':
        return MarathiLocalization.pdfBillPricesInclusiveGst;
      default:
        return EnglishLocalization.pdfBillPricesInclusiveGst;
    }
  }

  String get pdfBillGrandTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillGrandTotal;
      case 'Marathi':
        return MarathiLocalization.pdfBillGrandTotal;
      default:
        return EnglishLocalization.pdfBillGrandTotal;
    }
  }

  String get pdfBillPaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPaid;
      case 'Marathi':
        return MarathiLocalization.pdfBillPaid;
      default:
        return EnglishLocalization.pdfBillPaid;
    }
  }

  String get pdfBillPaidAmount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPaidAmount;
      case 'Marathi':
        return MarathiLocalization.pdfBillPaidAmount;
      default:
        return EnglishLocalization.pdfBillPaidAmount;
    }
  }

  String get pdfBillBalanceDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillBalanceDue;
      case 'Marathi':
        return MarathiLocalization.pdfBillBalanceDue;
      default:
        return EnglishLocalization.pdfBillBalanceDue;
    }
  }

  String get pdfBillBalanceDueTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillBalanceDueTitle;
      case 'Marathi':
        return MarathiLocalization.pdfBillBalanceDueTitle;
      default:
        return EnglishLocalization.pdfBillBalanceDueTitle;
    }
  }

  String get pdfBillPreviousDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPreviousDue;
      case 'Marathi':
        return MarathiLocalization.pdfBillPreviousDue;
      default:
        return EnglishLocalization.pdfBillPreviousDue;
    }
  }

  String get receiptBill {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptBill;
      case 'Marathi':
        return MarathiLocalization.receiptBill;
      default:
        return EnglishLocalization.receiptBill;
    }
  }

  String get receiptItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptItems;
      case 'Marathi':
        return MarathiLocalization.receiptItems;
      default:
        return EnglishLocalization.receiptItems;
    }
  }

  String get receiptItem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptItem;
      case 'Marathi':
        return MarathiLocalization.receiptItem;
      default:
        return EnglishLocalization.receiptItem;
    }
  }

  String get receiptQty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptQty;
      case 'Marathi':
        return MarathiLocalization.receiptQty;
      default:
        return EnglishLocalization.receiptQty;
    }
  }

  String get receiptRate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptRate;
      case 'Marathi':
        return MarathiLocalization.receiptRate;
      default:
        return EnglishLocalization.receiptRate;
    }
  }

  String get receiptTotal {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptTotal;
      case 'Marathi':
        return MarathiLocalization.receiptTotal;
      default:
        return EnglishLocalization.receiptTotal;
    }
  }

  String get receiptPaid {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptPaid;
      case 'Marathi':
        return MarathiLocalization.receiptPaid;
      default:
        return EnglishLocalization.receiptPaid;
    }
  }

  String get receiptBalanceDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptBalanceDue;
      case 'Marathi':
        return MarathiLocalization.receiptBalanceDue;
      default:
        return EnglishLocalization.receiptBalanceDue;
    }
  }

  String get receiptPreviousDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptPreviousDue;
      case 'Marathi':
        return MarathiLocalization.receiptPreviousDue;
      default:
        return EnglishLocalization.receiptPreviousDue;
    }
  }

  String get receiptTotalDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptTotalDue;
      case 'Marathi':
        return MarathiLocalization.receiptTotalDue;
      default:
        return EnglishLocalization.receiptTotalDue;
    }
  }

  String get receiptTaxable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptTaxable;
      case 'Marathi':
        return MarathiLocalization.receiptTaxable;
      default:
        return EnglishLocalization.receiptTaxable;
    }
  }

  String get receiptPricesIncludeGst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptPricesIncludeGst;
      case 'Marathi':
        return MarathiLocalization.receiptPricesIncludeGst;
      default:
        return EnglishLocalization.receiptPricesIncludeGst;
    }
  }

  String get receiptDlNo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptDlNo;
      case 'Marathi':
        return MarathiLocalization.receiptDlNo;
      default:
        return EnglishLocalization.receiptDlNo;
    }
  }

  String get receiptAcPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptAcPrefix;
      case 'Marathi':
        return MarathiLocalization.receiptAcPrefix;
      default:
        return EnglishLocalization.receiptAcPrefix;
    }
  }

  String get receiptScanToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptScanToPay;
      case 'Marathi':
        return MarathiLocalization.receiptScanToPay;
      default:
        return EnglishLocalization.receiptScanToPay;
    }
  }

  String get receiptVisitAgain {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.receiptVisitAgain;
      case 'Marathi':
        return MarathiLocalization.receiptVisitAgain;
      default:
        return EnglishLocalization.receiptVisitAgain;
    }
  }

  String get pdfBillTotalDueTillDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTotalDueTillDate;
      case 'Marathi':
        return MarathiLocalization.pdfBillTotalDueTillDate;
      default:
        return EnglishLocalization.pdfBillTotalDueTillDate;
    }
  }

  String get pdfBillTotalDueAmountTillDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTotalDueAmountTillDate;
      case 'Marathi':
        return MarathiLocalization.pdfBillTotalDueAmountTillDate;
      default:
        return EnglishLocalization.pdfBillTotalDueAmountTillDate;
    }
  }

  String get pdfBillAmountInWords {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAmountInWords;
      case 'Marathi':
        return MarathiLocalization.pdfBillAmountInWords;
      default:
        return EnglishLocalization.pdfBillAmountInWords;
    }
  }

  String get pdfBillAcPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAcPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillAcPrefix;
      default:
        return EnglishLocalization.pdfBillAcPrefix;
    }
  }

  String get pdfBillAcNamePrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAcNamePrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillAcNamePrefix;
      default:
        return EnglishLocalization.pdfBillAcNamePrefix;
    }
  }

  String get pdfBillNoPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillNoPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillNoPrefix;
      default:
        return EnglishLocalization.pdfBillNoPrefix;
    }
  }

  String get pdfBillAcNoPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAcNoPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillAcNoPrefix;
      default:
        return EnglishLocalization.pdfBillAcNoPrefix;
    }
  }

  String get pdfBillIfscPrefix {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillIfscPrefix;
      case 'Marathi':
        return MarathiLocalization.pdfBillIfscPrefix;
      default:
        return EnglishLocalization.pdfBillIfscPrefix;
    }
  }

  String get pdfBillTermsAndConditions {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillTermsAndConditions;
      case 'Marathi':
        return MarathiLocalization.pdfBillTermsAndConditions;
      default:
        return EnglishLocalization.pdfBillTermsAndConditions;
    }
  }

  String get pdfBillThankYou {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillThankYou;
      case 'Marathi':
        return MarathiLocalization.pdfBillThankYou;
      default:
        return EnglishLocalization.pdfBillThankYou;
    }
  }

  String get pdfBillPleaseVisitAgain {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPleaseVisitAgain;
      case 'Marathi':
        return MarathiLocalization.pdfBillPleaseVisitAgain;
      default:
        return EnglishLocalization.pdfBillPleaseVisitAgain;
    }
  }

  String get pdfBillScanToPay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillScanToPay;
      case 'Marathi':
        return MarathiLocalization.pdfBillScanToPay;
      default:
        return EnglishLocalization.pdfBillScanToPay;
    }
  }

  String get pdfBillAuthorizedSignatory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillAuthorizedSignatory;
      case 'Marathi':
        return MarathiLocalization.pdfBillAuthorizedSignatory;
      default:
        return EnglishLocalization.pdfBillAuthorizedSignatory;
    }
  }

  String get pdfBillCustomerSignature {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillCustomerSignature;
      case 'Marathi':
        return MarathiLocalization.pdfBillCustomerSignature;
      default:
        return EnglishLocalization.pdfBillCustomerSignature;
    }
  }

  // Free on-device invoice scan (purchase)
  String get scanInvoiceTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceTitle;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceTitle;
      default:
        return EnglishLocalization.scanInvoiceTitle;
    }
  }

  String get scanInvoiceSource {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSource;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSource;
      default:
        return EnglishLocalization.scanInvoiceSource;
    }
  }

  String get scanInvoiceNoSource {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNoSource;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNoSource;
      default:
        return EnglishLocalization.scanInvoiceNoSource;
    }
  }

  String get scanInvoiceCamera {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceCamera;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceCamera;
      default:
        return EnglishLocalization.scanInvoiceCamera;
    }
  }

  String get scanInvoiceGallery {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceGallery;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceGallery;
      default:
        return EnglishLocalization.scanInvoiceGallery;
    }
  }

  String get scanInvoiceUploadPdf {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceUploadPdf;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceUploadPdf;
      default:
        return EnglishLocalization.scanInvoiceUploadPdf;
    }
  }

  String get scanInvoiceScanAgain {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceScanAgain;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceScanAgain;
      default:
        return EnglishLocalization.scanInvoiceScanAgain;
    }
  }

  String get scanInvoiceScanning {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceScanning;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceScanning;
      default:
        return EnglishLocalization.scanInvoiceScanning;
    }
  }

  String get scanInvoiceScanningHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceScanningHint;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceScanningHint;
      default:
        return EnglishLocalization.scanInvoiceScanningHint;
    }
  }

  String get scanInvoiceFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceFailed;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceFailed;
      default:
        return EnglishLocalization.scanInvoiceFailed;
    }
  }

  String get scanInvoicePickFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoicePickFailed;
      case 'Marathi':
        return MarathiLocalization.scanInvoicePickFailed;
      default:
        return EnglishLocalization.scanInvoicePickFailed;
    }
  }

  String get scanInvoiceDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceDetails;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceDetails;
      default:
        return EnglishLocalization.scanInvoiceDetails;
    }
  }

  String get scanInvoiceNumberLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNumberLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNumberLabel;
      default:
        return EnglishLocalization.scanInvoiceNumberLabel;
    }
  }

  String get scanInvoiceDateLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceDateLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceDateLabel;
      default:
        return EnglishLocalization.scanInvoiceDateLabel;
    }
  }

  String get scanInvoiceTotalLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceTotalLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceTotalLabel;
      default:
        return EnglishLocalization.scanInvoiceTotalLabel;
    }
  }

  String get scanInvoiceTaxLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceTaxLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceTaxLabel;
      default:
        return EnglishLocalization.scanInvoiceTaxLabel;
    }
  }

  String get scanInvoiceDetected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceDetected;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceDetected;
      default:
        return EnglishLocalization.scanInvoiceDetected;
    }
  }

  String get scanInvoiceSelectSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSelectSupplier;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSelectSupplier;
      default:
        return EnglishLocalization.scanInvoiceSelectSupplier;
    }
  }

  String get scanInvoiceSelectCompanyOptional {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSelectCompanyOptional;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSelectCompanyOptional;
      default:
        return EnglishLocalization.scanInvoiceSelectCompanyOptional;
    }
  }

  String get scanInvoiceScannedItems {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceScannedItems;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceScannedItems;
      default:
        return EnglishLocalization.scanInvoiceScannedItems;
    }
  }

  String get scanInvoiceSelectAll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSelectAll;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSelectAll;
      default:
        return EnglishLocalization.scanInvoiceSelectAll;
    }
  }

  String get scanInvoiceDeselectAll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceDeselectAll;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceDeselectAll;
      default:
        return EnglishLocalization.scanInvoiceDeselectAll;
    }
  }

  String get scanInvoiceMatched {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceMatched;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceMatched;
      default:
        return EnglishLocalization.scanInvoiceMatched;
    }
  }

  String get scanInvoiceQtyLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceQtyLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceQtyLabel;
      default:
        return EnglishLocalization.scanInvoiceQtyLabel;
    }
  }

  String get scanInvoiceUnitLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceUnitLabel;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceUnitLabel;
      default:
        return EnglishLocalization.scanInvoiceUnitLabel;
    }
  }

  String get scanInvoiceCustomFieldsProposed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceCustomFieldsProposed;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceCustomFieldsProposed;
      default:
        return EnglishLocalization.scanInvoiceCustomFieldsProposed;
    }
  }

  String get scanInvoiceRemove {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceRemove;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceRemove;
      default:
        return EnglishLocalization.scanInvoiceRemove;
    }
  }

  String get scanInvoiceEditItem {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceEditItem;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceEditItem;
      default:
        return EnglishLocalization.scanInvoiceEditItem;
    }
  }

  String get scanInvoiceMatchProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceMatchProduct;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceMatchProduct;
      default:
        return EnglishLocalization.scanInvoiceMatchProduct;
    }
  }

  String get scanInvoiceMatchProductHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceMatchProductHint;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceMatchProductHint;
      default:
        return EnglishLocalization.scanInvoiceMatchProductHint;
    }
  }

  String get scanInvoiceNewProduct {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNewProduct;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNewProduct;
      default:
        return EnglishLocalization.scanInvoiceNewProduct;
    }
  }

  String get scanInvoiceProductName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceProductName;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceProductName;
      default:
        return EnglishLocalization.scanInvoiceProductName;
    }
  }

  String get scanInvoicePurchasePrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoicePurchasePrice;
      case 'Marathi':
        return MarathiLocalization.scanInvoicePurchasePrice;
      default:
        return EnglishLocalization.scanInvoicePurchasePrice;
    }
  }

  String get scanInvoiceSalesPrice {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSalesPrice;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSalesPrice;
      default:
        return EnglishLocalization.scanInvoiceSalesPrice;
    }
  }

  String get scanInvoiceNone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNone;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNone;
      default:
        return EnglishLocalization.scanInvoiceNone;
    }
  }

  String get scanInvoiceBatchNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceBatchNumber;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceBatchNumber;
      default:
        return EnglishLocalization.scanInvoiceBatchNumber;
    }
  }

  String get scanInvoiceProductionDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceProductionDate;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceProductionDate;
      default:
        return EnglishLocalization.scanInvoiceProductionDate;
    }
  }

  String get scanInvoiceExpiryDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceExpiryDate;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceExpiryDate;
      default:
        return EnglishLocalization.scanInvoiceExpiryDate;
    }
  }

  String get scanInvoiceNotSet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNotSet;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNotSet;
      default:
        return EnglishLocalization.scanInvoiceNotSet;
    }
  }

  String get scanInvoiceSaving {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSaving;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSaving;
      default:
        return EnglishLocalization.scanInvoiceSaving;
    }
  }

  String get scanInvoiceSaveToPurchases {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSaveToPurchases;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSaveToPurchases;
      default:
        return EnglishLocalization.scanInvoiceSaveToPurchases;
    }
  }

  String get scanInvoiceNoItemsToSave {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNoItemsToSave;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNoItemsToSave;
      default:
        return EnglishLocalization.scanInvoiceNoItemsToSave;
    }
  }

  String get scanInvoiceNoItemsSelected {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNoItemsSelected;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNoItemsSelected;
      default:
        return EnglishLocalization.scanInvoiceNoItemsSelected;
    }
  }

  String get scanInvoicePurchaseNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoicePurchaseNote;
      case 'Marathi':
        return MarathiLocalization.scanInvoicePurchaseNote;
      default:
        return EnglishLocalization.scanInvoicePurchaseNote;
    }
  }

  String get scanInvoiceSaveError {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSaveError;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSaveError;
      default:
        return EnglishLocalization.scanInvoiceSaveError;
    }
  }

  String scanInvoiceSelectedCount(int selected, int total) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSelectedCount(selected, total);
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSelectedCount(selected, total);
      default:
        return EnglishLocalization.scanInvoiceSelectedCount(selected, total);
    }
  }

  String scanInvoiceSaveSuccess(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSaveSuccess(count);
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSaveSuccess(count);
      default:
        return EnglishLocalization.scanInvoiceSaveSuccess(count);
    }
  }

  String scanInvoiceSavePartial(int success, int failed) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSavePartial(success, failed);
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSavePartial(success, failed);
      default:
        return EnglishLocalization.scanInvoiceSavePartial(success, failed);
    }
  }

  String get scanInvoiceReviewSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceReviewSubtitle;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceReviewSubtitle;
      default:
        return EnglishLocalization.scanInvoiceReviewSubtitle;
    }
  }

  String get scanInvoiceEmptyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceEmptyHint;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceEmptyHint;
      default:
        return EnglishLocalization.scanInvoiceEmptyHint;
    }
  }

  String get scanInvoiceEmptySubhint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceEmptySubhint;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceEmptySubhint;
      default:
        return EnglishLocalization.scanInvoiceEmptySubhint;
    }
  }

  String get scanInvoiceNewBadge {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNewBadge;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNewBadge;
      default:
        return EnglishLocalization.scanInvoiceNewBadge;
    }
  }

  String get scanInvoicePurchaseQty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoicePurchaseQty;
      case 'Marathi':
        return MarathiLocalization.scanInvoicePurchaseQty;
      default:
        return EnglishLocalization.scanInvoicePurchaseQty;
    }
  }

  String get scanInvoiceAdjustBeforeSave {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceAdjustBeforeSave;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceAdjustBeforeSave;
      default:
        return EnglishLocalization.scanInvoiceAdjustBeforeSave;
    }
  }

  String scanInvoiceSaveCount(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceSaveCount(count);
      case 'Marathi':
        return MarathiLocalization.scanInvoiceSaveCount(count);
      default:
        return EnglishLocalization.scanInvoiceSaveCount(count);
    }
  }

  String get scanInvoiceNoTableFound {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceNoTableFound;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceNoTableFound;
      default:
        return EnglishLocalization.scanInvoiceNoTableFound;
    }
  }

  String get scanInvoiceTableNoLines {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scanInvoiceTableNoLines;
      case 'Marathi':
        return MarathiLocalization.scanInvoiceTableNoLines;
      default:
        return EnglishLocalization.scanInvoiceTableNoLines;
    }
  }

  // Pack / subunit pricing
  String purchasePricePerPack(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePricePerPack(packLabel);
      case 'Marathi':
        return MarathiLocalization.purchasePricePerPack(packLabel);
      default:
        return EnglishLocalization.purchasePricePerPack(packLabel);
    }
  }

  String purchasePricePerUnit(String unitLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePricePerUnit(unitLabel);
      case 'Marathi':
        return MarathiLocalization.purchasePricePerUnit(unitLabel);
      default:
        return EnglishLocalization.purchasePricePerUnit(unitLabel);
    }
  }

  String purchasePricePerUnitAuto(String unitLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchasePricePerUnitAuto(unitLabel);
      case 'Marathi':
        return MarathiLocalization.purchasePricePerUnitAuto(unitLabel);
      default:
        return EnglishLocalization.purchasePricePerUnitAuto(unitLabel);
    }
  }

  String packPricingStepsHint({
    required String packLabel,
    required String unitLabel,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packPricingStepsHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
        );
      case 'Marathi':
        return MarathiLocalization.packPricingStepsHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
        );
      default:
        return EnglishLocalization.packPricingStepsHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
        );
    }
  }

  String get masterUnitPurchaseLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterUnitPurchaseLabel;
      case 'Marathi':
        return MarathiLocalization.masterUnitPurchaseLabel;
      default:
        return EnglishLocalization.masterUnitPurchaseLabel;
    }
  }

  String subunitPurchaseLabel(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitPurchaseLabel(packLabel);
      case 'Marathi':
        return MarathiLocalization.subunitPurchaseLabel(packLabel);
      default:
        return EnglishLocalization.subunitPurchaseLabel(packLabel);
    }
  }

  String salePricePerPack(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salePricePerPack(packLabel);
      case 'Marathi':
        return MarathiLocalization.salePricePerPack(packLabel);
      default:
        return EnglishLocalization.salePricePerPack(packLabel);
    }
  }

  String salePricePerUnit(String unitLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salePricePerUnit(unitLabel);
      case 'Marathi':
        return MarathiLocalization.salePricePerUnit(unitLabel);
      default:
        return EnglishLocalization.salePricePerUnit(unitLabel);
    }
  }

  String salePricePerUnitLoose(String unitLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.salePricePerUnitLoose(unitLabel);
      case 'Marathi':
        return MarathiLocalization.salePricePerUnitLoose(unitLabel);
      default:
        return EnglishLocalization.salePricePerUnitLoose(unitLabel);
    }
  }

  String packPurchasePriceHint({
    required String packLabel,
    required String unitLabel,
    required int unitsPerPack,
    required double packCost,
    required double unitCost,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packPurchasePriceHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      case 'Marathi':
        return MarathiLocalization.packPurchasePriceHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      default:
        return EnglishLocalization.packPurchasePriceHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
    }
  }

  String get measurementUnitLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.measurementUnitLabel;
      case 'Marathi':
        return MarathiLocalization.measurementUnitLabel;
      default:
        return EnglishLocalization.measurementUnitLabel;
    }
  }

  String stockUnitInsidePack(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.stockUnitInsidePack(packLabel);
      case 'Marathi':
        return MarathiLocalization.stockUnitInsidePack(packLabel);
      default:
        return EnglishLocalization.stockUnitInsidePack(packLabel);
    }
  }

  String unitsPerPackLabel({
    required String unitLabel,
    required String packLabel,
    required String example,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsPerPackLabel(
          unitLabel: unitLabel,
          packLabel: packLabel,
          example: example,
        );
      case 'Marathi':
        return MarathiLocalization.unitsPerPackLabel(
          unitLabel: unitLabel,
          packLabel: packLabel,
          example: example,
        );
      default:
        return EnglishLocalization.unitsPerPackLabel(
          unitLabel: unitLabel,
          packLabel: packLabel,
          example: example,
        );
    }
  }

  String packStockExample({
    required String packLabel,
    required String unitLabel,
    required int unitsPerPack,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packStockExample(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
        );
      case 'Marathi':
        return MarathiLocalization.packStockExample(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
        );
      default:
        return EnglishLocalization.packStockExample(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
        );
    }
  }

  String enterUnitsPerPackHint({
    required String unitLabel,
    required String packLabel,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enterUnitsPerPackHint(
          unitLabel: unitLabel,
          packLabel: packLabel,
        );
      case 'Marathi':
        return MarathiLocalization.enterUnitsPerPackHint(
          unitLabel: unitLabel,
          packLabel: packLabel,
        );
      default:
        return EnglishLocalization.enterUnitsPerPackHint(
          unitLabel: unitLabel,
          packLabel: packLabel,
        );
    }
  }

  String packSaleIndependentHint({
    required String packLabel,
    required String unitLabel,
    required int unitsPerPack,
    required double packCost,
    required double unitCost,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packSaleIndependentHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      case 'Marathi':
        return MarathiLocalization.packSaleIndependentHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
      default:
        return EnglishLocalization.packSaleIndependentHint(
          packLabel: packLabel,
          unitLabel: unitLabel,
          unitsPerPack: unitsPerPack,
          packCost: packCost,
          unitCost: unitCost,
        );
    }
  }

  String initialStockPack(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.initialStockPack(packLabel);
      case 'Marathi':
        return MarathiLocalization.initialStockPack(packLabel);
      default:
        return EnglishLocalization.initialStockPack(packLabel);
    }
  }

  String initialStockUnit(String unitLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.initialStockUnit(unitLabel);
      case 'Marathi':
        return MarathiLocalization.initialStockUnit(unitLabel);
      default:
        return EnglishLocalization.initialStockUnit(unitLabel);
    }
  }

  String initialStockPackHint({
    required int unitsPerPack,
    required String unitLabel,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.initialStockPackHint(
          unitsPerPack: unitsPerPack,
          unitLabel: unitLabel,
        );
      case 'Marathi':
        return MarathiLocalization.initialStockPackHint(
          unitsPerPack: unitsPerPack,
          unitLabel: unitLabel,
        );
      default:
        return EnglishLocalization.initialStockPackHint(
          unitsPerPack: unitsPerPack,
          unitLabel: unitLabel,
        );
    }
  }

  String bottlesPerPackLabel(String packLabel) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bottlesPerPackLabel(packLabel);
      case 'Marathi':
        return MarathiLocalization.bottlesPerPackLabel(packLabel);
      default:
        return EnglishLocalization.bottlesPerPackLabel(packLabel);
    }
  }

  String get bottleSizeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bottleSizeLabel;
      case 'Marathi':
        return MarathiLocalization.bottleSizeLabel;
      default:
        return EnglishLocalization.bottleSizeLabel;
    }
  }

  String get bottleSize500ml {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bottleSize500ml;
      case 'Marathi':
        return MarathiLocalization.bottleSize500ml;
      default:
        return EnglishLocalization.bottleSize500ml;
    }
  }

  String get bottleSize1Ltr {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bottleSize1Ltr;
      case 'Marathi':
        return MarathiLocalization.bottleSize1Ltr;
      default:
        return EnglishLocalization.bottleSize1Ltr;
    }
  }

  String get bottleSizeCustom {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.bottleSizeCustom;
      case 'Marathi':
        return MarathiLocalization.bottleSizeCustom;
      default:
        return EnglishLocalization.bottleSizeCustom;
    }
  }

  String get innerUnitBottle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.innerUnitBottle;
      case 'Marathi':
        return MarathiLocalization.innerUnitBottle;
      default:
        return EnglishLocalization.innerUnitBottle;
    }
  }

  String nestedPackEnterHint({
    required String packLabel,
    required String innerUnit,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.nestedPackEnterHint(
          packLabel: packLabel,
          innerUnit: innerUnit,
        );
      case 'Marathi':
        return MarathiLocalization.nestedPackEnterHint(
          packLabel: packLabel,
          innerUnit: innerUnit,
        );
      default:
        return EnglishLocalization.nestedPackEnterHint(
          packLabel: packLabel,
          innerUnit: innerUnit,
        );
    }
  }

  String get otherUnitsConversionTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.otherUnitsConversionTitle;
      case 'Marathi':
        return MarathiLocalization.otherUnitsConversionTitle;
      default:
        return EnglishLocalization.otherUnitsConversionTitle;
    }
  }

  String otherUnitsConversionHint(String stockUnit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.otherUnitsConversionHint(stockUnit);
      case 'Marathi':
        return MarathiLocalization.otherUnitsConversionHint(stockUnit);
      default:
        return EnglishLocalization.otherUnitsConversionHint(stockUnit);
    }
  }

  String get addAlternateUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addAlternateUnit;
      case 'Marathi':
        return MarathiLocalization.addAlternateUnit;
      default:
        return EnglishLocalization.addAlternateUnit;
    }
  }

  String get defaultPurchaseUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultPurchaseUnit;
      case 'Marathi':
        return MarathiLocalization.defaultPurchaseUnit;
      default:
        return EnglishLocalization.defaultPurchaseUnit;
    }
  }

  String get defaultSalesUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultSalesUnit;
      case 'Marathi':
        return MarathiLocalization.defaultSalesUnit;
      default:
        return EnglishLocalization.defaultSalesUnit;
    }
  }

  String get noAlternateUnitsAvailable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noAlternateUnitsAvailable;
      case 'Marathi':
        return MarathiLocalization.noAlternateUnitsAvailable;
      default:
        return EnglishLocalization.noAlternateUnitsAvailable;
    }
  }

  String factorToStockLabel(String stockUnit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.factorToStockLabel(stockUnit);
      case 'Marathi':
        return MarathiLocalization.factorToStockLabel(stockUnit);
      default:
        return EnglishLocalization.factorToStockLabel(stockUnit);
    }
  }

  String factorToStockHelper(String unit, String stockUnit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.factorToStockHelper(unit, stockUnit);
      case 'Marathi':
        return MarathiLocalization.factorToStockHelper(unit, stockUnit);
      default:
        return EnglishLocalization.factorToStockHelper(unit, stockUnit);
    }
  }

  String get invalidConversionFactor {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.invalidConversionFactor;
      case 'Marathi':
        return MarathiLocalization.invalidConversionFactor;
      default:
        return EnglishLocalization.invalidConversionFactor;
    }
  }

  String alternatePurchaseHint({
    required String purchaseUnit,
    required String stockUnit,
    required double factor,
  }) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.alternatePurchaseHint(
          purchaseUnit: purchaseUnit,
          stockUnit: stockUnit,
          factor: factor,
        );
      case 'Marathi':
        return MarathiLocalization.alternatePurchaseHint(
          purchaseUnit: purchaseUnit,
          stockUnit: stockUnit,
          factor: factor,
        );
      default:
        return EnglishLocalization.alternatePurchaseHint(
          purchaseUnit: purchaseUnit,
          stockUnit: stockUnit,
          factor: factor,
        );
    }
  }

  String get addCustomUnitTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCustomUnitTitle;
      case 'Marathi':
        return MarathiLocalization.addCustomUnitTitle;
      default:
        return EnglishLocalization.addCustomUnitTitle;
    }
  }

  String get addCustomUnitHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCustomUnitHint;
      case 'Marathi':
        return MarathiLocalization.addCustomUnitHint;
      default:
        return EnglishLocalization.addCustomUnitHint;
    }
  }

  String get masterPackUnitLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterPackUnitLabel;
      case 'Marathi':
        return MarathiLocalization.masterPackUnitLabel;
      default:
        return EnglishLocalization.masterPackUnitLabel;
    }
  }

  String get masterPackUnitHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterPackUnitHint;
      case 'Marathi':
        return MarathiLocalization.masterPackUnitHint;
      default:
        return EnglishLocalization.masterPackUnitHint;
    }
  }

  String get subunitRequiredLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitRequiredLabel;
      case 'Marathi':
        return MarathiLocalization.subunitRequiredLabel;
      default:
        return EnglishLocalization.subunitRequiredLabel;
    }
  }

  String get subunitRequiredHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitRequiredHint;
      case 'Marathi':
        return MarathiLocalization.subunitRequiredHint;
      default:
        return EnglishLocalization.subunitRequiredHint;
    }
  }

  String unitChainAddChild(String parent) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainAddChild(parent);
      case 'Marathi':
        return MarathiLocalization.unitChainAddChild(parent);
      default:
        return EnglishLocalization.unitChainAddChild(parent);
    }
  }

  String unitChainNextUnitLabel(String parent) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainNextUnitLabel(parent);
      case 'Marathi':
        return MarathiLocalization.unitChainNextUnitLabel(parent);
      default:
        return EnglishLocalization.unitChainNextUnitLabel(parent);
    }
  }

  String unitChainQtyLabel(String child, String parent) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainQtyLabel(child, parent);
      case 'Marathi':
        return MarathiLocalization.unitChainQtyLabel(child, parent);
      default:
        return EnglishLocalization.unitChainQtyLabel(child, parent);
    }
  }

  String unitChainStockHint(String unit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainStockHint(unit);
      case 'Marathi':
        return MarathiLocalization.unitChainStockHint(unit);
      default:
        return EnglishLocalization.unitChainStockHint(unit);
    }
  }

  String unitChainSalePriceHint(String unit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainSalePriceHint(unit);
      case 'Marathi':
        return MarathiLocalization.unitChainSalePriceHint(unit);
      default:
        return EnglishLocalization.unitChainSalePriceHint(unit);
    }
  }

  String unitChainLastIsMaster(String unit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainLastIsMaster(unit);
      case 'Marathi':
        return MarathiLocalization.unitChainLastIsMaster(unit);
      default:
        return EnglishLocalization.unitChainLastIsMaster(unit);
    }
  }

  String unitChainStockMismatch(String stockUnit, String newUnit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainStockMismatch(stockUnit, newUnit);
      case 'Marathi':
        return MarathiLocalization.unitChainStockMismatch(stockUnit, newUnit);
      default:
        return EnglishLocalization.unitChainStockMismatch(stockUnit, newUnit);
    }
  }

  String get differentSaleUnitTitle => _tokenText(
    EnglishLocalization.differentSaleUnitTitle,
    HindiLocalization.differentSaleUnitTitle,
    MarathiLocalization.differentSaleUnitTitle,
  );

  String get differentSaleUnitHint => _tokenText(
    EnglishLocalization.differentSaleUnitHint,
    HindiLocalization.differentSaleUnitHint,
    MarathiLocalization.differentSaleUnitHint,
  );

  String get buyingUnitLabel => _tokenText(
    EnglishLocalization.buyingUnitLabel,
    HindiLocalization.buyingUnitLabel,
    MarathiLocalization.buyingUnitLabel,
  );

  String get soldUnitLabel => _tokenText(
    EnglishLocalization.soldUnitLabel,
    HindiLocalization.soldUnitLabel,
    MarathiLocalization.soldUnitLabel,
  );

  String quantityBoughtLabel(String unit) => _tokenText(
    EnglishLocalization.quantityBoughtLabel(unit),
    HindiLocalization.quantityBoughtLabel(unit),
    MarathiLocalization.quantityBoughtLabel(unit),
  );

  String quantityToSellLabel(String unit) => _tokenText(
    EnglishLocalization.quantityToSellLabel(unit),
    HindiLocalization.quantityToSellLabel(unit),
    MarathiLocalization.quantityToSellLabel(unit),
  );

  String unitLinkHint(String bought, String factor, String sold, String stock) => _tokenText(
    EnglishLocalization.unitLinkHint(bought, factor, sold, stock),
    HindiLocalization.unitLinkHint(bought, factor, sold, stock),
    MarathiLocalization.unitLinkHint(bought, factor, sold, stock),
  );

  String get alsoSellInLabel => _tokenText(
    EnglishLocalization.alsoSellInLabel,
    HindiLocalization.alsoSellInLabel,
    MarathiLocalization.alsoSellInLabel,
  );

  String get alsoSellInNone => _tokenText(
    EnglishLocalization.alsoSellInNone,
    HindiLocalization.alsoSellInNone,
    MarathiLocalization.alsoSellInNone,
  );

  String unitsInOneLabel(String other, String unit) => _tokenText(
    EnglishLocalization.unitsInOneLabel(other, unit),
    HindiLocalization.unitsInOneLabel(other, unit),
    MarathiLocalization.unitsInOneLabel(other, unit),
  );

  String linkedUnitPriceHint(String unit) => _tokenText(
    EnglishLocalization.linkedUnitPriceHint(unit),
    HindiLocalization.linkedUnitPriceHint(unit),
    MarathiLocalization.linkedUnitPriceHint(unit),
  );

  String enterUnitsInOne(String other, String unit) => _tokenText(
    EnglishLocalization.enterUnitsInOne(other, unit),
    HindiLocalization.enterUnitsInOne(other, unit),
    MarathiLocalization.enterUnitsInOne(other, unit),
  );

  String soldUnitStockMismatch(String stock, String oldUnit, String newUnit) => _tokenText(
    EnglishLocalization.soldUnitStockMismatch(stock, oldUnit, newUnit),
    HindiLocalization.soldUnitStockMismatch(stock, oldUnit, newUnit),
    MarathiLocalization.soldUnitStockMismatch(stock, oldUnit, newUnit),
  );

  String get unitChainQtyAtPurchase {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainQtyAtPurchase;
      case 'Marathi':
        return MarathiLocalization.unitChainQtyAtPurchase;
      default:
        return EnglishLocalization.unitChainQtyAtPurchase;
    }
  }

  String get unitChainEnterAll {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainEnterAll;
      case 'Marathi':
        return MarathiLocalization.unitChainEnterAll;
      default:
        return EnglishLocalization.unitChainEnterAll;
    }
  }

  String get unitChainDuplicate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitChainDuplicate;
      case 'Marathi':
        return MarathiLocalization.unitChainDuplicate;
      default:
        return EnglishLocalization.unitChainDuplicate;
    }
  }

  String get subunitRequiredHelp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitRequiredHelp;
      case 'Marathi':
        return MarathiLocalization.subunitRequiredHelp;
      default:
        return EnglishLocalization.subunitRequiredHelp;
    }
  }

  String get pleaseEnterUnitName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pleaseEnterUnitName;
      case 'Marathi':
        return MarathiLocalization.pleaseEnterUnitName;
      default:
        return EnglishLocalization.pleaseEnterUnitName;
    }
  }

  String get subunitRequiredError {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitRequiredError;
      case 'Marathi':
        return MarathiLocalization.subunitRequiredError;
      default:
        return EnglishLocalization.subunitRequiredError;
    }
  }

  String get subunitMustDifferError {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitMustDifferError;
      case 'Marathi':
        return MarathiLocalization.subunitMustDifferError;
      default:
        return EnglishLocalization.subunitMustDifferError;
    }
  }

  String get unitAlreadyExists {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitAlreadyExists;
      case 'Marathi':
        return MarathiLocalization.unitAlreadyExists;
      default:
        return EnglishLocalization.unitAlreadyExists;
    }
  }

  String unitAddedSuccessfully(String unit) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitAddedSuccessfully(unit);
      case 'Marathi':
        return MarathiLocalization.unitAddedSuccessfully(unit);
      default:
        return EnglishLocalization.unitAddedSuccessfully(unit);
    }
  }

  String masterUnitAddedWithSubunit(String master, String sub) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterUnitAddedWithSubunit(master, sub);
      case 'Marathi':
        return MarathiLocalization.masterUnitAddedWithSubunit(master, sub);
      default:
        return EnglishLocalization.masterUnitAddedWithSubunit(master, sub);
    }
  }

  String get unitsForThisShopTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsForThisShopTitle;
      case 'Marathi':
        return MarathiLocalization.unitsForThisShopTitle;
      default:
        return EnglishLocalization.unitsForThisShopTitle;
    }
  }

  String get unitsForThisShopSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsForThisShopSubtitle;
      case 'Marathi':
        return MarathiLocalization.unitsForThisShopSubtitle;
      default:
        return EnglishLocalization.unitsForThisShopSubtitle;
    }
  }

  String get unitsOnForPurchaseTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsOnForPurchaseTitle;
      case 'Marathi':
        return MarathiLocalization.unitsOnForPurchaseTitle;
      default:
        return EnglishLocalization.unitsOnForPurchaseTitle;
    }
  }

  String get unitsOnForPurchaseHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitsOnForPurchaseHint;
      case 'Marathi':
        return MarathiLocalization.unitsOnForPurchaseHint;
      default:
        return EnglishLocalization.unitsOnForPurchaseHint;
    }
  }

  String get masterUnitsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterUnitsTitle;
      case 'Marathi':
        return MarathiLocalization.masterUnitsTitle;
      default:
        return EnglishLocalization.masterUnitsTitle;
    }
  }

  String get masterUnitsHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.masterUnitsHint;
      case 'Marathi':
        return MarathiLocalization.masterUnitsHint;
      default:
        return EnglishLocalization.masterUnitsHint;
    }
  }

  String get subunitsTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitsTitle;
      case 'Marathi':
        return MarathiLocalization.subunitsTitle;
      default:
        return EnglishLocalization.subunitsTitle;
    }
  }

  String get subunitsHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.subunitsHint;
      case 'Marathi':
        return MarathiLocalization.subunitsHint;
      default:
        return EnglishLocalization.subunitsHint;
    }
  }

  String get noSubunitsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSubunitsYet;
      case 'Marathi':
        return MarathiLocalization.noSubunitsYet;
      default:
        return EnglishLocalization.noSubunitsYet;
    }
  }

  String get unitKindPickerLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitKindPickerLabel;
      case 'Marathi':
        return MarathiLocalization.unitKindPickerLabel;
      default:
        return EnglishLocalization.unitKindPickerLabel;
    }
  }

  String get addCustomUnitTypeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addCustomUnitTypeHint;
      case 'Marathi':
        return MarathiLocalization.addCustomUnitTypeHint;
      default:
        return EnglishLocalization.addCustomUnitTypeHint;
    }
  }

  String get packContainersTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packContainersTitle;
      case 'Marathi':
        return MarathiLocalization.packContainersTitle;
      default:
        return EnglishLocalization.packContainersTitle;
    }
  }

  String get packContainersHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.packContainersHint;
      case 'Marathi':
        return MarathiLocalization.packContainersHint;
      default:
        return EnglishLocalization.packContainersHint;
    }
  }

  String get addPackContainerLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addPackContainerLabel;
      case 'Marathi':
        return MarathiLocalization.addPackContainerLabel;
      default:
        return EnglishLocalization.addPackContainerLabel;
    }
  }

  String get addPackContainerHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addPackContainerHint;
      case 'Marathi':
        return MarathiLocalization.addPackContainerHint;
      default:
        return EnglishLocalization.addPackContainerHint;
    }
  }

  String get addPackContainerExamples {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addPackContainerExamples;
      case 'Marathi':
        return MarathiLocalization.addPackContainerExamples;
      default:
        return EnglishLocalization.addPackContainerExamples;
    }
  }

  String get defaultUnitTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultUnitTitle;
      case 'Marathi':
        return MarathiLocalization.defaultUnitTitle;
      default:
        return EnglishLocalization.defaultUnitTitle;
    }
  }

  String get defaultUnitHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.defaultUnitHint;
      case 'Marathi':
        return MarathiLocalization.defaultUnitHint;
      default:
        return EnglishLocalization.defaultUnitHint;
    }
  }

  String get unitFamilyMass {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyMass;
      case 'Marathi':
        return MarathiLocalization.unitFamilyMass;
      default:
        return EnglishLocalization.unitFamilyMass;
    }
  }

  String get unitFamilyMassHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyMassHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyMassHint;
      default:
        return EnglishLocalization.unitFamilyMassHint;
    }
  }

  String get unitFamilyVolume {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyVolume;
      case 'Marathi':
        return MarathiLocalization.unitFamilyVolume;
      default:
        return EnglishLocalization.unitFamilyVolume;
    }
  }

  String get unitFamilyVolumeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyVolumeHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyVolumeHint;
      default:
        return EnglishLocalization.unitFamilyVolumeHint;
    }
  }

  String get unitFamilyLength {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyLength;
      case 'Marathi':
        return MarathiLocalization.unitFamilyLength;
      default:
        return EnglishLocalization.unitFamilyLength;
    }
  }

  String get unitFamilyLengthHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyLengthHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyLengthHint;
      default:
        return EnglishLocalization.unitFamilyLengthHint;
    }
  }

  String get unitFamilyCount {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyCount;
      case 'Marathi':
        return MarathiLocalization.unitFamilyCount;
      default:
        return EnglishLocalization.unitFamilyCount;
    }
  }

  String get unitFamilyCountHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyCountHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyCountHint;
      default:
        return EnglishLocalization.unitFamilyCountHint;
    }
  }

  String get unitFamilyPack {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyPack;
      case 'Marathi':
        return MarathiLocalization.unitFamilyPack;
      default:
        return EnglishLocalization.unitFamilyPack;
    }
  }

  String get unitFamilyPackHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyPackHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyPackHint;
      default:
        return EnglishLocalization.unitFamilyPackHint;
    }
  }

  String get unitFamilyOther {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyOther;
      case 'Marathi':
        return MarathiLocalization.unitFamilyOther;
      default:
        return EnglishLocalization.unitFamilyOther;
    }
  }

  String get unitFamilyExamplesHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.unitFamilyExamplesHint;
      case 'Marathi':
        return MarathiLocalization.unitFamilyExamplesHint;
      default:
        return EnglishLocalization.unitFamilyExamplesHint;
    }
  }

  String get pickSubunitFromEnabled {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pickSubunitFromEnabled;
      case 'Marathi':
        return MarathiLocalization.pickSubunitFromEnabled;
      default:
        return EnglishLocalization.pickSubunitFromEnabled;
    }
  }

  String get enableBaseUnitBeforePack {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.enableBaseUnitBeforePack;
      case 'Marathi':
        return MarathiLocalization.enableBaseUnitBeforePack;
      default:
        return EnglishLocalization.enableBaseUnitBeforePack;
    }
  }

  String get noPackContainersYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noPackContainersYet;
      case 'Marathi':
        return MarathiLocalization.noPackContainersYet;
      default:
        return EnglishLocalization.noPackContainersYet;
    }
  }

  String get couldNotUpdatePackUnit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.couldNotUpdatePackUnit;
      case 'Marathi':
        return MarathiLocalization.couldNotUpdatePackUnit;
      default:
        return EnglishLocalization.couldNotUpdatePackUnit;
    }
  }

  // Pharmacy / medical shop
  String get pharmacyShop {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pharmacyShop;
      case 'Marathi':
        return MarathiLocalization.pharmacyShop;
      default:
        return EnglishLocalization.pharmacyShop;
    }
  }

  String get pharmacyShopHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pharmacyShopHint;
      case 'Marathi':
        return MarathiLocalization.pharmacyShopHint;
      default:
        return EnglishLocalization.pharmacyShopHint;
    }
  }

  String get drugLicenceHelper {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.drugLicenceHelper;
      case 'Marathi':
        return MarathiLocalization.drugLicenceHelper;
      default:
        return EnglishLocalization.drugLicenceHelper;
    }
  }

  String get drugLicenceNo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.drugLicenceNo;
      case 'Marathi':
        return MarathiLocalization.drugLicenceNo;
      default:
        return EnglishLocalization.drugLicenceNo;
    }
  }

  String get shopTypeLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeLabel;
      case 'Marathi':
        return MarathiLocalization.shopTypeLabel;
      default:
        return EnglishLocalization.shopTypeLabel;
    }
  }

  String get shopTypeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeHint;
      case 'Marathi':
        return MarathiLocalization.shopTypeHint;
      default:
        return EnglishLocalization.shopTypeHint;
    }
  }

  String get shopTypeMedical {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeMedical;
      case 'Marathi':
        return MarathiLocalization.shopTypeMedical;
      default:
        return EnglishLocalization.shopTypeMedical;
    }
  }

  String get shopTypeHardware {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeHardware;
      case 'Marathi':
        return MarathiLocalization.shopTypeHardware;
      default:
        return EnglishLocalization.shopTypeHardware;
    }
  }

  String get shopTypeSupermart {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeSupermart;
      case 'Marathi':
        return MarathiLocalization.shopTypeSupermart;
      default:
        return EnglishLocalization.shopTypeSupermart;
    }
  }

  String get shopTypeOther {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.shopTypeOther;
      case 'Marathi':
        return MarathiLocalization.shopTypeOther;
      default:
        return EnglishLocalization.shopTypeOther;
    }
  }

  String get medicineCompartment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.medicineCompartment;
      case 'Marathi':
        return MarathiLocalization.medicineCompartment;
      default:
        return EnglishLocalization.medicineCompartment;
    }
  }

  String get medicineCompartmentHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.medicineCompartmentHint;
      case 'Marathi':
        return MarathiLocalization.medicineCompartmentHint;
      default:
        return EnglishLocalization.medicineCompartmentHint;
    }
  }

  String get medicineLocationLabel {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.medicineLocationLabel;
      case 'Marathi':
        return MarathiLocalization.medicineLocationLabel;
      default:
        return EnglishLocalization.medicineLocationLabel;
    }
  }

  String get prescriptionDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.prescriptionDetails;
      case 'Marathi':
        return MarathiLocalization.prescriptionDetails;
      default:
        return EnglishLocalization.prescriptionDetails;
    }
  }

  String get patientName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.patientName;
      case 'Marathi':
        return MarathiLocalization.patientName;
      default:
        return EnglishLocalization.patientName;
    }
  }

  String get doctorName {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.doctorName;
      case 'Marathi':
        return MarathiLocalization.doctorName;
      default:
        return EnglishLocalization.doctorName;
    }
  }

  String get rxNumber {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.rxNumber;
      case 'Marathi':
        return MarathiLocalization.rxNumber;
      default:
        return EnglishLocalization.rxNumber;
    }
  }

  String get prescriptionRecommended {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.prescriptionRecommended;
      case 'Marathi':
        return MarathiLocalization.prescriptionRecommended;
      default:
        return EnglishLocalization.prescriptionRecommended;
    }
  }

  String get continueAction {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.continueAction;
      case 'Marathi':
        return MarathiLocalization.continueAction;
      default:
        return EnglishLocalization.continueAction;
    }
  }

  String get drugSchedule {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.drugSchedule;
      case 'Marathi':
        return MarathiLocalization.drugSchedule;
      default:
        return EnglishLocalization.drugSchedule;
    }
  }

  String get drugScheduleNone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.drugScheduleNone;
      case 'Marathi':
        return MarathiLocalization.drugScheduleNone;
      default:
        return EnglishLocalization.drugScheduleNone;
    }
  }

  String get drugScheduleHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.drugScheduleHint;
      case 'Marathi':
        return MarathiLocalization.drugScheduleHint;
      default:
        return EnglishLocalization.drugScheduleHint;
    }
  }

  String get scheduleH1Register {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scheduleH1Register;
      case 'Marathi':
        return MarathiLocalization.scheduleH1Register;
      default:
        return EnglishLocalization.scheduleH1Register;
    }
  }

  String get scheduleH1RegisterEmpty {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.scheduleH1RegisterEmpty;
      case 'Marathi':
        return MarathiLocalization.scheduleH1RegisterEmpty;
      default:
        return EnglishLocalization.scheduleH1RegisterEmpty;
    }
  }

  String get debitNoteNo {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.debitNoteNo;
      case 'Marathi':
        return MarathiLocalization.debitNoteNo;
      default:
        return EnglishLocalization.debitNoteNo;
    }
  }

  String get pdfBillBatch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillBatch;
      case 'Marathi':
        return MarathiLocalization.pdfBillBatch;
      default:
        return EnglishLocalization.pdfBillBatch;
    }
  }

  String get pdfBillExp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillExp;
      case 'Marathi':
        return MarathiLocalization.pdfBillExp;
      default:
        return EnglishLocalization.pdfBillExp;
    }
  }

  String get pdfBillMrp {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillMrp;
      case 'Marathi':
        return MarathiLocalization.pdfBillMrp;
      default:
        return EnglishLocalization.pdfBillMrp;
    }
  }

  String get pdfBillDlColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDlColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillDlColon;
      default:
        return EnglishLocalization.pdfBillDlColon;
    }
  }

  String get pdfBillPatientColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillPatientColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillPatientColon;
      default:
        return EnglishLocalization.pdfBillPatientColon;
    }
  }

  String get pdfBillDoctorColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillDoctorColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillDoctorColon;
      default:
        return EnglishLocalization.pdfBillDoctorColon;
    }
  }

  String get pdfBillRxColon {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pdfBillRxColon;
      case 'Marathi':
        return MarathiLocalization.pdfBillRxColon;
      default:
        return EnglishLocalization.pdfBillRxColon;
    }
  }

  String expiredStockCannotSell(String name) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.expiredStockCannotSell(name);
      case 'Marathi':
        return MarathiLocalization.expiredStockCannotSell(name);
      default:
        return EnglishLocalization.expiredStockCannotSell(name);
    }
  }

  String allStockExpired(String name) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.allStockExpired(name);
      case 'Marathi':
        return MarathiLocalization.allStockExpired(name);
      default:
        return EnglishLocalization.allStockExpired(name);
    }
  }

  String priceAboveMrp(String name, String mrp) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.priceAboveMrp(name, mrp);
      case 'Marathi':
        return MarathiLocalization.priceAboveMrp(name, mrp);
      default:
        return EnglishLocalization.priceAboveMrp(name, mrp);
    }
  }

  String rxRequiredForSchedule(String name, String schedule) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.rxRequiredForSchedule(name, schedule);
      case 'Marathi':
        return MarathiLocalization.rxRequiredForSchedule(name, schedule);
      default:
        return EnglishLocalization.rxRequiredForSchedule(name, schedule);
    }
  }

  String rxRecommendedForScheduleH(String names) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.rxRecommendedForScheduleH(names);
      case 'Marathi':
        return MarathiLocalization.rxRecommendedForScheduleH(names);
      default:
        return EnglishLocalization.rxRecommendedForScheduleH(names);
    }
  }

  String debitNoteIssued(String number) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.debitNoteIssued(number);
      case 'Marathi':
        return MarathiLocalization.debitNoteIssued(number);
      default:
        return EnglishLocalization.debitNoteIssued(number);
    }
  }

  String get supplierLedger {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierLedger;
      case 'Marathi':
        return MarathiLocalization.supplierLedger;
      default:
        return EnglishLocalization.supplierLedger;
    }
  }

  String get pendingPayable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.pendingPayable;
      case 'Marathi':
        return MarathiLocalization.pendingPayable;
      default:
        return EnglishLocalization.pendingPayable;
    }
  }

  String get payable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.payable;
      case 'Marathi':
        return MarathiLocalization.payable;
      default:
        return EnglishLocalization.payable;
    }
  }

  String get paidToSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paidToSupplier;
      case 'Marathi':
        return MarathiLocalization.paidToSupplier;
      default:
        return EnglishLocalization.paidToSupplier;
    }
  }

  String get recordSupplierPayment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.recordSupplierPayment;
      case 'Marathi':
        return MarathiLocalization.recordSupplierPayment;
      default:
        return EnglishLocalization.recordSupplierPayment;
    }
  }

  String get addSupplierPayable {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addSupplierPayable;
      case 'Marathi':
        return MarathiLocalization.addSupplierPayable;
      default:
        return EnglishLocalization.addSupplierPayable;
    }
  }

  String get supplierPaymentMethod {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierPaymentMethod;
      case 'Marathi':
        return MarathiLocalization.supplierPaymentMethod;
      default:
        return EnglishLocalization.supplierPaymentMethod;
    }
  }

  String get supplierPaymentRecorded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierPaymentRecorded;
      case 'Marathi':
        return MarathiLocalization.supplierPaymentRecorded;
      default:
        return EnglishLocalization.supplierPaymentRecorded;
    }
  }

  String get supplierPayableRecorded {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierPayableRecorded;
      case 'Marathi':
        return MarathiLocalization.supplierPayableRecorded;
      default:
        return EnglishLocalization.supplierPayableRecorded;
    }
  }

  String get addPayableFirst {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.addPayableFirst;
      case 'Marathi':
        return MarathiLocalization.addPayableFirst;
      default:
        return EnglishLocalization.addPayableFirst;
    }
  }

  String get noSupplierTransactionsYet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.noSupplierTransactionsYet;
      case 'Marathi':
        return MarathiLocalization.noSupplierTransactionsYet;
      default:
        return EnglishLocalization.noSupplierTransactionsYet;
    }
  }

  String get supplierLedgerEmptyHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.supplierLedgerEmptyHint;
      case 'Marathi':
        return MarathiLocalization.supplierLedgerEmptyHint;
      default:
        return EnglishLocalization.supplierLedgerEmptyHint;
    }
  }

  String get manualPayableEntry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.manualPayableEntry;
      case 'Marathi':
        return MarathiLocalization.manualPayableEntry;
      default:
        return EnglishLocalization.manualPayableEntry;
    }
  }

  String get purchaseEntry {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.purchaseEntry;
      case 'Marathi':
        return MarathiLocalization.purchaseEntry;
      default:
        return EnglishLocalization.purchaseEntry;
    }
  }

  String get paymentToSupplier {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.paymentToSupplier;
      case 'Marathi':
        return MarathiLocalization.paymentToSupplier;
      default:
        return EnglishLocalization.paymentToSupplier;
    }
  }

  String get adjustment {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.adjustment;
      case 'Marathi':
        return MarathiLocalization.adjustment;
      default:
        return EnglishLocalization.adjustment;
    }
  }

  String get viewSupplierLedger {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.viewSupplierLedger;
      case 'Marathi':
        return MarathiLocalization.viewSupplierLedger;
      default:
        return EnglishLocalization.viewSupplierLedger;
    }
  }

  String cannotExceedPendingPayable(String amount) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cannotExceedPendingPayable(amount);
      case 'Marathi':
        return MarathiLocalization.cannotExceedPendingPayable(amount);
      default:
        return EnglishLocalization.cannotExceedPendingPayable(amount);
    }
  }

  String cannotExceedPending(String amount) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cannotExceedPending(amount);
      case 'Marathi':
        return MarathiLocalization.cannotExceedPending(amount);
      default:
        return EnglishLocalization.cannotExceedPending(amount);
    }
  }

  String cannotExceedMax(String amount) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.cannotExceedMax(amount);
      case 'Marathi':
        return MarathiLocalization.cannotExceedMax(amount);
      default:
        return EnglishLocalization.cannotExceedMax(amount);
    }
  }

  String get employeeLoginLimitTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.employeeLoginLimitTitle;
      case 'Marathi':
        return MarathiLocalization.employeeLoginLimitTitle;
      default:
        return EnglishLocalization.employeeLoginLimitTitle;
    }
  }

  String employeeLoginLimitMessage(int limit, String phone) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.employeeLoginLimitMessage(limit, phone);
      case 'Marathi':
        return MarathiLocalization.employeeLoginLimitMessage(limit, phone);
      default:
        return EnglishLocalization.employeeLoginLimitMessage(limit, phone);
    }
  }

  String get employeeLoginLimitOk {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.employeeLoginLimitOk;
      case 'Marathi':
        return MarathiLocalization.employeeLoginLimitOk;
      default:
        return EnglishLocalization.employeeLoginLimitOk;
    }
  }

  String get employeeTokenTitle => _tokenText(
        EnglishLocalization.employeeTokenTitle,
        HindiLocalization.employeeTokenTitle,
        MarathiLocalization.employeeTokenTitle,
      );

  String get employeeTokenSubtitle => _tokenText(
        EnglishLocalization.employeeTokenSubtitle,
        HindiLocalization.employeeTokenSubtitle,
        MarathiLocalization.employeeTokenSubtitle,
      );

  String get enableEmployeeToken => _tokenText(
        EnglishLocalization.enableEmployeeToken,
        HindiLocalization.enableEmployeeToken,
        MarathiLocalization.enableEmployeeToken,
      );

  String get enableEmployeeTokenSubtitle => _tokenText(
        EnglishLocalization.enableEmployeeTokenSubtitle,
        HindiLocalization.enableEmployeeTokenSubtitle,
        MarathiLocalization.enableEmployeeTokenSubtitle,
      );

  String get employeeTokenAmount => _tokenText(
        EnglishLocalization.employeeTokenAmount,
        HindiLocalization.employeeTokenAmount,
        MarathiLocalization.employeeTokenAmount,
      );

  String get employeeTokenQty => _tokenText(
        EnglishLocalization.employeeTokenQty,
        HindiLocalization.employeeTokenQty,
        MarathiLocalization.employeeTokenQty,
      );

  String employeeTokenRateHint(String amount, String qty) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.employeeTokenRateHint(amount, qty);
      case 'Marathi':
        return MarathiLocalization.employeeTokenRateHint(amount, qty);
      default:
        return EnglishLocalization.employeeTokenRateHint(amount, qty);
    }
  }

  String get customerQrDisplay => _tokenText(
        EnglishLocalization.customerQrDisplay,
        HindiLocalization.customerQrDisplay,
        MarathiLocalization.customerQrDisplay,
      );

  String get customerQrDisplaySubtitle => _tokenText(
        EnglishLocalization.customerQrDisplaySubtitle,
        HindiLocalization.customerQrDisplaySubtitle,
        MarathiLocalization.customerQrDisplaySubtitle,
      );

  String get customerQrDisplayPairHint => _tokenText(
        EnglishLocalization.customerQrDisplayPairHint,
        HindiLocalization.customerQrDisplayPairHint,
        MarathiLocalization.customerQrDisplayPairHint,
      );

  String get customerQrDisplayConnected => _tokenText(
        EnglishLocalization.customerQrDisplayConnected,
        HindiLocalization.customerQrDisplayConnected,
        MarathiLocalization.customerQrDisplayConnected,
      );

  String get customerQrDisplayWaiting => _tokenText(
        EnglishLocalization.customerQrDisplayWaiting,
        HindiLocalization.customerQrDisplayWaiting,
        MarathiLocalization.customerQrDisplayWaiting,
      );

  String get customerQrDisplayNotPaired => _tokenText(
        EnglishLocalization.customerQrDisplayNotPaired,
        HindiLocalization.customerQrDisplayNotPaired,
        MarathiLocalization.customerQrDisplayNotPaired,
      );

  String get customerQrDisplayUnpair => _tokenText(
        EnglishLocalization.customerQrDisplayUnpair,
        HindiLocalization.customerQrDisplayUnpair,
        MarathiLocalization.customerQrDisplayUnpair,
      );

  String get customerQrDisplayUnpaired => _tokenText(
        EnglishLocalization.customerQrDisplayUnpaired,
        HindiLocalization.customerQrDisplayUnpaired,
        MarathiLocalization.customerQrDisplayUnpaired,
      );

  String get remoteQr => _tokenText(
        EnglishLocalization.remoteQr,
        HindiLocalization.remoteQr,
        MarathiLocalization.remoteQr,
      );

  String get remoteQrSubtitle => _tokenText(
        EnglishLocalization.remoteQrSubtitle,
        HindiLocalization.remoteQrSubtitle,
        MarathiLocalization.remoteQrSubtitle,
      );

  String get enableRemoteQr => _tokenText(
        EnglishLocalization.enableRemoteQr,
        HindiLocalization.enableRemoteQr,
        MarathiLocalization.enableRemoteQr,
      );

  String get enableRemoteQrSubtitle => _tokenText(
        EnglishLocalization.enableRemoteQrSubtitle,
        HindiLocalization.enableRemoteQrSubtitle,
        MarathiLocalization.enableRemoteQrSubtitle,
      );

  String get remoteQrScanHint => _tokenText(
        EnglishLocalization.remoteQrScanHint,
        HindiLocalization.remoteQrScanHint,
        MarathiLocalization.remoteQrScanHint,
      );

  String get remoteQrConnected => _tokenText(
        EnglishLocalization.remoteQrConnected,
        HindiLocalization.remoteQrConnected,
        MarathiLocalization.remoteQrConnected,
      );

  String get remoteQrWaiting => _tokenText(
        EnglishLocalization.remoteQrWaiting,
        HindiLocalization.remoteQrWaiting,
        MarathiLocalization.remoteQrWaiting,
      );

  String get remoteQrUnpair => _tokenText(
        EnglishLocalization.remoteQrUnpair,
        HindiLocalization.remoteQrUnpair,
        MarathiLocalization.remoteQrUnpair,
      );

  String get remoteQrUnpaired => _tokenText(
        EnglishLocalization.remoteQrUnpaired,
        HindiLocalization.remoteQrUnpaired,
        MarathiLocalization.remoteQrUnpaired,
      );

  String get remoteQrPairTitle => _tokenText(
        EnglishLocalization.remoteQrPairTitle,
        HindiLocalization.remoteQrPairTitle,
        MarathiLocalization.remoteQrPairTitle,
      );

  String get remoteQrShowPairingQr => _tokenText(
        EnglishLocalization.remoteQrShowPairingQr,
        HindiLocalization.remoteQrShowPairingQr,
        MarathiLocalization.remoteQrShowPairingQr,
      );

  String get remoteQrHelp => _tokenText(
        EnglishLocalization.remoteQrHelp,
        HindiLocalization.remoteQrHelp,
        MarathiLocalization.remoteQrHelp,
      );

  String get remoteQrHelpTitle => _tokenText(
        EnglishLocalization.remoteQrHelpTitle,
        HindiLocalization.remoteQrHelpTitle,
        MarathiLocalization.remoteQrHelpTitle,
      );

  String get remoteQrHelpMessage => _tokenText(
        EnglishLocalization.remoteQrHelpMessage,
        HindiLocalization.remoteQrHelpMessage,
        MarathiLocalization.remoteQrHelpMessage,
      );

  String get remoteQrDownloadAgent => _tokenText(
        EnglishLocalization.remoteQrDownloadAgent,
        HindiLocalization.remoteQrDownloadAgent,
        MarathiLocalization.remoteQrDownloadAgent,
      );

  String get remoteQrPlayStoreFailed => _tokenText(
        EnglishLocalization.remoteQrPlayStoreFailed,
        HindiLocalization.remoteQrPlayStoreFailed,
        MarathiLocalization.remoteQrPlayStoreFailed,
      );

  String get notifications {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notifications;
      case 'Marathi':
        return MarathiLocalization.notifications;
      default:
        return EnglishLocalization.notifications;
    }
  }

  String get remoteQrInternet => _tokenText(
        EnglishLocalization.remoteQrInternet,
        HindiLocalization.remoteQrInternet,
        MarathiLocalization.remoteQrInternet,
      );

  String get notificationsSubtitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationsSubtitle;
      case 'Marathi':
        return MarathiLocalization.notificationsSubtitle;
      default:
        return EnglishLocalization.notificationsSubtitle;
    }
  }

  String get notificationsOff {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationsOff;
      case 'Marathi':
        return MarathiLocalization.notificationsOff;
      default:
        return EnglishLocalization.notificationsOff;
    }
  }

  String get notificationsOffHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationsOffHint;
      case 'Marathi':
        return MarathiLocalization.notificationsOffHint;
      default:
        return EnglishLocalization.notificationsOffHint;
    }
  }

  String get turnOn {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.turnOn;
      case 'Marathi':
        return MarathiLocalization.turnOn;
      default:
        return EnglishLocalization.turnOn;
    }
  }

  String get notNow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notNow;
      case 'Marathi':
        return MarathiLocalization.notNow;
      default:
        return EnglishLocalization.notNow;
    }
  }

  String get orderReminders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderReminders;
      case 'Marathi':
        return MarathiLocalization.orderReminders;
      default:
        return EnglishLocalization.orderReminders;
    }
  }

  String get remindDayBefore {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.remindDayBefore;
      case 'Marathi':
        return MarathiLocalization.remindDayBefore;
      default:
        return EnglishLocalization.remindDayBefore;
    }
  }

  String get remindDayBeforeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.remindDayBeforeHint;
      case 'Marathi':
        return MarathiLocalization.remindDayBeforeHint;
      default:
        return EnglishLocalization.remindDayBeforeHint;
    }
  }

  String get remindSameDay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.remindSameDay;
      case 'Marathi':
        return MarathiLocalization.remindSameDay;
      default:
        return EnglishLocalization.remindSameDay;
    }
  }

  String get remindSameDayHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.remindSameDayHint;
      case 'Marathi':
        return MarathiLocalization.remindSameDayHint;
      default:
        return EnglishLocalization.remindSameDayHint;
    }
  }

  String get reminderTime {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reminderTime;
      case 'Marathi':
        return MarathiLocalization.reminderTime;
      default:
        return EnglishLocalization.reminderTime;
    }
  }

  String get reminderTimeHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.reminderTimeHint;
      case 'Marathi':
        return MarathiLocalization.reminderTimeHint;
      default:
        return EnglishLocalization.reminderTimeHint;
    }
  }

  String get lowStockAlerts {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStockAlerts;
      case 'Marathi':
        return MarathiLocalization.lowStockAlerts;
      default:
        return EnglishLocalization.lowStockAlerts;
    }
  }

  String get lowStockAlertsHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.lowStockAlertsHint;
      case 'Marathi':
        return MarathiLocalization.lowStockAlertsHint;
      default:
        return EnglishLocalization.lowStockAlertsHint;
    }
  }

  String get notificationsThisPhone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationsThisPhone;
      case 'Marathi':
        return MarathiLocalization.notificationsThisPhone;
      default:
        return EnglishLocalization.notificationsThisPhone;
    }
  }

  String get sendTestNotification {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.sendTestNotification;
      case 'Marathi':
        return MarathiLocalization.sendTestNotification;
      default:
        return EnglishLocalization.sendTestNotification;
    }
  }

  String get testNotificationBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.testNotificationBody;
      case 'Marathi':
        return MarathiLocalization.testNotificationBody;
      default:
        return EnglishLocalization.testNotificationBody;
    }
  }

  String get notificationPromptTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationPromptTitle;
      case 'Marathi':
        return MarathiLocalization.notificationPromptTitle;
      default:
        return EnglishLocalization.notificationPromptTitle;
    }
  }

  String get notificationPromptBody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.notificationPromptBody;
      case 'Marathi':
        return MarathiLocalization.notificationPromptBody;
      default:
        return EnglishLocalization.notificationPromptBody;
    }
  }

  String get orderTomorrow {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderTomorrow;
      case 'Marathi':
        return MarathiLocalization.orderTomorrow;
      default:
        return EnglishLocalization.orderTomorrow;
    }
  }

  String get orderToday {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.orderToday;
      case 'Marathi':
        return MarathiLocalization.orderToday;
      default:
        return EnglishLocalization.orderToday;
    }
  }

  String get timeToRestock {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.timeToRestock;
      case 'Marathi':
        return MarathiLocalization.timeToRestock;
      default:
        return EnglishLocalization.timeToRestock;
    }
  }

  String onlyStockLeft(String quantity) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.onlyStockLeft(quantity);
      case 'Marathi':
        return MarathiLocalization.onlyStockLeft(quantity);
      default:
        return EnglishLocalization.onlyStockLeft(quantity);
    }
  }

  String productsNeedRestock(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.productsNeedRestock(count);
      case 'Marathi':
        return MarathiLocalization.productsNeedRestock(count);
      default:
        return EnglishLocalization.productsNeedRestock(count);
    }
  }

  String _tokenText(String english, String hindi, String marathi) {
    switch (languageCode) {
      case 'Hindi':
        return hindi;
      case 'Marathi':
        return marathi;
      default:
        return english;
    }
  }

  // ── WhatsApp reminders ──

  String get waReminders {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReminders;
      case 'Marathi':
        return MarathiLocalization.waReminders;
      default:
        return EnglishLocalization.waReminders;
    }
  }

  String get waRemindersHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waRemindersHint;
      case 'Marathi':
        return MarathiLocalization.waRemindersHint;
      default:
        return EnglishLocalization.waRemindersHint;
    }
  }

  String waLeftThisMonth(int left) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waLeftThisMonth(left);
      case 'Marathi':
        return MarathiLocalization.waLeftThisMonth(left);
      default:
        return EnglishLocalization.waLeftThisMonth(left);
    }
  }

  String get waNotStarted {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNotStarted;
      case 'Marathi':
        return MarathiLocalization.waNotStarted;
      default:
        return EnglishLocalization.waNotStarted;
    }
  }

  String get waNotStartedHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNotStartedHint;
      case 'Marathi':
        return MarathiLocalization.waNotStartedHint;
      default:
        return EnglishLocalization.waNotStartedHint;
    }
  }

  String get waPaused {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waPaused;
      case 'Marathi':
        return MarathiLocalization.waPaused;
      default:
        return EnglishLocalization.waPaused;
    }
  }

  String get waPausedHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waPausedHint;
      case 'Marathi':
        return MarathiLocalization.waPausedHint;
      default:
        return EnglishLocalization.waPausedHint;
    }
  }

  String get waNoInternet {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoInternet;
      case 'Marathi':
        return MarathiLocalization.waNoInternet;
      default:
        return EnglishLocalization.waNoInternet;
    }
  }

  String get waNoInternetHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoInternetHint;
      case 'Marathi':
        return MarathiLocalization.waNoInternetHint;
      default:
        return EnglishLocalization.waNoInternetHint;
    }
  }

  String get waLoadFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waLoadFailed;
      case 'Marathi':
        return MarathiLocalization.waLoadFailed;
      default:
        return EnglishLocalization.waLoadFailed;
    }
  }

  String get waLoadFailedHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waLoadFailedHint;
      case 'Marathi':
        return MarathiLocalization.waLoadFailedHint;
      default:
        return EnglishLocalization.waLoadFailedHint;
    }
  }

  String get waNoAccess {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoAccess;
      case 'Marathi':
        return MarathiLocalization.waNoAccess;
      default:
        return EnglishLocalization.waNoAccess;
    }
  }

  String get waNoAccessHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoAccessHint;
      case 'Marathi':
        return MarathiLocalization.waNoAccessHint;
      default:
        return EnglishLocalization.waNoAccessHint;
    }
  }

  String get waHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waHistory;
      case 'Marathi':
        return MarathiLocalization.waHistory;
      default:
        return EnglishLocalization.waHistory;
    }
  }

  String get waSearch {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSearch;
      case 'Marathi':
        return MarathiLocalization.waSearch;
      default:
        return EnglishLocalization.waSearch;
    }
  }

  String get waNobody {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNobody;
      case 'Marathi':
        return MarathiLocalization.waNobody;
      default:
        return EnglishLocalization.waNobody;
    }
  }

  String get waNoHistory {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoHistory;
      case 'Marathi':
        return MarathiLocalization.waNoHistory;
      default:
        return EnglishLocalization.waNoHistory;
    }
  }

  String waSelected(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSelected(count);
      case 'Marathi':
        return MarathiLocalization.waSelected(count);
      default:
        return EnglishLocalization.waSelected(count);
    }
  }

  String get waAgreed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waAgreed;
      case 'Marathi':
        return MarathiLocalization.waAgreed;
      default:
        return EnglishLocalization.waAgreed;
    }
  }

  String get waNeedsAgreement {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNeedsAgreement;
      case 'Marathi':
        return MarathiLocalization.waNeedsAgreement;
      default:
        return EnglishLocalization.waNeedsAgreement;
    }
  }

  String get waNoMobile {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNoMobile;
      case 'Marathi':
        return MarathiLocalization.waNoMobile;
      default:
        return EnglishLocalization.waNoMobile;
    }
  }

  String get waNotSynced {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waNotSynced;
      case 'Marathi':
        return MarathiLocalization.waNotSynced;
      default:
        return EnglishLocalization.waNotSynced;
    }
  }

  String waSendTo(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSendTo(count);
      case 'Marathi':
        return MarathiLocalization.waSendTo(count);
      default:
        return EnglishLocalization.waSendTo(count);
    }
  }

  String get waSaveAgreement {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSaveAgreement;
      case 'Marathi':
        return MarathiLocalization.waSaveAgreement;
      default:
        return EnglishLocalization.waSaveAgreement;
    }
  }

  String waConfirmTitle(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waConfirmTitle(count);
      case 'Marathi':
        return MarathiLocalization.waConfirmTitle(count);
      default:
        return EnglishLocalization.waConfirmTitle(count);
    }
  }

  String waConfirmTotal(String amount) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waConfirmTotal(amount);
      case 'Marathi':
        return MarathiLocalization.waConfirmTotal(amount);
      default:
        return EnglishLocalization.waConfirmTotal(amount);
    }
  }

  String get waConfirmNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waConfirmNote;
      case 'Marathi':
        return MarathiLocalization.waConfirmNote;
      default:
        return EnglishLocalization.waConfirmNote;
    }
  }

  String waAgreementCheck(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waAgreementCheck(count);
      case 'Marathi':
        return MarathiLocalization.waAgreementCheck(count);
      default:
        return EnglishLocalization.waAgreementCheck(count);
    }
  }

  String get waAgreementRule {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waAgreementRule;
      case 'Marathi':
        return MarathiLocalization.waAgreementRule;
      default:
        return EnglishLocalization.waAgreementRule;
    }
  }

  String get waMessageText {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMessageText;
      case 'Marathi':
        return MarathiLocalization.waMessageText;
      default:
        return EnglishLocalization.waMessageText;
    }
  }

  String waMessagePreview(String name, String shop, String amount, String date, String phone) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMessagePreview(name, shop, amount, date, phone);
      case 'Marathi':
        return MarathiLocalization.waMessagePreview(name, shop, amount, date, phone);
      default:
        return EnglishLocalization.waMessagePreview(name, shop, amount, date, phone);
    }
  }

  String waStopFor(String name) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStopFor(name);
      case 'Marathi':
        return MarathiLocalization.waStopFor(name);
      default:
        return EnglishLocalization.waStopFor(name);
    }
  }

  String get waStopForHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStopForHint;
      case 'Marathi':
        return MarathiLocalization.waStopForHint;
      default:
        return EnglishLocalization.waStopForHint;
    }
  }

  String get waStop {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStop;
      case 'Marathi':
        return MarathiLocalization.waStop;
      default:
        return EnglishLocalization.waStop;
    }
  }

  String get waSchedule {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSchedule;
      case 'Marathi':
        return MarathiLocalization.waSchedule;
      default:
        return EnglishLocalization.waSchedule;
    }
  }

  String get waScheduleOff {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waScheduleOff;
      case 'Marathi':
        return MarathiLocalization.waScheduleOff;
      default:
        return EnglishLocalization.waScheduleOff;
    }
  }

  String get waWeekly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waWeekly;
      case 'Marathi':
        return MarathiLocalization.waWeekly;
      default:
        return EnglishLocalization.waWeekly;
    }
  }

  String get waMonthly {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMonthly;
      case 'Marathi':
        return MarathiLocalization.waMonthly;
      default:
        return EnglishLocalization.waMonthly;
    }
  }

  String get waDay {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waDay;
      case 'Marathi':
        return MarathiLocalization.waDay;
      default:
        return EnglishLocalization.waDay;
    }
  }

  /// Monday first.
  List<String> get waWeekdays {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waWeekdays;
      case 'Marathi':
        return MarathiLocalization.waWeekdays;
      default:
        return EnglishLocalization.waWeekdays;
    }
  }

  String get waDate {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waDate;
      case 'Marathi':
        return MarathiLocalization.waDate;
      default:
        return EnglishLocalization.waDate;
    }
  }

  String get waTime {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waTime;
      case 'Marathi':
        return MarathiLocalization.waTime;
      default:
        return EnglishLocalization.waTime;
    }
  }

  String get waMinimum {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMinimum;
      case 'Marathi':
        return MarathiLocalization.waMinimum;
      default:
        return EnglishLocalization.waMinimum;
    }
  }

  String get waMinimumHint {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMinimumHint;
      case 'Marathi':
        return MarathiLocalization.waMinimumHint;
      default:
        return EnglishLocalization.waMinimumHint;
    }
  }

  String get waMessageLanguage {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waMessageLanguage;
      case 'Marathi':
        return MarathiLocalization.waMessageLanguage;
      default:
        return EnglishLocalization.waMessageLanguage;
    }
  }

  String get waScheduleNote {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waScheduleNote;
      case 'Marathi':
        return MarathiLocalization.waScheduleNote;
      default:
        return EnglishLocalization.waScheduleNote;
    }
  }

  String get waScheduleSave {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waScheduleSave;
      case 'Marathi':
        return MarathiLocalization.waScheduleSave;
      default:
        return EnglishLocalization.waScheduleSave;
    }
  }

  String get waSaved {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSaved;
      case 'Marathi':
        return MarathiLocalization.waSaved;
      default:
        return EnglishLocalization.waSaved;
    }
  }

  String get waSaveFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waSaveFailed;
      case 'Marathi':
        return MarathiLocalization.waSaveFailed;
      default:
        return EnglishLocalization.waSaveFailed;
    }
  }

  String waResultSent(int count) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waResultSent(count);
      case 'Marathi':
        return MarathiLocalization.waResultSent(count);
      default:
        return EnglishLocalization.waResultSent(count);
    }
  }

  String get waResultNone {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waResultNone;
      case 'Marathi':
        return MarathiLocalization.waResultNone;
      default:
        return EnglishLocalization.waResultNone;
    }
  }

  String get waResultTitle {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waResultTitle;
      case 'Marathi':
        return MarathiLocalization.waResultTitle;
      default:
        return EnglishLocalization.waResultTitle;
    }
  }

  String waLastRun(String when, int sent, int left) {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waLastRun(when, sent, left);
      case 'Marathi':
        return MarathiLocalization.waLastRun(when, sent, left);
      default:
        return EnglishLocalization.waLastRun(when, sent, left);
    }
  }

  String get waUnknownResult {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waUnknownResult;
      case 'Marathi':
        return MarathiLocalization.waUnknownResult;
      default:
        return EnglishLocalization.waUnknownResult;
    }
  }

  String get waOutsideHours {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waOutsideHours;
      case 'Marathi':
        return MarathiLocalization.waOutsideHours;
      default:
        return EnglishLocalization.waOutsideHours;
    }
  }

  String get waShopDetails {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waShopDetails;
      case 'Marathi':
        return MarathiLocalization.waShopDetails;
      default:
        return EnglishLocalization.waShopDetails;
    }
  }

  String get waReasonNotSynced {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonNotSynced;
      case 'Marathi':
        return MarathiLocalization.waReasonNotSynced;
      default:
        return EnglishLocalization.waReasonNotSynced;
    }
  }

  String get waReasonNothingDue {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonNothingDue;
      case 'Marathi':
        return MarathiLocalization.waReasonNothingDue;
      default:
        return EnglishLocalization.waReasonNothingDue;
    }
  }

  String get waReasonMinimum {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonMinimum;
      case 'Marathi':
        return MarathiLocalization.waReasonMinimum;
      default:
        return EnglishLocalization.waReasonMinimum;
    }
  }

  String get waReasonStopped {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonStopped;
      case 'Marathi':
        return MarathiLocalization.waReasonStopped;
      default:
        return EnglishLocalization.waReasonStopped;
    }
  }

  String get waReasonToday {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonToday;
      case 'Marathi':
        return MarathiLocalization.waReasonToday;
      default:
        return EnglishLocalization.waReasonToday;
    }
  }

  String get waReasonMonthLimit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonMonthLimit;
      case 'Marathi':
        return MarathiLocalization.waReasonMonthLimit;
      default:
        return EnglishLocalization.waReasonMonthLimit;
    }
  }

  String get waReasonDayLimit {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonDayLimit;
      case 'Marathi':
        return MarathiLocalization.waReasonDayLimit;
      default:
        return EnglishLocalization.waReasonDayLimit;
    }
  }

  String get waReasonService {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonService;
      case 'Marathi':
        return MarathiLocalization.waReasonService;
      default:
        return EnglishLocalization.waReasonService;
    }
  }

  String get waReasonFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waReasonFailed;
      case 'Marathi':
        return MarathiLocalization.waReasonFailed;
      default:
        return EnglishLocalization.waReasonFailed;
    }
  }

  String get waStatusSending {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusSending;
      case 'Marathi':
        return MarathiLocalization.waStatusSending;
      default:
        return EnglishLocalization.waStatusSending;
    }
  }

  String get waStatusUnknown {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusUnknown;
      case 'Marathi':
        return MarathiLocalization.waStatusUnknown;
      default:
        return EnglishLocalization.waStatusUnknown;
    }
  }

  String get waStatusSent {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusSent;
      case 'Marathi':
        return MarathiLocalization.waStatusSent;
      default:
        return EnglishLocalization.waStatusSent;
    }
  }

  String get waStatusDelivered {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusDelivered;
      case 'Marathi':
        return MarathiLocalization.waStatusDelivered;
      default:
        return EnglishLocalization.waStatusDelivered;
    }
  }

  String get waStatusRead {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusRead;
      case 'Marathi':
        return MarathiLocalization.waStatusRead;
      default:
        return EnglishLocalization.waStatusRead;
    }
  }

  String get waStatusFailed {
    switch (languageCode) {
      case 'Hindi':
        return HindiLocalization.waStatusFailed;
      case 'Marathi':
        return MarathiLocalization.waStatusFailed;
      default:
        return EnglishLocalization.waStatusFailed;
    }
  }

  String get resetIntro => _tokenText(
        EnglishLocalization.resetIntro,
        HindiLocalization.resetIntro,
        MarathiLocalization.resetIntro,
      );

  String get resetSendCode => _tokenText(
        EnglishLocalization.resetSendCode,
        HindiLocalization.resetSendCode,
        MarathiLocalization.resetSendCode,
      );

  String get resetNewPasswordTitle => _tokenText(
        EnglishLocalization.resetNewPasswordTitle,
        HindiLocalization.resetNewPasswordTitle,
        MarathiLocalization.resetNewPasswordTitle,
      );

  String get resetCodeSent => _tokenText(
        EnglishLocalization.resetCodeSent,
        HindiLocalization.resetCodeSent,
        MarathiLocalization.resetCodeSent,
      );

  String get resetCodeWrong => _tokenText(
        EnglishLocalization.resetCodeWrong,
        HindiLocalization.resetCodeWrong,
        MarathiLocalization.resetCodeWrong,
      );

  String get resetPasswordAction => _tokenText(
        EnglishLocalization.resetPasswordAction,
        HindiLocalization.resetPasswordAction,
        MarathiLocalization.resetPasswordAction,
      );

  String get resetOtherDevices => _tokenText(
        EnglishLocalization.resetOtherDevices,
        HindiLocalization.resetOtherDevices,
        MarathiLocalization.resetOtherDevices,
      );

  String get resetUseLink => _tokenText(
        EnglishLocalization.resetUseLink,
        HindiLocalization.resetUseLink,
        MarathiLocalization.resetUseLink,
      );

  String get resetCheckEmail => _tokenText(
        EnglishLocalization.resetCheckEmail,
        HindiLocalization.resetCheckEmail,
        MarathiLocalization.resetCheckEmail,
      );

  String get resetLinkSent => _tokenText(
        EnglishLocalization.resetLinkSent,
        HindiLocalization.resetLinkSent,
        MarathiLocalization.resetLinkSent,
      );

  String get resetLinkSteps => _tokenText(
        EnglishLocalization.resetLinkSteps,
        HindiLocalization.resetLinkSteps,
        MarathiLocalization.resetLinkSteps,
      );

  String get resetSendAgain => _tokenText(
        EnglishLocalization.resetSendAgain,
        HindiLocalization.resetSendAgain,
        MarathiLocalization.resetSendAgain,
      );

  String get resetChangeEmail => _tokenText(
        EnglishLocalization.resetChangeEmail,
        HindiLocalization.resetChangeEmail,
        MarathiLocalization.resetChangeEmail,
      );

  String get resetDone => _tokenText(
        EnglishLocalization.resetDone,
        HindiLocalization.resetDone,
        MarathiLocalization.resetDone,
      );

  String get resetTooMany => _tokenText(
        EnglishLocalization.resetTooMany,
        HindiLocalization.resetTooMany,
        MarathiLocalization.resetTooMany,
      );

  String get resetNoInternet => _tokenText(
        EnglishLocalization.resetNoInternet,
        HindiLocalization.resetNoInternet,
        MarathiLocalization.resetNoInternet,
      );

  String get resetFailed => _tokenText(
        EnglishLocalization.resetFailed,
        HindiLocalization.resetFailed,
        MarathiLocalization.resetFailed,
      );

  String get emailOrContact => _tokenText(
        EnglishLocalization.emailOrContact,
        HindiLocalization.emailOrContact,
        MarathiLocalization.emailOrContact,
      );

  String get emailOrContactInvalid => _tokenText(
        EnglishLocalization.emailOrContactInvalid,
        HindiLocalization.emailOrContactInvalid,
        MarathiLocalization.emailOrContactInvalid,
      );

  String get contactLoginWrong => _tokenText(
        EnglishLocalization.contactLoginWrong,
        HindiLocalization.contactLoginWrong,
        MarathiLocalization.contactLoginWrong,
      );

  String get contactLoginUseEmail => _tokenText(
        EnglishLocalization.contactLoginUseEmail,
        HindiLocalization.contactLoginUseEmail,
        MarathiLocalization.contactLoginUseEmail,
      );

  String get signupStep => _tokenText(
        EnglishLocalization.signupStep,
        HindiLocalization.signupStep,
        MarathiLocalization.signupStep,
      );

  String get signupAboutYou => _tokenText(
        EnglishLocalization.signupAboutYou,
        HindiLocalization.signupAboutYou,
        MarathiLocalization.signupAboutYou,
      );

  String get signupLoginDetails => _tokenText(
        EnglishLocalization.signupLoginDetails,
        HindiLocalization.signupLoginDetails,
        MarathiLocalization.signupLoginDetails,
      );

  String get signupContinue => _tokenText(
        EnglishLocalization.signupContinue,
        HindiLocalization.signupContinue,
        MarathiLocalization.signupContinue,
      );

  String get signupEmailNote => _tokenText(
        EnglishLocalization.signupEmailNote,
        HindiLocalization.signupEmailNote,
        MarathiLocalization.signupEmailNote,
      );

  String get signupEmailInUse => _tokenText(
        EnglishLocalization.signupEmailInUse,
        HindiLocalization.signupEmailInUse,
        MarathiLocalization.signupEmailInUse,
      );

  String get signupFailed => _tokenText(
        EnglishLocalization.signupFailed,
        HindiLocalization.signupFailed,
        MarathiLocalization.signupFailed,
      );

  String get passwordWeak => _tokenText(
        EnglishLocalization.passwordWeak,
        HindiLocalization.passwordWeak,
        MarathiLocalization.passwordWeak,
      );

  String get passwordGood => _tokenText(
        EnglishLocalization.passwordGood,
        HindiLocalization.passwordGood,
        MarathiLocalization.passwordGood,
      );

  String get passwordStrong => _tokenText(
        EnglishLocalization.passwordStrong,
        HindiLocalization.passwordStrong,
        MarathiLocalization.passwordStrong,
      );

  String get openingYourShop => _tokenText(
    EnglishLocalization.openingYourShop,
    HindiLocalization.openingYourShop,
    MarathiLocalization.openingYourShop,
  );

  String get navPurchasing => _tokenText(
    EnglishLocalization.navPurchasing,
    HindiLocalization.navPurchasing,
    MarathiLocalization.navPurchasing,
  );

  String get navBusiness => _tokenText(
    EnglishLocalization.navBusiness,
    HindiLocalization.navBusiness,
    MarathiLocalization.navBusiness,
  );

  String get newBillTitle => _tokenText(
    EnglishLocalization.newBillTitle,
    HindiLocalization.newBillTitle,
    MarathiLocalization.newBillTitle,
  );

  String get billSearchHint => _tokenText(
    EnglishLocalization.billSearchHint,
    HindiLocalization.billSearchHint,
    MarathiLocalization.billSearchHint,
  );

  String get scanBarcodeAction => _tokenText(
    EnglishLocalization.scanBarcodeAction,
    HindiLocalization.scanBarcodeAction,
    MarathiLocalization.scanBarcodeAction,
  );

  String get addItemAction => _tokenText(
    EnglishLocalization.addItemAction,
    HindiLocalization.addItemAction,
    MarathiLocalization.addItemAction,
  );

  String get clearItemsAction => _tokenText(
    EnglishLocalization.clearItemsAction,
    HindiLocalization.clearItemsAction,
    MarathiLocalization.clearItemsAction,
  );

  String get scanFirstItem => _tokenText(
    EnglishLocalization.scanFirstItem,
    HindiLocalization.scanFirstItem,
    MarathiLocalization.scanFirstItem,
  );

  String get scannerReady => _tokenText(
    EnglishLocalization.scannerReady,
    HindiLocalization.scannerReady,
    MarathiLocalization.scannerReady,
  );

  String get scannerClickFirst => _tokenText(
    EnglishLocalization.scannerClickFirst,
    HindiLocalization.scannerClickFirst,
    MarathiLocalization.scannerClickFirst,
  );

  String get findExistingCustomer => _tokenText(
    EnglishLocalization.findExistingCustomer,
    HindiLocalization.findExistingCustomer,
    MarathiLocalization.findExistingCustomer,
  );

  String get nameOrPhoneHint => _tokenText(
    EnglishLocalization.nameOrPhoneHint,
    HindiLocalization.nameOrPhoneHint,
    MarathiLocalization.nameOrPhoneHint,
  );

  String get requiredLabel => _tokenText(
    EnglishLocalization.requiredLabel,
    HindiLocalization.requiredLabel,
    MarathiLocalization.requiredLabel,
  );

  String get prescriptionTitle => _tokenText(
    EnglishLocalization.prescriptionTitle,
    HindiLocalization.prescriptionTitle,
    MarathiLocalization.prescriptionTitle,
  );

  String get billSummaryTitle => _tokenText(
    EnglishLocalization.billSummaryTitle,
    HindiLocalization.billSummaryTitle,
    MarathiLocalization.billSummaryTitle,
  );

  String get serviceChargeAction => _tokenText(
    EnglishLocalization.serviceChargeAction,
    HindiLocalization.serviceChargeAction,
    MarathiLocalization.serviceChargeAction,
  );

  String get cashReceivedLabel => _tokenText(
    EnglishLocalization.cashReceivedLabel,
    HindiLocalization.cashReceivedLabel,
    MarathiLocalization.cashReceivedLabel,
  );

  String get changeToReturn => _tokenText(
    EnglishLocalization.changeToReturn,
    HindiLocalization.changeToReturn,
    MarathiLocalization.changeToReturn,
  );

  String get cashStillDue => _tokenText(
    EnglishLocalization.cashStillDue,
    HindiLocalization.cashStillDue,
    MarathiLocalization.cashStillDue,
  );

  String get addItemToPrint => _tokenText(
    EnglishLocalization.addItemToPrint,
    HindiLocalization.addItemToPrint,
    MarathiLocalization.addItemToPrint,
  );

  String get printBillAction => _tokenText(
    EnglishLocalization.printBillAction,
    HindiLocalization.printBillAction,
    MarathiLocalization.printBillAction,
  );

  String get showPaymentQr => _tokenText(
    EnglishLocalization.showPaymentQr,
    HindiLocalization.showPaymentQr,
    MarathiLocalization.showPaymentQr,
  );

  String get billReportAction => _tokenText(
    EnglishLocalization.billReportAction,
    HindiLocalization.billReportAction,
    MarathiLocalization.billReportAction,
  );

  String get collapseMenu => _tokenText(
    EnglishLocalization.collapseMenu,
    HindiLocalization.collapseMenu,
    MarathiLocalization.collapseMenu,
  );

  String get expandMenu => _tokenText(
    EnglishLocalization.expandMenu,
    HindiLocalization.expandMenu,
    MarathiLocalization.expandMenu,
  );

  String get accountMenu => _tokenText(
    EnglishLocalization.accountMenu,
    HindiLocalization.accountMenu,
    MarathiLocalization.accountMenu,
  );

  String get employees => _tokenText(
    EnglishLocalization.employees,
    HindiLocalization.employees,
    MarathiLocalization.employees,
  );

  String get manageStaffAccess => _tokenText(
    EnglishLocalization.manageStaffAccess,
    HindiLocalization.manageStaffAccess,
    MarathiLocalization.manageStaffAccess,
  );

  String get addExpense => _tokenText(
    EnglishLocalization.addExpense,
    HindiLocalization.addExpense,
    MarathiLocalization.addExpense,
  );

  String get addEmployee => _tokenText(
    EnglishLocalization.addEmployee,
    HindiLocalization.addEmployee,
    MarathiLocalization.addEmployee,
  );

  String get reportsForEveryModule => _tokenText(
    EnglishLocalization.reportsForEveryModule,
    HindiLocalization.reportsForEveryModule,
    MarathiLocalization.reportsForEveryModule,
  );

  String get allSuppliers => _tokenText(
    EnglishLocalization.allSuppliers,
    HindiLocalization.allSuppliers,
    MarathiLocalization.allSuppliers,
  );

  String get compactRows => _tokenText(
    EnglishLocalization.compactRows,
    HindiLocalization.compactRows,
    MarathiLocalization.compactRows,
  );

  String get tableColumns => _tokenText(
    EnglishLocalization.tableColumns,
    HindiLocalization.tableColumns,
    MarathiLocalization.tableColumns,
  );

  String get syncColumn => _tokenText(
    EnglishLocalization.syncColumn,
    HindiLocalization.syncColumn,
    MarathiLocalization.syncColumn,
  );

  String get searchProductOrCompany => _tokenText(
    EnglishLocalization.searchProductOrCompany,
    HindiLocalization.searchProductOrCompany,
    MarathiLocalization.searchProductOrCompany,
  );

  String showingPurchases(int shown, int total) => _tokenText(
    EnglishLocalization.showingPurchases(shown, total),
    HindiLocalization.showingPurchases(shown, total),
    MarathiLocalization.showingPurchases(shown, total),
  );

  String purchasesSelected(int count) => _tokenText(
    EnglishLocalization.purchasesSelected(count),
    HindiLocalization.purchasesSelected(count),
    MarathiLocalization.purchasesSelected(count),
  );

  String pageOfPages(int page, int pages) => _tokenText(
    EnglishLocalization.pageOfPages(page, pages),
    HindiLocalization.pageOfPages(page, pages),
    MarathiLocalization.pageOfPages(page, pages),
  );

  String get tableActions => _tokenText(
    EnglishLocalization.tableActions,
    HindiLocalization.tableActions,
    MarathiLocalization.tableActions,
  );

  String get tableTitle => _tokenText(
    EnglishLocalization.tableTitle,
    HindiLocalization.tableTitle,
    MarathiLocalization.tableTitle,
  );

  String get tableType => _tokenText(
    EnglishLocalization.tableType,
    HindiLocalization.tableType,
    MarathiLocalization.tableType,
  );

  String get tableStatus => _tokenText(
    EnglishLocalization.tableStatus,
    HindiLocalization.tableStatus,
    MarathiLocalization.tableStatus,
  );

  String get tableDue => _tokenText(
    EnglishLocalization.tableDue,
    HindiLocalization.tableDue,
    MarathiLocalization.tableDue,
  );

  String get tableAdvance => _tokenText(
    EnglishLocalization.tableAdvance,
    HindiLocalization.tableAdvance,
    MarathiLocalization.tableAdvance,
  );

  String get tableAddedOn => _tokenText(
    EnglishLocalization.tableAddedOn,
    HindiLocalization.tableAddedOn,
    MarathiLocalization.tableAddedOn,
  );

  String get paymentType => _tokenText(
    EnglishLocalization.paymentType,
    HindiLocalization.paymentType,
    MarathiLocalization.paymentType,
  );

  String get changePaymentType => _tokenText(
    EnglishLocalization.changePaymentType,
    HindiLocalization.changePaymentType,
    MarathiLocalization.changePaymentType,
  );

  String get paymentTypeNote => _tokenText(
    EnglishLocalization.paymentTypeNote,
    HindiLocalization.paymentTypeNote,
    MarathiLocalization.paymentTypeNote,
  );

  String get paymentTypeChanged => _tokenText(
    EnglishLocalization.paymentTypeChanged,
    HindiLocalization.paymentTypeChanged,
    MarathiLocalization.paymentTypeChanged,
  );

  String get paymentTypeFailed => _tokenText(
    EnglishLocalization.paymentTypeFailed,
    HindiLocalization.paymentTypeFailed,
    MarathiLocalization.paymentTypeFailed,
  );

  String get allPayments => _tokenText(
    EnglishLocalization.allPayments,
    HindiLocalization.allPayments,
    MarathiLocalization.allPayments,
  );

  String get payTypeCash => _tokenText(
    EnglishLocalization.payTypeCash,
    HindiLocalization.payTypeCash,
    MarathiLocalization.payTypeCash,
  );

  String get payTypeCard => _tokenText(
    EnglishLocalization.payTypeCard,
    HindiLocalization.payTypeCard,
    MarathiLocalization.payTypeCard,
  );

  String get payTypeOnline => _tokenText(
    EnglishLocalization.payTypeOnline,
    HindiLocalization.payTypeOnline,
    MarathiLocalization.payTypeOnline,
  );

  String get payTypeCheque => _tokenText(
    EnglishLocalization.payTypeCheque,
    HindiLocalization.payTypeCheque,
    MarathiLocalization.payTypeCheque,
  );

  String get payTypeOther => _tokenText(
    EnglishLocalization.payTypeOther,
    HindiLocalization.payTypeOther,
    MarathiLocalization.payTypeOther,
  );

  String get payTypeNotPaid => _tokenText(
    EnglishLocalization.payTypeNotPaid,
    HindiLocalization.payTypeNotPaid,
    MarathiLocalization.payTypeNotPaid,
  );

  String get changeThisBill => _tokenText(
    EnglishLocalization.changeThisBill,
    HindiLocalization.changeThisBill,
    MarathiLocalization.changeThisBill,
  );

  String get salesReturnHint => _tokenText(
    EnglishLocalization.salesReturnHint,
    HindiLocalization.salesReturnHint,
    MarathiLocalization.salesReturnHint,
  );

  String get swapItemHint => _tokenText(
    EnglishLocalization.swapItemHint,
    HindiLocalization.swapItemHint,
    MarathiLocalization.swapItemHint,
  );

  String billItemCount(int products, String units) => _tokenText(
    EnglishLocalization.billItemCount(products, units),
    HindiLocalization.billItemCount(products, units),
    MarathiLocalization.billItemCount(products, units),
  );

  String get scanBill => _tokenText(
    EnglishLocalization.scanBill,
    HindiLocalization.scanBill,
    MarathiLocalization.scanBill,
  );

  String get scanBillHint => _tokenText(
    EnglishLocalization.scanBillHint,
    HindiLocalization.scanBillHint,
    MarathiLocalization.scanBillHint,
  );

  String get billCode => _tokenText(
    EnglishLocalization.billCode,
    HindiLocalization.billCode,
    MarathiLocalization.billCode,
  );

  String get billCodeNotFound => _tokenText(
    EnglishLocalization.billCodeNotFound,
    HindiLocalization.billCodeNotFound,
    MarathiLocalization.billCodeNotFound,
  );

  String get billCodeSeveral => _tokenText(
    EnglishLocalization.billCodeSeveral,
    HindiLocalization.billCodeSeveral,
    MarathiLocalization.billCodeSeveral,
  );

  String get billScanNoCamera => _tokenText(
    EnglishLocalization.billScanNoCamera,
    HindiLocalization.billScanNoCamera,
    MarathiLocalization.billScanNoCamera,
  );

  String get openBill => _tokenText(
    EnglishLocalization.openBill,
    HindiLocalization.openBill,
    MarathiLocalization.openBill,
  );

  String showingRows(int shown, int total) => _tokenText(
    EnglishLocalization.showingRows(shown, total),
    HindiLocalization.showingRows(shown, total),
    MarathiLocalization.showingRows(shown, total),
  );

  String get tableInactive => _tokenText(
    EnglishLocalization.tableInactive,
    HindiLocalization.tableInactive,
    MarathiLocalization.tableInactive,
  );

  String get tablePay => _tokenText(
    EnglishLocalization.tablePay,
    HindiLocalization.tablePay,
    MarathiLocalization.tablePay,
  );

  String get tableCollect => _tokenText(
    EnglishLocalization.tableCollect,
    HindiLocalization.tableCollect,
    MarathiLocalization.tableCollect,
  );

  String get tableInvoice => _tokenText(
    EnglishLocalization.tableInvoice,
    HindiLocalization.tableInvoice,
    MarathiLocalization.tableInvoice,
  );

  String get tableMore => _tokenText(
    EnglishLocalization.tableMore,
    HindiLocalization.tableMore,
    MarathiLocalization.tableMore,
  );

  String get tableReason => _tokenText(
    EnglishLocalization.tableReason,
    HindiLocalization.tableReason,
    MarathiLocalization.tableReason,
  );

  String get tableNumber => _tokenText(
    EnglishLocalization.tableNumber,
    HindiLocalization.tableNumber,
    MarathiLocalization.tableNumber,
  );

  String get tablePaidTo => _tokenText(
    EnglishLocalization.tablePaidTo,
    HindiLocalization.tablePaidTo,
    MarathiLocalization.tablePaidTo,
  );
}
