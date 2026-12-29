import 'package:c_billing/features/billing/domain/entities/bill_item.dart';

/// Counts a sold line in the unit it was sold in while goods come back.
///
/// Bills store the base quantity: 1 Strip of 10 is 10 tablets. Counting those
/// let the cashier raise the return of one sold item up to 10.
class ReturnLineQuantity {
  ReturnLineQuantity._();

  /// Base quantity of one sold unit, 1 for lines sold in the base unit.
  static double factor(BillItem item) {
    final linked = item.linkedUnitFactor;
    if (linked != null) return linked;
    final pack = item.unitsPerPack;
    final sell = item.sellUnit?.trim().toLowerCase() ?? '';
    final base = item.unit?.trim().toLowerCase() ?? '';
    if (pack <= 1 || sell.isEmpty || base.isEmpty || sell == base) return 1;
    if (sell == 'gm' || sell == 'ml') return 1;
    // A line that is no whole number of packs was not counted in packs.
    return _isWhole(item.quantity / pack) ? pack.toDouble() : 1;
  }

  static bool isPack(BillItem item) =>
      item.linkedUnitFactor == null && factor(item) > 1;

  /// Base quantity after one tap on plus: never above what is left.
  static double increase(BillItem item, double current, {bool loose = false}) {
    final next = current + (loose ? 1 : factor(item));
    final left = item.remainingQuantity;
    return next > left ? left : next;
  }

  /// Base quantity after one tap on minus.
  static double decrease(BillItem item, double current, {bool loose = false}) {
    final next = current - (loose ? 1 : factor(item));
    return next < 0.001 ? 0 : next;
  }

  /// Number shown for [baseQty], in packs unless [loose].
  static String count(BillItem item, double baseQty, {bool loose = false}) =>
      _format(loose ? baseQty : baseQty / factor(item));

  /// "1 Strip"; loose pieces of a pack are named as such ("3 Tablet").
  static String label(BillItem item, double baseQty) {
    final f = factor(item);
    // Feet and Meter are measures, so any part of one is named in the sold unit.
    if (item.linkedUnitFactor != null) {
      return '${_format(baseQty / f)} ${item.sellUnit!.trim()}';
    }
    final whole = _isWhole(baseQty / f);
    final unit = (f > 1 && whole ? item.sellUnit : item.unit)?.trim() ?? '';
    final number = _format(whole ? baseQty / f : baseQty);
    return unit.isEmpty ? number : '$number $unit';
  }

  /// Quantity of several lines, each counted in its sold unit.
  static String total(
    Iterable<BillItem> items,
    double Function(BillItem item) baseQty,
  ) => _format(
    items.fold(0.0, (sum, item) => sum + baseQty(item) / factor(item)),
  );

  static bool _isWhole(double v) => (v - v.roundToDouble()).abs() < 0.0005;

  static String _format(double v) {
    if (_isWhole(v)) return v.round().toString();
    return v
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}
