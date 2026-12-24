import '../services/bill_report_settings_service.dart';
import 'models/print_bill_data.dart';
import 'pharmacy_print_columns.dart';

/// Small line under a receipt item: "Bottle · Batch: B12 · Exp: 03/27 · GST 5%".
/// Parts without data are left out. Company, HSN and MRP follow the Bill Print
/// Settings columns; batch and expiry follow [PharmacyPrintColumns].
/// Shared by the POS PDF and the Bluetooth receipt. Feature: print-formats.
String receiptItemDetails(
  PrintBillItem item,
  PrintBillData bill, {
  required bool isPharmacy,
  String separator = ' · ',
  String hsnLabel = 'HSN',
  String batchLabel = 'Batch',
  String expLabel = 'Exp',
  String mrpLabel = 'MRP',
}) {
  final settings = BillReportSettingsService.instance;
  bool shows(String id) => PharmacyPrintColumns.show(
    id,
    items: [item],
    settingVisible: settings.isColumnVisible(id),
    isPharmacy: isPharmacy,
  );
  final unit = item.displayUnitLabel;
  final hsn = item.hsnCode?.trim() ?? '';
  final company = item.companyName?.trim() ?? '';
  return [
    if (unit != '-') unit,
    if (company.isNotEmpty && settings.isColumnVisible('company')) company,
    if (hsn.isNotEmpty && settings.isColumnVisible('hsn_code'))
      '$hsnLabel: $hsn',
    if (shows(PharmacyPrintColumns.batchNo))
      '$batchLabel: ${item.batchNumber!.trim()}',
    if (shows(PharmacyPrintColumns.expiry))
      '$expLabel: ${PharmacyPrintColumns.formatExpiry(item.expiryDate)}',
    if (item.hasMrp && settings.isColumnVisible(PharmacyPrintColumns.mrp))
      '$mrpLabel: ${PharmacyPrintColumns.formatMrp(item.mrp)}',
    if (item.hasItemGst && (bill.hasGst || bill.isQuotation))
      'GST ${formatReceiptPercent(item.gstPercent)}%',
  ].join(separator);
}

/// Tax figures of a receipt: "Taxable 200.00", "CGST 2.5% 5.00", …
/// Empty when the bill has no GST.
List<String> receiptTaxParts(
  PrintBillData bill, {
  String taxableLabel = 'Taxable',
  String taxLabel = 'Tax',
}) {
  if (!bill.hasGst) return const [];
  String part(String name, double percent, double amount) => [
    name,
    if (percent > 0) '${formatReceiptPercent(percent)}%',
    amount.toStringAsFixed(2),
  ].join(' ');
  final taxable = bill.taxableAmount;
  return [
    if (taxable > 0) '$taxableLabel ${taxable.toStringAsFixed(2)}',
    if (bill.cgstAmount > 0) part('CGST', bill.cgstPercent, bill.cgstAmount),
    if (bill.sgstAmount > 0) part('SGST', bill.sgstPercent, bill.sgstAmount),
    if (bill.igstAmount > 0) part('IGST', bill.igstPercent, bill.igstAmount),
    if (bill.otherTaxAmount > 0)
      part(
        bill.otherTaxName.isNotEmpty ? bill.otherTaxName : taxLabel,
        bill.otherTaxPercent,
        bill.otherTaxAmount,
      ),
  ];
}

/// 2.5 → "2.5", 5.0 → "5", 10.0 → "10".
String formatReceiptPercent(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// 60.0 → "60", 60.5 → "60.50" (amount beside the payment QR).
String formatReceiptQrAmount(double value) {
  final whole = (value - value.roundToDouble()).abs() < 0.005;
  return value.toStringAsFixed(whole ? 0 : 2);
}

/// Whole numbers without decimals: 4.0 → "4", 0.25 → "0.25".
String formatReceiptQty(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
