/// One in-memory return-cart line before [PurchaseReturnService.processReturn].
class ReturnCartLine {
  final String id;
  final String productId;
  final String productName;
  final String companyName;
  final String modelName;
  /// Hint batch ids for the UI; processReturn re-splits across reverse-FIFO.
  final String batchId;
  final int localBatchId;
  final double quantity;
  final double availableQty;
  final double rate;
  /// Line credit (may include GST when rates applied), same basis as today.
  final double amount;
  final double cgstPercent;
  final double sgstPercent;

  const ReturnCartLine({
    required this.id,
    required this.productId,
    required this.productName,
    this.companyName = '',
    this.modelName = '',
    required this.batchId,
    required this.localBatchId,
    required this.quantity,
    required this.availableQty,
    required this.rate,
    required this.amount,
    this.cgstPercent = 0,
    this.sgstPercent = 0,
  });

  ReturnCartLine copyWith({
    double? quantity,
    double? amount,
  }) {
    return ReturnCartLine(
      id: id,
      productId: productId,
      productName: productName,
      companyName: companyName,
      modelName: modelName,
      batchId: batchId,
      localBatchId: localBatchId,
      quantity: quantity ?? this.quantity,
      availableQty: availableQty,
      rate: rate,
      amount: amount ?? this.amount,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
    );
  }
}
