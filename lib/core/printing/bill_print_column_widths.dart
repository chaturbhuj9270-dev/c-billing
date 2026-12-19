import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

/// Proportional (flex) column widths for Normal A4 invoice + bill report PDFs.
/// Pure — no PDF / Firestore I/O. Weights are relative; callers wrap in
/// `pw.FlexColumnWidth`. Avoids fixed px widths that crush or leave gaps when
/// the visible column count changes (1–6 cap + custom_*).
class BillPrintColumnWidths {
  BillPrintColumnWidths._();

  /// Relative flex weight for a settings / invoice column id.
  /// product_name is widest; numeric / short codes are compact; custom_* medium.
  static double flexWeight(String columnId) {
    if (BillReportCustomFields.isCustomColumnId(columnId)) {
      return 1.4;
    }
    switch (columnId) {
      case 'product_name':
        return 3.2;
      case 'company':
        return 1.6;
      case 'hsn_code':
      case 'batch_no':
        return 1.1;
      case 'sr_no':
        return 0.55;
      case 'quantity':
        return 1.2;
      case 'unit':
        return 0.75;
      case 'expiry':
        return 0.85;
      case 'mrp':
      case 'rate':
      case 'discount':
      case 'tax':
      case 'amount':
        return 1.0;
      default:
        return 1.0;
    }
  }

  /// Normalized flexes that sum to 1.0 (empty → empty). Useful for tests and
  /// callers that want fraction-of-table semantics.
  static List<double> normalizedFlexWeights(Iterable<String> columnIds) {
    final ids = columnIds.toList(growable: false);
    if (ids.isEmpty) return const [];
    final raw = [for (final id in ids) flexWeight(id)];
    final sum = raw.fold<double>(0, (a, b) => a + b);
    if (sum <= 0) {
      final equal = 1.0 / ids.length;
      return List<double>.filled(ids.length, equal);
    }
    return [for (final w in raw) w / sum];
  }

  /// Index → relative flex weight for a visible column id list (print order).
  static Map<int, double> flexByIndex(Iterable<String> columnIds) {
    final ids = columnIds.toList(growable: false);
    return {for (var i = 0; i < ids.length; i++) i: flexWeight(ids[i])};
  }
}
