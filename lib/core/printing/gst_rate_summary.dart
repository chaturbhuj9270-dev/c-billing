import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';

import 'models/print_bill_data.dart';

/// One GST rate of a bill. Print only. Feature: print-formats.
typedef GstRateRow = ({
  double cgstPercent,
  double sgstPercent,
  double igstPercent,
  double taxable,
  double cgst,
  double sgst,
  double igst,
});

/// GST of one line as it was charged: after the bill discount and, when prices
/// include GST, taken out of the price instead of added to it.
({double taxable, double cgst, double sgst}) printedItemTax(
  PrintBillData bill,
  PrintBillItem item,
) {
  final all = bill.items
      .where(_isProduct)
      .fold<double>(0, (t, i) => t + i.amount);
  final kept = all <= 0 ? 1.0 : 1 - (bill.discountAmount ?? 0) / all;
  final net = item.amount * kept;
  final taxable = bill.isTaxInclusive ? net / (1 + item.gstPercent / 100) : net;
  return (
    taxable: taxable,
    cgst: taxable * item.cgstPercent / 100,
    sgst: taxable * item.sgstPercent / 100,
  );
}

/// Whether the GST rates of the lines explain the tax stored on the bill. False
/// when the tax was set for the whole bill.
bool itemTaxMatchesBill(PrintBillData bill) {
  if (!bill.hasGst) return false;
  final stored = bill.cgstAmount + bill.sgstAmount + bill.igstAmount;
  final lines = _taxed(bill).fold<double>(0, (t, i) {
    final tax = printedItemTax(bill, i);
    return t + tax.cgst + tax.sgst;
  });
  return stored > 0 && (stored - lines).abs() <= 0.05;
}

/// GST of the bill per rate, lowest rate first. One row with the stored amounts
/// when the lines do not explain them; empty without GST.
List<GstRateRow> gstRateSummary(PrintBillData bill) {
  if (bill.cgstAmount + bill.sgstAmount + bill.igstAmount <= 0 ||
      !bill.hasGst) {
    return const [];
  }
  if (!itemTaxMatchesBill(bill)) {
    return [
      (
        cgstPercent: bill.cgstPercent,
        sgstPercent: bill.sgstPercent,
        igstPercent: bill.igstPercent,
        taxable: bill.taxableAmount,
        cgst: bill.cgstAmount,
        sgst: bill.sgstAmount,
        igst: bill.igstAmount,
      ),
    ];
  }
  // Another state: the same rates are charged as IGST.
  final interstate = bill.igstAmount > 0;
  final rows = <(double, double), GstRateRow>{};
  for (final item in _taxed(bill)) {
    final tax = printedItemTax(bill, item);
    final key = interstate
        ? (item.gstPercent, 0.0)
        : (item.cgstPercent, item.sgstPercent);
    final old = rows[key];
    rows[key] = (
      cgstPercent: interstate ? 0 : item.cgstPercent,
      sgstPercent: interstate ? 0 : item.sgstPercent,
      igstPercent: interstate ? item.gstPercent : 0,
      taxable: (old?.taxable ?? 0) + tax.taxable,
      cgst: (old?.cgst ?? 0) + (interstate ? 0 : tax.cgst),
      sgst: (old?.sgst ?? 0) + (interstate ? 0 : tax.sgst),
      igst: (old?.igst ?? 0) + (interstate ? tax.cgst + tax.sgst : 0),
    );
  }
  double rate(GstRateRow r) => r.cgstPercent + r.sgstPercent + r.igstPercent;
  return rows.values.toList()..sort((a, b) => rate(a).compareTo(rate(b)));
}

bool _isProduct(PrintBillItem i) =>
    !BillServiceCharge.isServiceItem(productId: i.productId);

Iterable<PrintBillItem> _taxed(PrintBillData bill) =>
    bill.items.where((i) => _isProduct(i) && i.hasItemGst);
