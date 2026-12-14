/// Maps ADJUSTED amounts between the local signed ledger and Firestore.
///
/// Local ledger stores signed adjustments (`+=` on pending): positive increases
/// what the customer owes (e.g. orphanPaid reverse on bill delete), negative
/// is a credit/write-off. Older cloud docs stored ADJUSTED as a positive
/// magnitude that always meant credit — [fromServer] keeps that legacy path
/// when [amountIsSigned] is absent/false.
class AdjustedAmountSync {
  AdjustedAmountSync._();

  static const String amountIsSignedField = 'amountIsSigned';

  /// Push: keep the local signed amount (do not force abs).
  static double toServerAmount(double localSignedAmount) => localSignedAmount;

  /// Pull: preserve signed amounts; legacy positive magnitude = credit.
  static double fromServer({
    required double serverAmount,
    required bool amountIsSigned,
  }) {
    if (amountIsSigned) return serverAmount;
    if (serverAmount > 0) return -serverAmount;
    return serverAmount;
  }

  /// Twin-match target for an unsynced local ADJUSTED row.
  static double twinMatchAmount({
    required double serverAmount,
    required bool amountIsSigned,
  }) =>
      fromServer(serverAmount: serverAmount, amountIsSigned: amountIsSigned);

  static bool readAmountIsSigned(Map<String, dynamic> data) =>
      data[amountIsSignedField] == true;
}
