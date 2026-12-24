// Printed bills always carry Paid, and Balance Due only while money is owed. Feature: print-formats.
import 'dart:io';

import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:flutter_test/flutter_test.dart';

class _IntMoneyBill {
  List<dynamic> get items => [_IntMoneyItem()];
  String get billNumber => 'B-9';
  DateTime get billDate => DateTime(2026, 12, 23);
  String? get customerName => 'Asha';
  String? get customerContact => null;
  String? get customerId => null;
  double get totalAmount => 250;
  int get finalAmount => 250;
  int get paidAmount => 0;
  int get pendingAmount => 0;
  double get discountAmount => 0;
  double get discountPercent => 0;
  double get totalTaxAmount => 0;
  bool get isGstApplied => false;
  bool get isTaxInclusive => false;
  double get cgstPercent => 0;
  double get sgstPercent => 0;
  double get igstPercent => 0;
  double get otherTaxPercent => 0;
  String get otherTaxName => '';
  double get cgstAmount => 0;
  double get sgstAmount => 0;
  double get igstAmount => 0;
  double get otherTaxAmount => 0;
  String? get customerGstin => null;
  String? get notes => null;
  String get paymentMode => 'CASH';
  String? get patientName => null;
  String? get doctorName => null;
  String? get rxNumber => null;
  List get extraCharges => const [];
}

class _IntMoneyItem {
  String get productId => 'p1';
  String get productName => 'Rice';
  String? get companyName => null;
  double get sellingPrice => 250;
  double get quantity => 1;
  double get subtotal => 250;
  double get returnedQuantity => 0;
  double get cgstPercent => 0;
  double get sgstPercent => 0;
  String? get hsnCode => null;
  String? get unit => null;
  String? get sellUnit => null;
  int get unitsPerPack => 1;
  String? get batchNumber => null;
  String? get expiryDate => null;
  double? get mrp => null;
}

Bill _savedBill({required double paid, required double pending}) {
  final now = DateTime(2026, 12, 23, 18);
  return Bill(
    id: '7',
    localId: 7,
    items: [
      BillItem(
        id: 'i1',
        billId: '7',
        productId: 'p1',
        productName: 'Rice',
        sellingPrice: 250,
        quantity: 1,
        subtotal: 250,
      ),
    ],
    totalQuantity: 1,
    totalAmount: 250,
    finalAmount: 250,
    billDate: now,
    createdAt: now,
    updatedAt: now,
    paidAmount: paid,
    pendingAmount: pending,
    paymentStatus: pending > 0.009
        ? (paid > 0.009 ? PaymentStatus.partiallyPaid : PaymentStatus.pending)
        : PaymentStatus.paid,
  );
}

void main() {
  test('fromBill copies paid and pending from a saved unpaid bill', () {
    final d = PrintBillData.fromBill(_savedBill(paid: 0, pending: 250));
    expect(d.paidAmount, 0);
    expect(d.pendingAmount, 250);
    expect(d.hasPaymentInfo, isTrue);
    expect(d.showPendingAmount, isTrue);
  });

  test('fromBill keeps a partial split for print', () {
    final d = PrintBillData.fromBill(_savedBill(paid: 200, pending: 50));
    expect(d.paidAmount, 200);
    expect(d.pendingAmount, 50);
  });

  test('fromBill hides Balance Due on a fully paid bill', () {
    final d = PrintBillData.fromBill(_savedBill(paid: 250, pending: 0));
    expect(d.paidAmount, 250);
    expect(d.pendingAmount, 0);
    expect(d.hasPaymentInfo, isTrue);
    expect(d.showPendingAmount, isFalse);
    expect(d.hasPendingAmount, isFalse);
  });

  test('fromBill treats stored 0/0 as unpaid pending for print only', () {
    final d = PrintBillData.fromBill(_IntMoneyBill());
    expect(d.paidAmount, 0);
    expect(d.pendingAmount, 250);
    expect(d.grandTotal, 250);
  });

  test('POS, Normal and thermal receipts print paid and pending rows', () {
    final pdf = File(
      'lib/core/printing/services/pdf_bill_service.dart',
    ).readAsStringSync();
    final thermal = File(
      'lib/core/printing/formatters/esc_pos_bill_formatter.dart',
    ).readAsStringSync();
    expect(pdf.contains('billData.showPendingAmount'), isTrue);
    expect(pdf.contains('billData.paidAmount ?? 0'), isTrue);
    expect(thermal.contains('d.showPendingAmount'), isTrue);
    expect(thermal.contains("_kv('Paid'"), isTrue);
    expect(thermal.contains('Balance due (this bill)'), isTrue);
  });
}
