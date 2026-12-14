/// Pure guard: reject return lines that exceed remaining (sold − already returned).
///
/// Used by [InventoryIntegrationService.processReturn] before any stock/ledger
/// mutation so a retry after a successful return cannot double-apply.
class ReturnQtyGuard {
  ReturnQtyGuard._();

  /// Bill line snapshot for matching return requests.
  static String? validate({
    required List<ReturnQtyBillLine> billLines,
    required List<ReturnQtyRequest> requests,
  }) {
    // Working copy of remaining so multiple requests against the same line sum.
    final remaining = <int, double>{
      for (var i = 0; i < billLines.length; i++)
        i: (billLines[i].quantity - billLines[i].returnedQuantity)
            .clamp(0.0, double.infinity),
    };

    for (final req in requests) {
      if (req.returnQuantity <= 0.001) continue;

      final index = _matchIndex(billLines, req, remaining);
      if (index < 0) {
        return 'Cannot return "${req.productName}": line not found on bill.';
      }
      final left = remaining[index]!;
      if (req.returnQuantity > left + 0.001) {
        final sold = billLines[index].quantity;
        final already = billLines[index].returnedQuantity;
        return 'Cannot return more than remaining for "${req.productName}". '
            'Sold: ${_fmt(sold)}, already returned: ${_fmt(already)}, '
            'max returnable: ${_fmt(left)}.';
      }
      remaining[index] = left - req.returnQuantity;
    }
    return null;
  }

  static int _matchIndex(
    List<ReturnQtyBillLine> billLines,
    ReturnQtyRequest req,
    Map<int, double> remaining,
  ) {
    final lineId = req.billItemId ?? req.itemId;
    if (lineId != null && lineId.isNotEmpty) {
      for (var i = 0; i < billLines.length; i++) {
        final key = billLines[i].itemId ?? '';
        if (key.isNotEmpty && key == lineId) return i;
      }
    }
    // Prefer a line that still has remaining for this product.
    for (var i = 0; i < billLines.length; i++) {
      if (billLines[i].productId == req.productId &&
          (remaining[i] ?? 0) > 0.001) {
        return i;
      }
    }
    for (var i = 0; i < billLines.length; i++) {
      if (billLines[i].productId == req.productId) return i;
    }
    return -1;
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}

class ReturnQtyBillLine {
  final String? itemId;
  final String productId;
  final double quantity;
  final double returnedQuantity;

  const ReturnQtyBillLine({
    this.itemId,
    required this.productId,
    required this.quantity,
    required this.returnedQuantity,
  });
}

class ReturnQtyRequest {
  final String productId;
  final String productName;
  final double returnQuantity;
  final String? billItemId;
  final String? itemId;

  const ReturnQtyRequest({
    required this.productId,
    required this.productName,
    required this.returnQuantity,
    this.billItemId,
    this.itemId,
  });
}
