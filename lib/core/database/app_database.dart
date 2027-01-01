import 'package:drift/drift.dart';

import 'database_executor.dart';

part 'app_database.g.dart';

@DataClassName('CompanyRecord')
class CompanyRecords extends Table {
  @override
  String get tableName => 'companies';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get companyName => text()();
  TextColumn get companyCode => text().withDefault(const Constant(''))();
  TextColumn get gstCode => text().withDefault(const Constant(''))();
  TextColumn get contact => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get email => text().withDefault(const Constant(''))();
  TextColumn get contactPerson => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('CustomerRecord')
class CustomerRecords extends Table {
  @override
  String get tableName => 'customers';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get mobile => text()();
  TextColumn get address => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get gstin => text().nullable()();
  // Date only, stored as 'yyyy-MM-dd' (no timezone shifts).
  TextColumn get birthDate => text().nullable()();
  RealColumn get currentPendingAmount =>
      real().withDefault(const Constant(0))();
  RealColumn get totalPurchases => real().withDefault(const Constant(0))();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('SupplierRecord')
class SupplierRecords extends Table {
  @override
  String get tableName => 'suppliers';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get firstName => text()();
  TextColumn get middleName => text().withDefault(const Constant(''))();
  TextColumn get lastName => text().withDefault(const Constant(''))();
  /// Person to talk to at the agency; the name columns hold the agency name.
  TextColumn get contactPerson => text().withDefault(const Constant(''))();
  TextColumn get supplierCode => text().withDefault(const Constant(''))();
  TextColumn get contact => text()();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get email => text().withDefault(const Constant(''))();
  TextColumn get gstNumber => text().withDefault(const Constant(''))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  /// Pending amount owed to supplier (payable). Ledger-owned; default 0.
  RealColumn get pendingPayable => real().withDefault(const Constant(0))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('ProductRecord')
class ProductRecords extends Table {
  @override
  String get tableName => 'products';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  IntColumn get indexNo => integer().withDefault(const Constant(0))();
  TextColumn get name => text()();
  TextColumn get companyName => text().withDefault(const Constant(''))();
  TextColumn get category => text().withDefault(const Constant(''))();
  TextColumn get barcode => text().nullable()();
  RealColumn get purchasePrice => real().withDefault(const Constant(0))();
  RealColumn get salesPrice => real().withDefault(const Constant(0))();
  /// Supports fractional stock (kg / ltr / ml).
  RealColumn get currentStock => real().withDefault(const Constant(0))();
  TextColumn get unit => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get minStockLevel => integer().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get defaultSupplierId => text().nullable()();
  TextColumn get defaultSupplierName => text().nullable()();
  RealColumn get cgstPercent => real().withDefault(const Constant(0))();
  RealColumn get sgstPercent => real().withDefault(const Constant(0))();
  TextColumn get hsnCode => text().nullable()();
  /// Optional per-product GST mode overrides (`null` = inherit shop default).
  BoolColumn get purchaseTaxInclusive => boolean().nullable()();
  BoolColumn get saleTaxInclusive => boolean().nullable()();
  TextColumn get customFieldsJson => text().nullable()();
  TextColumn get size => text().nullable()();
  TextColumn get color => text().nullable()();
  RealColumn get mrp => real().nullable()();
  TextColumn get composition => text().nullable()();
  TextColumn get drugSchedule => text().nullable()();
  /// Medical: compartment / rack / shelf where the product is stored.
  TextColumn get storageLocation => text().nullable()();
  /// Pack / strip / bag label when buying bulk and selling loose (e.g. Strip, Bag).
  TextColumn get packUnit => text().nullable()();
  /// How many base [unit] items are in one pack (e.g. 10 tablets per strip).
  /// When nested (Box→Bottle→Ltr), this is the **effective** base per outer pack.
  IntColumn get unitsPerPack =>
      integer().withDefault(const Constant(1))();
  /// Sale price for one pack (Strip/Bag/Box). Independent of [salesPrice] (per unit).
  RealColumn get packSalesPrice => real().nullable()();
  /// Mid unit inside the outer pack (e.g. Bottle in a Box). Null = single-level pack.
  TextColumn get innerUnit => text().nullable()();
  /// Count of [innerUnit] in one [packUnit] (e.g. 12 bottles per box).
  IntColumn get innerUnitsPerPack => integer().nullable()();
  /// Base stock quantity in one inner unit (1 for 1 Ltr bottle; 0.5 if base=Ltr and bottle=500 ml).
  RealColumn get baseQtyPerInner => real().nullable()();
  /// Preferred UOM when purchasing (may differ from stock [unit]).
  TextColumn get defaultPurchaseUnit => text().nullable()();
  /// Preferred UOM when selling (may differ from stock [unit]).
  TextColumn get defaultSalesUnit => text().nullable()();
  /// Alternate UOMs JSON: [{unit, factorToStock, salesPrice?, purchasePrice?}].
  TextColumn get uomConversionsJson => text().nullable()();
}

@DataClassName('PurchaseRecord')
class PurchaseRecords extends Table {
  @override
  String get tableName => 'purchases';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get productId => text()();
  TextColumn get productName => text().withDefault(const Constant(''))();
  TextColumn get supplierId => text().nullable()();
  TextColumn get supplierName => text().nullable()();
  TextColumn get companyId => text().nullable()();
  TextColumn get companyName => text().nullable()();
  RealColumn get quantity => real().withDefault(const Constant(0))();
  TextColumn get unit => text().withDefault(const Constant(''))();
  RealColumn get purchasePrice => real().withDefault(const Constant(0))();
  RealColumn get salesPrice => real().withDefault(const Constant(0))();
  /// Invoice grand total (taxable + GST when applied).
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  DateTimeColumn get productionDate => dateTime().nullable()();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  IntColumn get warrantyMonths => integer().nullable()();
  TextColumn get notes => text().nullable()();
  // Purchase GST / ITC snapshot (defaults keep legacy qty×price behaviour).
  BoolColumn get isGstApplied => boolean().withDefault(const Constant(false))();
  BoolColumn get isTaxInclusive =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isInterstate => boolean().withDefault(const Constant(false))();
  RealColumn get taxableValue => real().withDefault(const Constant(0))();
  RealColumn get cgstPercent => real().withDefault(const Constant(0))();
  RealColumn get sgstPercent => real().withDefault(const Constant(0))();
  RealColumn get igstPercent => real().withDefault(const Constant(0))();
  RealColumn get otherTaxPercent => real().withDefault(const Constant(0))();
  TextColumn get otherTaxName => text().nullable()();
  RealColumn get cgstAmount => real().withDefault(const Constant(0))();
  RealColumn get sgstAmount => real().withDefault(const Constant(0))();
  RealColumn get igstAmount => real().withDefault(const Constant(0))();
  RealColumn get otherTaxAmount => real().withDefault(const Constant(0))();
  RealColumn get totalTaxAmount => real().withDefault(const Constant(0))();
  TextColumn get hsnCode => text().nullable()();
  TextColumn get supplierGstin => text().nullable()();
  /// Claim input tax credit on this purchase (default true = prior ITC behaviour).
  BoolColumn get claimItc => boolean().withDefault(const Constant(true))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('PurchaseBatchRecord')
class PurchaseBatchRecords extends Table {
  @override
  String get tableName => 'purchase_batches';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get productId => text()();
  TextColumn get productName => text().withDefault(const Constant(''))();
  TextColumn get companyName => text().withDefault(const Constant(''))();
  TextColumn get modelName => text().withDefault(const Constant(''))();
  TextColumn get category => text().withDefault(const Constant(''))();
  TextColumn get productUniqueKey => text().withDefault(const Constant(''))();
  RealColumn get purchasePrice => real().withDefault(const Constant(0))();
  RealColumn get sellingPrice => real().withDefault(const Constant(0))();
  RealColumn get quantityPurchased => real().withDefault(const Constant(0))();
  RealColumn get quantityRemaining => real().withDefault(const Constant(0))();
  /// Cumulative qty returned to supplier from this batch (purchase returns).
  /// Nullable so pre-v28 rows / partial migrates map safely (treat null as 0).
  RealColumn get quantityReturned =>
      real().nullable().withDefault(const Constant(0))();
  DateTimeColumn get purchaseDate => dateTime()();
  TextColumn get supplierId => text().nullable()();
  TextColumn get supplierName => text().nullable()();
  TextColumn get unit => text().withDefault(const Constant(''))();
  TextColumn get batchNumber => text().nullable()();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  DateTimeColumn get productionDate => dateTime().nullable()();
  IntColumn get warrantyMonths => integer().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isConsumed => boolean().withDefault(const Constant(false))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('StockLedgerRecord')
class StockLedgerRecords extends Table {
  @override
  String get tableName => 'stock_ledger';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get productId => text()();
  TextColumn get productName => text().withDefault(const Constant(''))();
  TextColumn get companyName => text().withDefault(const Constant(''))();
  TextColumn get modelName => text().withDefault(const Constant(''))();
  TextColumn get productUniqueKey => text().withDefault(const Constant(''))();
  TextColumn get batchId => text().withDefault(const Constant(''))();
  IntColumn get localBatchId => integer().nullable()();
  IntColumn get ledgerType => integer()();
  TextColumn get referenceId => text().withDefault(const Constant(''))();
  TextColumn get referenceType => text().withDefault(const Constant(''))();
  RealColumn get quantity => real().withDefault(const Constant(0))();
  RealColumn get costPrice => real().withDefault(const Constant(0))();
  RealColumn get sellingPrice => real().withDefault(const Constant(0))();
  RealColumn get totalCost => real().withDefault(const Constant(0))();
  RealColumn get totalRevenue => real().withDefault(const Constant(0))();
  RealColumn get profit => real().withDefault(const Constant(0))();
  RealColumn get balanceQuantity => real().withDefault(const Constant(0))();
  RealColumn get balanceValue => real().withDefault(const Constant(0))();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get notes => text().nullable()();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('BillRecord')
class BillRecords extends Table {
  @override
  String get tableName => 'bills';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get customerId => text().nullable()();
  TextColumn get customerName => text().nullable()();
  TextColumn get customerContact => text().nullable()();
  TextColumn get itemsJson => text().withDefault(const Constant('[]'))();
  RealColumn get totalQuantity => real().withDefault(const Constant(0))();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  RealColumn get discountAmount => real().withDefault(const Constant(0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0))();
  RealColumn get finalAmount => real().withDefault(const Constant(0))();
  DateTimeColumn get billDate => dateTime()();
  TextColumn get notes => text().nullable()();
  BoolColumn get returnStatus => boolean().withDefault(const Constant(false))();
  DateTimeColumn get returnDate => dateTime().nullable()();
  IntColumn get paymentStatus => integer()();
  RealColumn get paidAmount => real().withDefault(const Constant(0))();
  RealColumn get pendingAmount => real().withDefault(const Constant(0))();
  BoolColumn get isGstApplied => boolean().withDefault(const Constant(false))();
  BoolColumn get isTaxInclusive =>
      boolean().withDefault(const Constant(false))();
  RealColumn get cgstPercent => real().withDefault(const Constant(0))();
  RealColumn get sgstPercent => real().withDefault(const Constant(0))();
  RealColumn get igstPercent => real().withDefault(const Constant(0))();
  RealColumn get otherTaxPercent => real().withDefault(const Constant(0))();
  TextColumn get otherTaxName => text().nullable()();
  RealColumn get cgstAmount => real().withDefault(const Constant(0))();
  RealColumn get sgstAmount => real().withDefault(const Constant(0))();
  RealColumn get igstAmount => real().withDefault(const Constant(0))();
  RealColumn get otherTaxAmount => real().withDefault(const Constant(0))();
  RealColumn get totalTaxAmount => real().withDefault(const Constant(0))();
  TextColumn get customerGstin => text().nullable()();
  TextColumn get placeOfSupply => text().nullable()();
  BoolColumn get isInterstate =>
      boolean().withDefault(const Constant(false))();
  // JSON list of {id, label, amount} - labour / service / other bill charges
  TextColumn get extraChargesJson =>
      text().withDefault(const Constant('[]'))();
  // CASH / UPI / CARD / ONLINE / CHEQUE / OTHER — how the customer paid
  TextColumn get paymentMode =>
      text().withDefault(const Constant('CASH'))();
  // Pharmacy prescription details (v24, nullable)
  TextColumn get patientName => text().nullable()();
  TextColumn get doctorName => text().nullable()();
  TextColumn get rxNumber => text().nullable()();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('EventOrderRecord')
class EventOrderRecords extends Table {
  @override
  String get tableName => 'event_orders';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  IntColumn get orderType => integer().withDefault(const Constant(0))();
  TextColumn get customerId => text().nullable()();
  TextColumn get customerName => text().withDefault(const Constant(''))();
  TextColumn get customerContact => text().withDefault(const Constant(''))();
  TextColumn get customerAddress => text().nullable()();
  TextColumn get orderName => text().withDefault(const Constant(''))();
  TextColumn get description => text().nullable()();
  DateTimeColumn get eventDate => dateTime()();
  TextColumn get eventLocation => text().nullable()();
  TextColumn get subEventsJson => text().withDefault(const Constant('[]'))();
  TextColumn get itemsJson => text().withDefault(const Constant('[]'))();
  RealColumn get eventCharges => real().withDefault(const Constant(0))();
  // JSON list of {id, description, amount} — other service charges
  TextColumn get serviceChargesJson =>
      text().withDefault(const Constant('[]'))();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  RealColumn get advanceAmount => real().withDefault(const Constant(0))();
  RealColumn get remainingAmount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  TextColumn get cancellationReason => text().nullable()();
  RealColumn get refundedAdvanceAmount =>
      real().withDefault(const Constant(0.0))();
  IntColumn get status => integer().withDefault(const Constant(0))();
  TextColumn get convertedBillId => text().nullable()();
  TextColumn get customDataJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get syncStatus => integer()();
}

@DataClassName('QuotationRecord')
class QuotationRecords extends Table {
  @override
  String get tableName => 'quotations';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get quotationNumber => text().withDefault(const Constant(''))();
  IntColumn get quotationType => integer().withDefault(const Constant(0))();
  TextColumn get customerId => text().nullable()();
  TextColumn get customerName => text().withDefault(const Constant(''))();
  TextColumn get customerContact => text().withDefault(const Constant(''))();
  TextColumn get customerAddress => text().nullable()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get description => text().nullable()();
  DateTimeColumn get referenceDate => dateTime()();
  TextColumn get eventLocation => text().nullable()();
  DateTimeColumn get validUntil => dateTime()();
  TextColumn get subEventsJson => text().withDefault(const Constant('[]'))();
  TextColumn get itemsJson => text().withDefault(const Constant('[]'))();
  RealColumn get eventCharges => real().withDefault(const Constant(0))();
  RealColumn get discountPercent => real().withDefault(const Constant(0))();
  RealColumn get discountAmount => real().withDefault(const Constant(0))();
  RealColumn get totalAmount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get status => integer().withDefault(const Constant(0))();
  TextColumn get convertedBillId => text().nullable()();
  TextColumn get convertedEventOrderId => text().nullable()();
  TextColumn get customDataJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get syncStatus => integer()();
}

@DataClassName('ExpenseRecord')
class ExpenseRecords extends Table {
  @override
  String get tableName => 'expenses';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  IntColumn get category => integer()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get vendorName => text().nullable()();
  TextColumn get receiptNumber => text().nullable()();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  DateTimeColumn get expenseDate => dateTime()();
  TextColumn get notes => text().nullable()();
  // Optional expense GST / ITC (defaults keep legacy amount-only behaviour).
  BoolColumn get isGstApplied => boolean().withDefault(const Constant(false))();
  BoolColumn get isInterstate => boolean().withDefault(const Constant(false))();
  RealColumn get taxableValue => real().withDefault(const Constant(0))();
  RealColumn get gstRate => real().withDefault(const Constant(0))();
  RealColumn get cgstAmount => real().withDefault(const Constant(0))();
  RealColumn get sgstAmount => real().withDefault(const Constant(0))();
  RealColumn get igstAmount => real().withDefault(const Constant(0))();
  TextColumn get supplierGstin => text().nullable()();
  /// Old expenses default false so they do not invent ITC.
  BoolColumn get claimItc => boolean().withDefault(const Constant(false))();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('SalarySlipRecord')
class SalarySlipRecords extends Table {
  @override
  String get tableName => 'salary_slips';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get employeeId => text()();
  TextColumn get employeeName => text().withDefault(const Constant(''))();
  IntColumn get periodYear => integer()();
  IntColumn get periodMonth => integer()();
  RealColumn get grossAmount => real().withDefault(const Constant(0))();
  RealColumn get employeePf => real().withDefault(const Constant(0))();
  RealColumn get employeeEsi => real().withDefault(const Constant(0))();
  RealColumn get tds => real().withDefault(const Constant(0))();
  RealColumn get employerPf => real().withDefault(const Constant(0))();
  RealColumn get employerEsi => real().withDefault(const Constant(0))();
  RealColumn get netAmount => real().withDefault(const Constant(0))();
  /// paid | unpaid
  TextColumn get paymentStatus =>
      text().withDefault(const Constant('unpaid'))();
  /// cash | online (nullable until payment marked done)
  TextColumn get paymentType => text().nullable()();
  DateTimeColumn get paidAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('ShopImageRecord')
class ShopImageRecords extends Table {
  @override
  String get tableName => 'shop_images';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get userId => text().unique()();
  TextColumn get shopLogoBase64 => text().nullable()();
  TextColumn get signatureBase64 => text().nullable()();
  TextColumn get qrCodeBase64 => text().nullable()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('CustomerTransactionRecord')
class CustomerTransactionRecords extends Table {
  @override
  String get tableName => 'customer_transactions';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get customerId => text()();
  TextColumn get customerName => text().withDefault(const Constant(''))();
  IntColumn get transactionType => integer()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  RealColumn get balanceAfter => real().withDefault(const Constant(0))();
  TextColumn get referenceId => text().nullable()();
  TextColumn get referenceType => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  DateTimeColumn get transactionDate => dateTime()();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('SupplierTransactionRecord')
class SupplierTransactionRecords extends Table {
  @override
  String get tableName => 'supplier_transactions';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get supplierId => text()();
  TextColumn get supplierName => text().withDefault(const Constant(''))();
  IntColumn get transactionType => integer()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  RealColumn get balanceAfter => real().withDefault(const Constant(0))();
  TextColumn get referenceId => text().nullable()();
  TextColumn get referenceType => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  DateTimeColumn get transactionDate => dateTime()();
  IntColumn get syncStatus => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('EmployeeRecord')
class EmployeeRecords extends Table {
  @override
  String get tableName => 'employees';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().nullable()();
  TextColumn get email => text()();
  TextColumn get displayName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get counterLabel => text().nullable()(); // legacy, unused
  IntColumn get tokenNumber => integer().withDefault(const Constant(0))();
  BoolColumn get counterAccess => boolean().withDefault(const Constant(true))();
  RealColumn get points => real().withDefault(const Constant(0.0))();
  DateTimeColumn get dateOfBirth => dateTime().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get pinCode => text().nullable()();
  TextColumn get govIdNumber => text().nullable()();
  TextColumn get govIdType => text().nullable()();
  RealColumn get salary => real().nullable()();
  DateTimeColumn get dateOfJoining => dateTime().nullable()();
  TextColumn get allowedModulesJson => text().withDefault(const Constant(''))();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  IntColumn get syncStatus => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DriftDatabase(
  tables: [
    CompanyRecords,
    CustomerRecords,
    SupplierRecords,
    ProductRecords,
    PurchaseRecords,
    PurchaseBatchRecords,
    StockLedgerRecords,
    BillRecords,
    EventOrderRecords,
    QuotationRecords,
    ExpenseRecords,
    SalarySlipRecords,
    ShopImageRecords,
    CustomerTransactionRecords,
    SupplierTransactionRecords,
    EmployeeRecords,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? openAppDatabase());

  // v15: REAL qty affinity + derived-balance repair. Never alterTable bills /
  // purchases here — those tables carry extra GST/payment columns not in this
  // schema; alterTable would drop shop data.
  // v16: customers.birth_date (nullable TEXT) added with a plain ADD COLUMN.
  // v17: suppliers.email / gst_number and companies.email / contact_person
  // (plain guarded ADD COLUMN, default '').
  // v18: employees table + GST / pack / payment-mode columns (guarded sweep in
  // _addMissingColumns, never a table copy for customers/suppliers/companies).
  // v19: event_orders.cancellation_reason + refunded_advance_amount (guarded
  // ADD COLUMN via _addMissingColumns).
  // v20: event_orders.service_charges_json (named other service charges).
  // v21: products.purchase_tax_inclusive + sale_tax_inclusive (nullable overrides).
  // v22: purchases.claim_itc; expense GST/ITC columns; salary_slips table
  // (guarded _ensureTables + _addMissingColumns; never alterTable customers/
  // suppliers/companies).
  // v23: products.default_purchase_unit, default_sales_unit, uom_conversions_json
  // (multi-UOM; guarded ADD COLUMN via _addMissingColumns).
  // v24: bills.patient_name, doctor_name, rx_number (pharmacy Rx; nullable,
  // guarded ADD COLUMN via _addMissingColumns).
  // v25: products.inner_unit, inner_units_per_pack, base_qty_per_inner
  // (nested pack Box→Bottle→base; guarded ADD COLUMN via _addMissingColumns).
  // v26: products.storage_location (medical compartment / rack / shelf).
  // v27: supplier_transactions table + suppliers.pending_payable (supplier ledger).
  // v28: purchase_batches.quantity_returned (purchase-return badge / qty).
  // v29: repair — v28 bump omitted _addMissingColumns for 27→28 upgrades;
  //      ensure quantity_returned exists + backfill nulls.
  // v30: suppliers.contact_person (guarded ADD COLUMN, default '').
  @override
  int get schemaVersion => 30;

  /// Adds [column] to [table] only when it is missing (idempotent, keeps data).
  Future<void> _addColumnIfMissing(
    String table,
    String column,
    String type,
  ) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    final exists = cols.any((row) => row.read<String>('name') == column);
    if (!exists) {
      await customStatement('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  Future<bool> _hasTable(String table) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info("$table")').get();
    return rows.any((row) => row.read<String>('name') == column);
  }

  /// Drift-typed variant of [_addColumnIfMissing] (uses the column's schema).
  Future<void> _addTableColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final name = table.actualTableName;
    if (!await _hasTable(name)) return;
    if (await _hasColumn(name, column.name)) return;
    await m.addColumn(table, column);
  }

  Future<void> _ensureTables(Migrator m) async {
    for (final table in allTables) {
      if (!await _hasTable(table.actualTableName)) {
        await m.createTable(table);
      }
    }
  }

  /// Adds every schema column missing on disk. Devices may come from either
  /// the employee/GST line (v13) or the ledger/profile line (v14-v17), so
  /// version numbers alone cannot tell which columns exist. Every non-key
  /// column is nullable or has a default, so ADD COLUMN keeps existing rows.
  Future<void> _addMissingColumns(Migrator m) async {
    for (final table in allTables) {
      for (final column in table.$columns) {
        try {
          await _addTableColumnIfMissing(m, table, column);
        } catch (e, st) {
          // Never abort opening the DB — a missing optional column must not
          // make shop data unreadable.
          assert(() {
            // ignore: avoid_print
            print(
              '[AppDatabase] ${table.actualTableName}.${column.name} '
              'failed: $e\n$st',
            );
            return true;
          }());
        }
      }
    }
  }

  /// Ensures purchase_batches.quantity_returned exists and is never NULL.
  /// Safe to call on every open / upgrade (idempotent).
  Future<void> _ensurePurchaseBatchQuantityReturnedColumn() async {
    try {
      await _addColumnIfMissing(
        'purchase_batches',
        'quantity_returned',
        'REAL NOT NULL DEFAULT 0',
      );
      await customStatement(
        'UPDATE purchase_batches '
        'SET quantity_returned = 0 '
        'WHERE quantity_returned IS NULL',
      );
    } catch (e, st) {
      assert(() {
        // ignore: avoid_print
        print(
          '[AppDatabase] quantity_returned ensure failed: $e\n$st',
        );
        return true;
      }());
    }
  }

  /// Speeds date, customer, and server-id lookups. IF NOT EXISTS keeps this
  /// safe on every open and does not rewrite shop data.
  Future<void> _ensureReadIndexes() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_bills_bill_date ON bills(bill_date)',
      'CREATE INDEX IF NOT EXISTS idx_bills_return_date ON bills(return_date)',
      'CREATE INDEX IF NOT EXISTS idx_bills_customer_id ON bills(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_bills_server_id ON bills(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_created_at ON purchases(created_at)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_server_id ON purchases(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_expense_date ON expenses(expense_date)',
      'CREATE INDEX IF NOT EXISTS idx_customer_tx_customer ON customer_transactions(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_customer_tx_date ON customer_transactions(transaction_date)',
      'CREATE INDEX IF NOT EXISTS idx_customer_tx_server ON customer_transactions(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_product ON purchases(product_id)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON purchases(supplier_id)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_server ON expenses(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_salary_period ON salary_slips(period_year, period_month)',
      'CREATE INDEX IF NOT EXISTS idx_salary_server ON salary_slips(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_company ON purchases(company_id)',
      'CREATE INDEX IF NOT EXISTS idx_customers_server ON customers(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_category ON expenses(category)',
      'CREATE INDEX IF NOT EXISTS idx_products_server ON products(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_batches_server ON purchase_batches(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_ledger_server ON stock_ledger(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_ledger_product ON stock_ledger(product_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_ledger_reference ON stock_ledger(reference_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_ledger_type_date ON stock_ledger(ledger_type, transaction_date)',
      'CREATE INDEX IF NOT EXISTS idx_suppliers_server ON suppliers(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_companies_server ON companies(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_event_orders_server ON event_orders(server_id)',
      'CREATE INDEX IF NOT EXISTS idx_supplier_tx_server ON supplier_transactions(server_id)',
    ];
    for (final sql in statements) {
      try {
        await customStatement(sql);
      } catch (e, st) {
        assert(() {
          // ignore: avoid_print
          print('[AppDatabase] read index failed: $e\n$st');
          return true;
        }());
      }
    }
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      beforeOpen: (details) async {
        // Repair installs that landed on v28 without the column (27→28
        // skipped _addMissingColumns). Idempotent PRAGMA + ADD COLUMN.
        await _ensurePurchaseBatchQuantityReturnedColumn();
        // Read indexes only. They do not change rows, totals, or schemaVersion.
        await _ensureReadIndexes();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Idempotent: create any tables missing on this branch without
        // wiping existing shop data when switching branches / versions.
        await _ensureTables(m);
        if (from < 17) {
          for (final spec in const [
            ['suppliers', 'email'],
            ['suppliers', 'gst_number'],
            ['suppliers', 'contact_person'],
            ['companies', 'email'],
            ['companies', 'contact_person'],
          ]) {
            try {
              await _addColumnIfMissing(
                spec[0],
                spec[1],
                "TEXT NOT NULL DEFAULT ''",
              );
            } catch (e, st) {
              // Never abort opening the DB — these columns are optional data.
              assert(() {
                // ignore: avoid_print
                print('[AppDatabase] ${spec[0]}.${spec[1]} failed: $e\n$st');
                return true;
              }());
            }
          }
        }
        if (from < 16) {
          try {
            await _addColumnIfMissing('customers', 'birth_date', 'TEXT');
          } catch (e, st) {
            // Never abort opening the DB — the column is optional data.
            assert(() {
              // ignore: avoid_print
              print('[AppDatabase] birth_date column failed: $e\n$st');
              return true;
            }());
          }
        }
        // v18: employees + GST / pack / payment-mode columns from the
        // employee line merged with the ledger line. Must run before any
        // table copy below so the copy never selects a missing column.
        // v19: event cancel reason / refunded advance (same guarded sweep).
        // v20: event_orders.service_charges_json (same guarded sweep).
        // v21: products.purchase_tax_inclusive + sale_tax_inclusive.
        // v22: purchases.claim_itc + expense GST columns + salary_slips.
        // v23: products multi-UOM defaults + conversion JSON.
        // v24: bills pharmacy Rx columns.
        // v25: products nested pack (inner_unit / inner_units_per_pack /
        // base_qty_per_inner).
        // v26: products.storage_location (medical compartment).
        // v27: supplier_transactions + suppliers.pending_payable.
        // v28/v29: purchase_batches.quantity_returned (+ repair path).
        if (from < 18 ||
            from < 19 ||
            from < 20 ||
            from < 21 ||
            from < 22 ||
            from < 23 ||
            from < 24 ||
            from < 25 ||
            from < 26 ||
            from < 27 ||
            from < 28 ||
            from < 29 ||
            from < 30) {
          await _addMissingColumns(m);
        }
        if (from < 29) {
          await _ensurePurchaseBatchQuantityReturnedColumn();
        }
        if (from < 12) {
          // Recreate tables so INTEGER qty columns become REAL (fractional
          // kg/ml). Existing ints cast cleanly to REAL. All columns exist by
          // now (added above), so Drift's copy step cannot hit a missing one.
          // ignore: experimental_member_use
          await m.alterTable(TableMigration(productRecords));
          // ignore: experimental_member_use
          await m.alterTable(TableMigration(purchaseBatchRecords));
          // ignore: experimental_member_use
          await m.alterTable(TableMigration(stockLedgerRecords));
          // ignore: experimental_member_use
          await m.alterTable(TableMigration(billRecords));
        }
        if (from < 15) {
          try {
            await repairDerivedBalances();
          } catch (e, st) {
            // Never abort opening the DB — shop data stays readable even if
            // derived stock/ledger repair fails on an older device file.
            assert(() {
              // ignore: avoid_print
              print('[AppDatabase] repairDerivedBalances failed: $e\n$st');
              return true;
            }());
          }
        }
      },
    );
  }

  /// Rebuilds derived stock + customer running balances from source tables.
  /// Does not delete shop data and does not rewrite bill GST columns.
  Future<void> repairDerivedBalances() async {
    await transaction(() async {
      // 1) Relink orphan batches whose product_id no longer matches a product.
      await customStatement('''
        UPDATE purchase_batches
        SET product_id = (
          SELECT COALESCE(p.server_id, 'local_' || p.id)
          FROM products p
          WHERE LOWER(TRIM(p.name)) = LOWER(TRIM(purchase_batches.product_name))
          LIMIT 1
        )
        WHERE product_id IS NOT NULL
          AND product_id != ''
          AND NOT EXISTS (
            SELECT 1 FROM products p
            WHERE p.server_id = purchase_batches.product_id
               OR CAST(p.id AS TEXT) = purchase_batches.product_id
               OR ('local_' || p.id) = purchase_batches.product_id
          )
          AND EXISTS (
            SELECT 1 FROM products p
            WHERE LOWER(TRIM(p.name)) = LOWER(TRIM(purchase_batches.product_name))
          )
      ''');

      // 2) Product stock = sum of unconsumed batch remaining qty.
      await customStatement('''
        UPDATE products
        SET current_stock = COALESCE((
          SELECT SUM(b.quantity_remaining)
          FROM purchase_batches b
          WHERE b.is_consumed = 0
            AND (
              b.product_id = products.server_id
              OR b.product_id = CAST(products.id AS TEXT)
              OR b.product_id = ('local_' || products.id)
            )
        ), 0)
      ''');

      // 3) Rebuild customer ledger running balances from txn history.
      final customers = await customSelect(
        'SELECT id, server_id FROM customers WHERE is_deleted = 0',
      ).get();

      for (final customer in customers) {
        final localId = customer.read<int>('id');
        final serverId = customer.read<String?>('server_id');
        final ids = <String>{
          '$localId',
          'local_$localId',
          if (serverId != null && serverId.isNotEmpty) serverId,
        };

        final placeholders = List.filled(ids.length, '?').join(',');
        final txns = await customSelect(
          '''
          SELECT id, transaction_type, amount
          FROM customer_transactions
          WHERE customer_id IN ($placeholders)
            AND sync_status != 2
          ORDER BY transaction_date ASC, id ASC
          ''',
          variables: ids.map(Variable.withString).toList(),
        ).get();

        var running = 0.0;
        for (final txn in txns) {
          final type = txn.read<int>('transaction_type');
          final amount = txn.read<double>('amount');
          // 0 payment, 1 billCreated, 2 billReturn, 3 adjustment
          if (type == 0 || type == 2) {
            running -= amount;
          } else {
            running += amount;
          }
          await customStatement(
            'UPDATE customer_transactions SET balance_after = ? WHERE id = ?',
            [running, txn.read<int>('id')],
          );
        }

        await customStatement(
          'UPDATE customers SET current_pending_amount = ? WHERE id = ?',
          [running, localId],
        );
      }
    });
  }

  Future<void> clearAll() async {
    await transaction(() async {
      await delete(companyRecords).go();
      await delete(customerRecords).go();
      await delete(supplierRecords).go();
      await delete(productRecords).go();
      await delete(purchaseRecords).go();
      await delete(purchaseBatchRecords).go();
      await delete(stockLedgerRecords).go();
      await delete(billRecords).go();
      await delete(eventOrderRecords).go();
      await delete(quotationRecords).go();
      await delete(expenseRecords).go();
      await delete(salarySlipRecords).go();
      await delete(shopImageRecords).go();
      await delete(customerTransactionRecords).go();
      await delete(employeeRecords).go();
    });
  }
}
