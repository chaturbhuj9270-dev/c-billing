import '../../../billing/offline/entities/bill_entity.dart';
import '../entities/customer_transaction_entity.dart';

/// Finds the bill a ledger row of one customer belongs to.
///
/// A row written before its bill was uploaded keeps the number the bill had on
/// that phone (`local_5`), also in the cloud. After a new sign-in or on
/// another phone, bill 5 can be a different bill. The "bill created" row with
/// the same number tells which one is meant: it has the bill's total and was
/// written at the same moment.
class BillLedgerLinks {
  BillLedgerLinks({
    required this.bills,
    required Iterable<CustomerTransactionEntity> rows,
  }) {
    for (final row in rows) {
      if (row.transactionType != TransactionType.billCreated) continue;
      final number = _localNumber(row.referenceId);
      if (number != null) (_created[number] ??= []).add(row);
    }
  }

  static const Duration _sameMoment = Duration(minutes: 10);

  /// Bills of the customer on this phone.
  final List<BillEntity> bills;

  final Map<int, List<CustomerTransactionEntity>> _created = {};
  final Map<String, BillEntity?> _found = {};

  /// Null when the reference is empty, an opening balance, or a bill that is
  /// not on this phone.
  BillEntity? billFor(String? referenceId) {
    if (referenceId == null || referenceId.isEmpty) return null;
    return _found.putIfAbsent(referenceId, () => _find(referenceId));
  }

  BillEntity? _find(String referenceId) {
    for (final bill in bills) {
      if (bill.serverId == referenceId) return bill;
    }
    final number = _localNumber(referenceId);
    if (number == null) return null;

    BillEntity? sameNumber;
    for (final bill in bills) {
      if (bill.id == number) sameNumber = bill;
    }
    final created = _created[number];
    if (created == null) return sameNumber;

    BillEntity? nearest;
    var nearestGap = _sameMoment;
    for (final row in created) {
      for (final bill in bills) {
        if ((bill.finalAmount - row.amount).abs() > 0.05) continue;
        final gap = bill.createdAt.difference(row.createdAt).abs();
        if (gap > nearestGap) continue;
        nearest = bill;
        nearestGap = gap;
      }
    }
    if (nearest != null) return nearest;

    // The total was changed later: the number and the time still agree.
    if (sameNumber != null &&
        created.any(
          (row) =>
              sameNumber!.createdAt.difference(row.createdAt).abs() <=
              _sameMoment,
        )) {
      return sameNumber;
    }
    return null;
  }

  static int? _localNumber(String? referenceId) {
    if (referenceId == null) return null;
    return int.tryParse(
      referenceId.startsWith('local_') ? referenceId.substring(6) : referenceId,
    );
  }
}
