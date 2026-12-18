import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';

/// Pure math for post-print payment status (after receipt is shown).
///
/// Print/save creates the bill as unpaid; payment is applied later via
/// [BillOfflineController.updatePayment] + optional ledger credit.
class BillPostPrintPayment {
  BillPostPrintPayment._();

  /// Clamp received cash to [0, chargeable].
  static double clampPaid({
    required bool isFullPayment,
    required double receivedAmount,
    required double chargeable,
  }) {
    if (chargeable <= 0) return 0;
    if (isFullPayment) return chargeable;
    final paid = receivedAmount.clamp(0.0, chargeable).toDouble();
    return paid;
  }

  static double pendingFor({
    required double paidAmount,
    required double chargeable,
  }) {
    final pending = chargeable - paidAmount;
    return pending > 0 ? pending : 0;
  }

  static BillPaymentStatus statusFor({
    required double paidAmount,
    required double chargeable,
  }) {
    final pending = pendingFor(paidAmount: paidAmount, chargeable: chargeable);
    if (pending <= 0.009) return BillPaymentStatus.paid;
    if (paidAmount > 0.009) return BillPaymentStatus.partiallyPaid;
    return BillPaymentStatus.pending;
  }

  /// Walk-in (no customer) cannot leave a pending balance.
  static String? validate({
    required bool hasCustomer,
    required double paidAmount,
    required double chargeable,
  }) {
    final pending = pendingFor(paidAmount: paidAmount, chargeable: chargeable);
    if (pending > 0.009 && !hasCustomer) {
      return 'Select a customer for partial or unpaid bills so the ledger updates';
    }
    if (paidAmount - chargeable > 0.009) {
      return 'Received amount cannot exceed the bill total';
    }
    return null;
  }
}
