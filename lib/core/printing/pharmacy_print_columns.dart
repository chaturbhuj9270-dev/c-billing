import 'package:c_billing/core/printing/models/print_bill_data.dart';

/// Which batch / expiry / MRP columns an invoice prints. Pure — no I/O.
///
/// A column prints only when at least one line carries that data AND either
/// the shop is a pharmacy or the column is turned on in Bill Report Settings
/// (default off), so general-shop invoices stay unchanged.
class PharmacyPrintColumns {
  PharmacyPrintColumns._();

  static const String batchNo = 'batch_no';
  static const String expiry = 'expiry';
  static const String mrp = 'mrp';

  static const List<String> ids = [batchNo, expiry, mrp];

  static bool _lineHas(PrintBillItem item, String id) {
    switch (id) {
      case batchNo:
        return item.hasBatchNumber;
      case expiry:
        return item.hasExpiry;
      case mrp:
        return item.hasMrp;
    }
    return false;
  }

  static bool show(
    String id, {
    required Iterable<PrintBillItem> items,
    required bool settingVisible,
    required bool isPharmacy,
  }) {
    if (!settingVisible && !isPharmacy) return false;
    return items.any((i) => _lineHas(i, id));
  }

  /// Column ids that print, in [ids] order.
  static List<String> visible({
    required Iterable<PrintBillItem> items,
    required bool Function(String id) settingVisible,
    required bool isPharmacy,
  }) {
    return [
      for (final id in ids)
        if (show(
          id,
          items: items,
          settingVisible: settingVisible(id),
          isPharmacy: isPharmacy,
        ))
          id,
    ];
  }

  /// MM/yy, the usual strip format.
  static String formatExpiry(DateTime? d) {
    if (d == null) return '';
    final mm = d.month.toString().padLeft(2, '0');
    final yy = (d.year % 100).toString().padLeft(2, '0');
    return '$mm/$yy';
  }

  static String formatMrp(double? v) {
    if (v == null || v <= 0) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  }

  static String cell(PrintBillItem item, String id) {
    switch (id) {
      case batchNo:
        return item.hasBatchNumber ? item.batchNumber!.trim() : '-';
      case expiry:
        return item.hasExpiry ? formatExpiry(item.expiryDate) : '-';
      case mrp:
        return item.hasMrp ? formatMrp(item.mrp) : '-';
    }
    return '-';
  }

  /// One-line summary for receipts: "B:AB12 Exp:03/27 MRP:120".
  static String detailLine(
    PrintBillItem item,
    List<String> visibleIds, {
    String batchLabel = 'B',
    String expLabel = 'Exp',
    String mrpLabel = 'MRP',
  }) {
    final parts = <String>[];
    for (final id in visibleIds) {
      if (!_lineHas(item, id)) continue;
      final label = id == batchNo
          ? batchLabel
          : (id == expiry ? expLabel : mrpLabel);
      parts.add('$label:${cell(item, id)}');
    }
    return parts.join(' ');
  }
}
