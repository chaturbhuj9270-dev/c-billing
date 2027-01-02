import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/bill_barcode.dart';
import 'package:c_billing/core/printing/bill_print_math.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';

// Model representing a single item for printing on POS bill
class PrintBillItem {
  final String name;
  final String? companyName; // Product company/brand name
  final double quantity; // Changed to double to support decimal quantities
  final double rate;
  final double amount;
  final double returnedQuantity; // Changed to double to match quantity
  final double cgstPercent;
  final double sgstPercent;
  final String? hsnCode;
  final String? unit; // Base unit (kg, ltr, pcs)
  final String? sellUnit; // Unit used for sale (gm, ml, kg, ltr, Box…)
  /// Pack size when selling as container; used for display qty on print.
  final int unitsPerPack;
  /// Base units in one [sellUnit] for a second sale unit (Feet = 0.3048 Meter).
  final double? linkedUnitFactor;
  // Batch details (printed per PharmacyPrintColumns; null for old bills)
  final String? batchNumber;
  final DateTime? expiryDate;
  final double? mrp;

  /// Product key used to load custom field values for invoice print.
  final String? productId;

  /// Product customFields map (field id → value). Filled by enricher when
  /// Bill Print Settings has enabled `custom_*` columns.
  final Map<String, dynamic> customFields;

  const PrintBillItem({
    required this.name,
    this.companyName,
    required this.quantity,
    required this.rate,
    required this.amount,
    this.returnedQuantity = 0,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.hsnCode,
    this.unit,
    this.sellUnit,
    this.unitsPerPack = 1,
    this.linkedUnitFactor,
    this.batchNumber,
    this.expiryDate,
    this.mrp,
    this.productId,
    this.customFields = const {},
  });

  PrintBillItem withCustomFields(Map<String, dynamic> fields) => PrintBillItem(
    name: name,
    companyName: companyName,
    quantity: quantity,
    rate: rate,
    amount: amount,
    returnedQuantity: returnedQuantity,
    cgstPercent: cgstPercent,
    sgstPercent: sgstPercent,
    hsnCode: hsnCode,
    unit: unit,
    sellUnit: sellUnit,
    unitsPerPack: unitsPerPack,
    linkedUnitFactor: linkedUnitFactor,
    batchNumber: batchNumber,
    expiryDate: expiryDate,
    mrp: mrp,
    productId: productId,
    customFields: fields,
  );

  /// Label for the Unit column (report settings): selected sell unit.
  String get displayUnitLabel {
    final sell = sellUnit?.trim();
    if (sell != null && sell.isNotEmpty) return sell;
    final base = unit?.trim();
    if (base != null && base.isNotEmpty) return base;
    return '-';
  }

  bool get _sellingAsPackDisplay {
    final sell = sellUnit?.trim().toLowerCase();
    final base = unit?.trim().toLowerCase();
    if (sell == null ||
        base == null ||
        sell.isEmpty ||
        sell == base ||
        sell == 'gm' ||
        sell == 'ml') {
      return false;
    }
    return unitsPerPack > 1;
  }

  /// Rate in the same unit as [displayQuantity] / [displayUnitLabel].
  /// Pack lines use the pack price; gm/ml lines use the per-gram / per-ml price
  /// so printed qty × printed rate equals the stored line amount.
  double get displayRate {
    final sell = sellUnit?.trim().toLowerCase();
    final base = unit?.trim().toLowerCase();
    if (sell == 'gm' && base == 'kg') return rate / 1000;
    if (sell == 'ml' && base == 'ltr') return rate / 1000;
    if (linkedUnitFactor != null) return rate * linkedUnitFactor!;
    if (_sellingAsPackDisplay) return rate * unitsPerPack;
    return rate;
  }

  /// Numeric quantity in the same unit as [displayQuantity].
  double get printedQuantity {
    final sell = sellUnit?.trim().toLowerCase();
    final base = unit?.trim().toLowerCase();
    if (sell == 'gm' && base == 'kg') return quantity * 1000;
    if (sell == 'ml' && base == 'ltr') return quantity * 1000;
    if (linkedUnitFactor != null) return quantity / linkedUnitFactor!;
    if (_sellingAsPackDisplay) return quantity / unitsPerPack;
    return quantity;
  }

  /// Returned quantity as printed; Feet lines count it in Feet.
  double get printedReturnedQuantity =>
      returnedQuantity / (linkedUnitFactor ?? 1);

  /// [displayQuantity] without the unit, for receipts that print the unit on
  /// its own line.
  String get printedQuantityText => displayQuantity.split(' ').first;

  /// Combined GST rate of the line (5 for CGST 2.5% + SGST 2.5%).
  double get gstPercent => cgstPercent + sgstPercent;

  bool get hasBatchNumber =>
      batchNumber != null && batchNumber!.trim().isNotEmpty;
  bool get hasExpiry => expiryDate != null;
  bool get hasMrp => mrp != null && mrp! > 0;

  // CGST amount computed from amount
  double get cgstAmount => amount * cgstPercent / 100;

  // SGST amount computed from amount
  double get sgstAmount => amount * sgstPercent / 100;

  // Whether this item has per-product GST
  bool get hasItemGst => cgstPercent > 0 || sgstPercent > 0;

  // Whether some units of this item have been returned
  bool get hasReturns => returnedQuantity > 0;

  // Quantity still held by the customer
  double get effectiveQuantity => quantity - returnedQuantity;

  // Refund amount for the returned units
  double get returnedAmount => rate * returnedQuantity;

  // Get display quantity with unit conversion (for printing).
  // Qty column includes the selected sell unit, e.g. "2 item", "1 box", "5 ltr".
  String get displayQuantity {
    final sell = sellUnit?.trim().toLowerCase();
    final base = unit?.trim().toLowerCase();
    if (sell == 'gm' && base == 'kg') {
      final gmQty = quantity * 1000;
      return '${gmQty == gmQty.roundToDouble() ? gmQty.toInt() : gmQty.toStringAsFixed(1)} gm';
    } else if (sell == 'ml' && base == 'ltr') {
      final mlQty = quantity * 1000;
      return '${mlQty == mlQty.roundToDouble() ? mlQty.toInt() : mlQty.toStringAsFixed(1)} ml';
    }
    final String qtyText;
    if (linkedUnitFactor != null) {
      qtyText = Qty.formatDisplay(quantity / linkedUnitFactor!);
    } else if (sell != null &&
        base != null &&
        sell != base &&
        sell != 'gm' &&
        sell != 'ml' &&
        unitsPerPack > 1) {
      final packs = quantity / unitsPerPack;
      qtyText = packs == packs.roundToDouble()
          ? '${packs.toInt()}'
          : packs.toStringAsFixed(2);
    } else if (quantity == quantity.roundToDouble()) {
      qtyText = '${quantity.toInt()}';
    } else {
      qtyText = quantity.toStringAsFixed(2);
    }
    final unitLabel = (sell != null && sell.isNotEmpty)
        ? sell
        : (base != null && base.isNotEmpty ? base : '');
    if (unitLabel.isEmpty) return qtyText;
    return '$qtyText $unitLabel';
  }

  // Create from OrderItem (quotations / event orders).
  factory PrintBillItem.fromOrderItem(dynamic orderItem) {
    return PrintBillItem(
      name: orderItem.productName as String,
      quantity: ((orderItem.quantity as num?) ?? 0).toDouble(),
      rate: (orderItem.rate as num).toDouble(),
      amount: (orderItem.subtotal as num).toDouble(),
      cgstPercent: (orderItem.cgstPercent as num?)?.toDouble() ?? 0.0,
      sgstPercent: (orderItem.sgstPercent as num?)?.toDouble() ?? 0.0,
      hsnCode: orderItem.hsnCode as String?,
    );
  }

  // Create from BillItem entity
  factory PrintBillItem.fromBillItem(dynamic billItem) {
    String? batchNumber;
    DateTime? expiry;
    double? mrp;
    String? productId;
    try {
      batchNumber = billItem.batchNumber as String?;
      expiry = BillItem.parseExpiryDate(billItem.expiryDate);
      mrp = (billItem.mrp as num?)?.toDouble();
    } catch (_) {}
    try {
      final raw = (billItem.productId as String?)?.trim();
      if (raw != null && raw.isNotEmpty) productId = raw;
    } catch (_) {}
    return PrintBillItem(
      batchNumber: batchNumber,
      expiryDate: expiry,
      mrp: mrp,
      name: billItem.productName as String,
      companyName: billItem.companyName as String?,
      quantity: (billItem.quantity as num).toDouble(),
      rate: billItem.sellingPrice as double,
      amount: billItem.subtotal as double,
      returnedQuantity: ((billItem.returnedQuantity as num?) ?? 0).toDouble(),
      cgstPercent: (billItem.cgstPercent as double?) ?? 0.0,
      sgstPercent: (billItem.sgstPercent as double?) ?? 0.0,
      hsnCode: billItem.hsnCode as String?,
      unit: billItem.unit as String?,
      sellUnit: billItem.sellUnit as String?,
      unitsPerPack: _readUnitsPerPack(billItem),
      linkedUnitFactor: billItem is BillItem ? billItem.linkedUnitFactor : null,
      productId: productId,
    );
  }

  static int _readUnitsPerPack(dynamic billItem) {
    try {
      final v = billItem.unitsPerPack;
      if (v is num) return v.toInt() < 1 ? 1 : v.toInt();
    } catch (_) {}
    return 1;
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'companyName': companyName,
      'quantity': quantity,
      'rate': rate,
      'amount': amount,
      'returnedQuantity': returnedQuantity,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'hsnCode': hsnCode,
      'unit': unit,
      'sellUnit': sellUnit,
      'unitsPerPack': unitsPerPack,
      if (linkedUnitFactor != null) 'linkedUnitFactor': linkedUnitFactor,
      if (batchNumber != null) 'batchNumber': batchNumber,
      if (expiryDate != null)
        'expiryDate': BillItem.formatExpiryDate(expiryDate),
      if (mrp != null) 'mrp': mrp,
      if (productId != null) 'productId': productId,
      if (customFields.isNotEmpty) 'customFields': customFields,
    };
  }
}

// Model representing complete bill data for POS printing
class PrintBillData {
  final String billNumber;

  /// Code of the barcode at the end of a saved bill (see [BillBarcode]). Null
  /// for drafts, quotations and orders.
  final String? barcode;
  final DateTime dateTime;
  final String? customerName;
  final String? customerPhone;
  final List<PrintBillItem> items;
  final double subtotal;
  final double? discountAmount;
  final double? discountPercent;
  final double? taxAmount;
  final double? taxPercent;
  final double grandTotal;
  final String? paymentMethod;
  final String? notes;
  final bool isReturnBill;
  // When true, PDF/thermal output uses Quotation labels instead of Bill/Invoice.
  final bool isQuotation;
  final DateTime? validUntil;
  // Event/order date for quotations (replaces valid-until on print).
  final DateTime? eventOrderDate;
  final String? quotationTitle;
  // Other document kinds (e.g. event / sales orders) reuse the billing layout.
  // `pos` or `normal` – overrides the bill/quotation format preference.
  final String? formatOverride;
  // Header title shown instead of INVOICE (e.g. ORDER INVOICE).
  final String? documentTitle;
  // Label for the document number (default: Bill No / Quotation No).
  final String? numberLabelText;
  // Amount the payment QR should ask for (e.g. balance due). When set and not
  // positive, no payment QR is printed.
  final double? qrAmountOverride;
  final double? refundAmount;

  // Amount paid for this bill
  final double? paidAmount;

  // Amount pending for this bill
  final double? pendingAmount;

  // Customer's total due amount (running balance)
  final double? totalDueAmount;

  // ═══════════════════ GST Fields ═══════════════════ Whether GST was applied
  final bool isGstApplied;

  // Whether GST is inclusive
  final bool isTaxInclusive;

  // CGST percentage
  final double cgstPercent;

  // SGST percentage
  final double sgstPercent;

  // IGST percentage
  final double igstPercent;

  // Other tax percentage
  final double otherTaxPercent;

  // Other tax name
  final String otherTaxName;

  // CGST amount
  final double cgstAmount;

  // SGST amount
  final double sgstAmount;

  // IGST amount
  final double igstAmount;

  // Other tax amount
  final double otherTaxAmount;

  // Total tax amount
  final double totalTaxAmount;

  final String? customerGstin;

  // Extra charges (labour, service, etc.)
  final List<BillExtraCharge> extraCharges;

  // Employee counter token printed on the bill (1, 2, 3…).
  final int? employeeToken;

  // Customer key (serverId / local id) used at print time to look up the
  // customer's total pending till date. Null for walk-in bills / other docs.
  final String? customerId;

  // Rounding applied to reach the grand total (shown as "Round off" when
  // non-zero). 0 for documents that do not round.
  final double roundOff;

  // Pharmacy prescription details; printed only when non-empty.
  final String? patientName;
  final String? doctorName;
  final String? rxNumber;

  const PrintBillData({
    required this.billNumber,
    this.barcode,
    required this.dateTime,
    this.customerName,
    this.customerPhone,
    required this.items,
    required this.subtotal,
    this.discountAmount,
    this.discountPercent,
    this.taxAmount,
    this.taxPercent,
    required this.grandTotal,
    this.paymentMethod,
    this.notes,
    this.isReturnBill = false,
    this.isQuotation = false,
    this.validUntil,
    this.eventOrderDate,
    this.quotationTitle,
    this.formatOverride,
    this.documentTitle,
    this.numberLabelText,
    this.qrAmountOverride,
    this.refundAmount,
    this.paidAmount,
    this.pendingAmount,
    this.totalDueAmount,
    this.employeeToken,
    this.isGstApplied = false,
    this.isTaxInclusive = false,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.otherTaxPercent = 0.0,
    this.otherTaxName = '',
    this.cgstAmount = 0.0,
    this.sgstAmount = 0.0,
    this.igstAmount = 0.0,
    this.otherTaxAmount = 0.0,
    this.totalTaxAmount = 0.0,
    this.customerGstin,
    this.extraCharges = const [],
    this.customerId,
    this.roundOff = 0.0,
    this.patientName,
    this.doctorName,
    this.rxNumber,
  });

  /// Title in the receipt's black bar. A bill is a tax invoice only when tax
  /// was charged on it.
  String get receiptTitle {
    if (isReturnBill) return 'RETURN BILL';
    if (documentTitle != null || isQuotation) return documentHeaderTitle;
    return hasGst ? 'TAX INVOICE' : 'INVOICE';
  }

  /// Value the printed GST was charged on, read back from the stored tax.
  /// Print only; 0 when it cannot be told.
  double get taxableAmount {
    if (!hasGst) return 0;
    if (cgstPercent > 0 && cgstAmount > 0) {
      return cgstAmount * 100 / cgstPercent;
    }
    if (sgstPercent > 0 && sgstAmount > 0) {
      return sgstAmount * 100 / sgstPercent;
    }
    if (igstPercent > 0 && igstAmount > 0) {
      return igstAmount * 100 / igstPercent;
    }
    // Several GST rates on one bill: add up the taxed lines.
    final products = items.where(
      (i) => !BillServiceCharge.isServiceItem(productId: i.productId),
    );
    final all = products.fold<double>(0, (t, i) => t + i.amount);
    if (all <= 0) return 0;
    final kept = 1 - (discountAmount ?? 0) / all;
    return products.where((i) => i.hasItemGst).fold<double>(0, (t, i) {
      final net = i.amount * kept;
      return t + (isTaxInclusive ? net / (1 + i.gstPercent / 100) : net);
    });
  }

  static bool _filled(String? v) => v != null && v.trim().isNotEmpty;

  /// Non-empty prescription lines as (label key, value) for print.
  List<({String field, String value})> get prescriptionLines => [
    if (_filled(patientName)) (field: 'patient', value: patientName!.trim()),
    if (_filled(doctorName)) (field: 'doctor', value: doctorName!.trim()),
    if (_filled(rxNumber)) (field: 'rx', value: rxNumber!.trim()),
  ];

  bool get hasPrescription => prescriptionLines.isNotEmpty;

  /// Copy with a different customer total-due (null clears it).
  PrintBillData withTotalDue(double? totalDue) => PrintBillData(
    billNumber: billNumber,
    barcode: barcode,
    dateTime: dateTime,
    customerName: customerName,
    customerPhone: customerPhone,
    items: items,
    subtotal: subtotal,
    discountAmount: discountAmount,
    discountPercent: discountPercent,
    taxAmount: taxAmount,
    taxPercent: taxPercent,
    grandTotal: grandTotal,
    paymentMethod: paymentMethod,
    notes: notes,
    isReturnBill: isReturnBill,
    isQuotation: isQuotation,
    validUntil: validUntil,
    eventOrderDate: eventOrderDate,
    quotationTitle: quotationTitle,
    formatOverride: formatOverride,
    documentTitle: documentTitle,
    numberLabelText: numberLabelText,
    qrAmountOverride: qrAmountOverride,
    refundAmount: refundAmount,
    paidAmount: paidAmount,
    pendingAmount: pendingAmount,
    totalDueAmount: totalDue,
    employeeToken: employeeToken,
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
    extraCharges: extraCharges,
    customerId: customerId,
    roundOff: roundOff,
    patientName: patientName,
    doctorName: doctorName,
    rxNumber: rxNumber,
  );

  /// Copy with replaced line items (e.g. after custom-field enrichment).
  PrintBillData withItems(List<PrintBillItem> nextItems) => PrintBillData(
    billNumber: billNumber,
    barcode: barcode,
    dateTime: dateTime,
    customerName: customerName,
    customerPhone: customerPhone,
    items: nextItems,
    subtotal: subtotal,
    discountAmount: discountAmount,
    discountPercent: discountPercent,
    taxAmount: taxAmount,
    taxPercent: taxPercent,
    grandTotal: grandTotal,
    paymentMethod: paymentMethod,
    notes: notes,
    isReturnBill: isReturnBill,
    isQuotation: isQuotation,
    validUntil: validUntil,
    eventOrderDate: eventOrderDate,
    quotationTitle: quotationTitle,
    formatOverride: formatOverride,
    documentTitle: documentTitle,
    numberLabelText: numberLabelText,
    qrAmountOverride: qrAmountOverride,
    refundAmount: refundAmount,
    paidAmount: paidAmount,
    pendingAmount: pendingAmount,
    totalDueAmount: totalDueAmount,
    employeeToken: employeeToken,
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
    extraCharges: extraCharges,
    customerId: customerId,
    roundOff: roundOff,
    patientName: patientName,
    doctorName: doctorName,
    rxNumber: rxNumber,
  );

  /// Whether a "Round off" row should be printed.
  bool get hasRoundOff => roundOff.abs() >= 0.005;

  /// Portion of [totalDueAmount] owed from earlier bills (0 when none).
  double get previousDueAmount =>
      previousDueOf(totalDue: totalDueAmount, billPending: pendingAmount);

  /// Customer has a running balance to print ("TOTAL DUE till date").
  bool get hasTotalDue => totalDueAmount != null && totalDueAmount! > 0;

  double get extraChargesTotal =>
      extraCharges.fold(0.0, (sum, c) => sum + c.amount);

  bool get hasExtraCharges => extraCharges.any((c) => c.amount > 0);

  String get numberLabel =>
      numberLabelText ?? (isQuotation ? 'Quotation No' : 'Bill No');

  String get documentHeaderTitle =>
      documentTitle ?? (isQuotation ? 'QUOTATION' : 'INVOICE');

  // Create from Bill entity
  factory PrintBillData.fromBill(
    dynamic bill, {
    bool isReturn = false,
    double? refund,
    double? totalDueAmount,
    int? employeeToken,
  }) {
    // Extract payment info from bill if available. Accept int/num so a
    // loosely typed bill cannot drop Paid / Pending on the printed receipt.
    double? paidAmount = _readBillMoney(bill, paid: true);
    double? pendingAmount = _readBillMoney(bill, paid: false);

    final extras = _extraChargesFrom(bill);
    final extrasTotal = extras.fold<double>(0.0, (t, c) => t + c.amount);
    // Service charges are stored as bill items but are NOT in bill.totalAmount.
    var serviceTotal = 0.0;
    try {
      for (final item in (bill.items as List)) {
        if (BillServiceCharge.isServiceItem(
          productId: item.productId as String?,
        )) {
          serviceTotal += (item.subtotal as num).toDouble();
        }
      }
    } catch (_) {}
    final exclusiveTax =
        ((bill.isGstApplied as bool?) ?? false) &&
        !((bill.isTaxInclusive as bool?) ?? false);
    final totals = computeBillPrintTotals(
      productsTotal: (bill.totalAmount as num).toDouble(),
      serviceChargesTotal: serviceTotal,
      extraChargesTotal: extrasTotal,
      discountAmount: ((bill.discountAmount as num?) ?? 0).toDouble(),
      exclusiveTax: exclusiveTax,
      taxAmount: ((bill.totalTaxAmount as num?) ?? 0).toDouble(),
      finalAmount: (bill.finalAmount as num).toDouble(),
    );
    String? customerKey;
    try {
      final raw = (bill.customerId as String?)?.trim();
      if (raw != null && raw.isNotEmpty) customerKey = raw;
    } catch (_) {}
    String? patient;
    String? doctor;
    String? rx;
    try {
      patient = bill.patientName as String?;
      doctor = bill.doctorName as String?;
      rx = bill.rxNumber as String?;
    } catch (_) {}

    // Print-only fallback: unpaid bills that stored 0/0 still show the
    // unpaid total as pending. Never rewrite the saved bill or ledger.
    // Returned goods are not owed: a fully returned bill stays at 0/0.
    var payable = (bill.finalAmount as num).toDouble();
    try {
      payable -= (bill.totalReturnedAmount as num).toDouble();
    } catch (_) {}
    if (!isReturn &&
        (paidAmount ?? 0) <= 0.009 &&
        (pendingAmount ?? 0) <= 0.009 &&
        payable > 0.009) {
      paidAmount = 0;
      pendingAmount = payable;
    } else {
      paidAmount ??= 0;
      pendingAmount ??= 0;
    }

    return PrintBillData(
      billNumber: bill.billNumber as String,
      barcode: _barcodeOf(bill),
      dateTime: bill.billDate as DateTime,
      customerName: bill.customerName as String?,
      customerPhone: bill.customerContact as String?,
      items: (bill.items as List)
          .map((item) => PrintBillItem.fromBillItem(item))
          .toList(),
      subtotal: totals.subtotal,
      discountAmount: bill.discountAmount as double?,
      discountPercent: bill.discountPercent as double?,
      taxAmount: ((bill.totalTaxAmount as num?)?.toDouble() ?? 0) > 0
          ? (bill.totalTaxAmount as num).toDouble()
          : null,
      taxPercent: () {
        final c = (bill.cgstPercent as num?)?.toDouble() ?? 0;
        final s = (bill.sgstPercent as num?)?.toDouble() ?? 0;
        final i = (bill.igstPercent as num?)?.toDouble() ?? 0;
        final t = c + s + i;
        return t > 0 ? t : null;
      }(),
      grandTotal: (bill.finalAmount as num).toDouble(),
      notes: bill.notes as String?,
      paymentMethod: _paymentModeLabel(bill),
      isReturnBill: isReturn,
      refundAmount: refund,
      paidAmount: paidAmount,
      pendingAmount: pendingAmount,
      totalDueAmount: totalDueAmount,
      employeeToken: employeeToken,
      isGstApplied: (bill.isGstApplied as bool?) ?? false,
      isTaxInclusive: (bill.isTaxInclusive as bool?) ?? false,
      cgstPercent: (bill.cgstPercent as double?) ?? 0.0,
      sgstPercent: (bill.sgstPercent as double?) ?? 0.0,
      igstPercent: (bill.igstPercent as double?) ?? 0.0,
      otherTaxPercent: (bill.otherTaxPercent as double?) ?? 0.0,
      otherTaxName: (bill.otherTaxName as String?) ?? '',
      cgstAmount: (bill.cgstAmount as double?) ?? 0.0,
      sgstAmount: (bill.sgstAmount as double?) ?? 0.0,
      igstAmount: (bill.igstAmount as double?) ?? 0.0,
      otherTaxAmount: (bill.otherTaxAmount as double?) ?? 0.0,
      totalTaxAmount: (bill.totalTaxAmount as double?) ?? 0.0,
      customerGstin: bill.customerGstin as String?,
      extraCharges: extras,
      customerId: customerKey,
      roundOff: totals.roundOff,
      patientName: patient,
      doctorName: doctor,
      rxNumber: rx,
    );
  }

  /// Only a saved bill can be found again.
  static String? _barcodeOf(dynamic bill) =>
      bill is Bill && (bill.localId ?? 0) > 0
      ? BillBarcode.encode(bill.createdAt)
      : null;

  static List<BillExtraCharge> _extraChargesFrom(dynamic bill) {
    try {
      final raw = bill.extraCharges;
      if (raw is List<BillExtraCharge>) {
        return List<BillExtraCharge>.from(
          raw,
        ).where((c) => c.label.trim().isNotEmpty && c.amount > 0).toList();
      }
      if (raw is List) {
        final out = <BillExtraCharge>[];
        for (final e in raw) {
          if (e is BillExtraCharge) {
            if (e.label.trim().isNotEmpty && e.amount > 0) out.add(e);
          } else if (e is Map) {
            final c = BillExtraCharge.fromJson(Map<String, dynamic>.from(e));
            if (c.label.trim().isNotEmpty && c.amount > 0) out.add(c);
          }
        }
        return out;
      }
    } catch (_) {}
    return const [];
  }

  static double? _readBillMoney(dynamic bill, {required bool paid}) {
    try {
      final raw = paid ? bill.paidAmount : bill.pendingAmount;
      if (raw == null) return null;
      if (raw is num) return raw.toDouble();
      return double.tryParse(raw.toString());
    } catch (_) {
      return null;
    }
  }

  static String? _paymentModeLabel(dynamic bill) {
    try {
      final raw = bill.paymentMode;
      if (raw is! String || raw.trim().isEmpty) return null;
      switch (raw.trim().toUpperCase()) {
        case 'CASH':
          return 'Cash';
        case 'UPI':
          return 'UPI';
        case 'CARD':
          return 'Card';
        case 'ONLINE':
          return 'Online Transfer';
        case 'CHEQUE':
          return 'Cheque';
        case 'OTHER':
          return 'Other';
        default:
          return raw.trim();
      }
    } catch (_) {
      return null;
    }
  }

  // Get total quantity of items (as double to support decimal quantities)
  double get totalQuantity =>
      items.fold(0.0, (total, item) => total + item.quantity);

  /// Footer quantity in the same units printed on each line (pack / gm / ml).
  double get printedTotalQuantity =>
      items.fold(0.0, (total, item) => total + item.printedQuantity);

  // Get total quantity as int (for backward compatibility)
  int get totalQuantityInt => totalQuantity.round();

  // Total returned quantity across all items (as double)
  double get totalReturnedQuantity =>
      items.fold(0.0, (total, item) => total + item.returnedQuantity);

  // Total returned quantity as int (for backward compatibility)
  int get totalReturnedQuantityInt => totalReturnedQuantity.round();

  // Total refund amount for all returned items
  double get totalReturnedAmount =>
      items.fold(0.0, (total, item) => total + item.returnedAmount);

  // Whether any item in this bill has returns
  bool get hasAnyReturns => items.any((item) => item.hasReturns);

  // Check if discount is applied
  bool get hasDiscount => discountAmount != null && discountAmount! > 0;

  // Check if tax is applied
  bool get hasTax =>
      (taxAmount != null && taxAmount! > 0) || totalTaxAmount > 0;

  // Check if payment info is available
  bool get hasPaymentInfo =>
      !isQuotation && (paidAmount != null || pendingAmount != null);

  // Check if there's pending amount still owed
  bool get hasPendingAmount => pendingAmount != null && pendingAmount! > 0;

  /// Balance Due prints only while money is still owed; Paid always prints.
  bool get showPendingAmount => !isQuotation && (pendingAmount ?? 0) > 0.009;

  // Whether GST breakdown should be displayed
  bool get hasGst =>
      totalTaxAmount > 0 ||
      (isGstApplied &&
          (cgstAmount > 0 ||
              sgstAmount > 0 ||
              igstAmount > 0 ||
              otherTaxAmount > 0));

  Map<String, dynamic> toJson() {
    return {
      'billNumber': billNumber,
      'dateTime': dateTime.toIso8601String(),
      'customerName': customerName,
      'customerPhone': customerPhone,
      'items': items.map((item) => item.toJson()).toList(),
      'subtotal': subtotal,
      'discountAmount': discountAmount,
      'discountPercent': discountPercent,
      'taxAmount': taxAmount,
      'taxPercent': taxPercent,
      'grandTotal': grandTotal,
      'paymentMethod': paymentMethod,
      'notes': notes,
      'isReturnBill': isReturnBill,
      'refundAmount': refundAmount,
      'paidAmount': paidAmount,
      'pendingAmount': pendingAmount,
      'totalDueAmount': totalDueAmount,
    };
  }
}
