import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';

/// How the money of a bill was received. Only a label: no amount depends on it.
/// Feature: bill-payment-type.
abstract final class BillPaymentType {
  /// What a shop can choose, as on the billing page.
  static const List<PaymentMode> choices = [
    PaymentMode.cash,
    PaymentMode.upi,
    PaymentMode.card,
    PaymentMode.online,
    PaymentMode.cheque,
  ];

  static bool hasPayment(double paidAmount) => paidAmount > 0.009;

  /// Null while nothing was received: a credit bill is stored as CASH too.
  static PaymentMode? of({required double paidAmount, required String mode}) =>
      hasPayment(paidAmount) ? PaymentModeExtension.fromString(mode) : null;

  static String label(AppLocalizations l, PaymentMode mode) => switch (mode) {
    PaymentMode.cash => l.payTypeCash,
    PaymentMode.upi => 'UPI',
    PaymentMode.card => l.payTypeCard,
    PaymentMode.online => l.payTypeOnline,
    PaymentMode.cheque => l.payTypeCheque,
    PaymentMode.other => l.payTypeOther,
  };
}

/// Payment filter of the invoice list.
enum BillPaymentFilter {
  all(null),
  cash(PaymentMode.cash),
  upi(PaymentMode.upi),
  card(PaymentMode.card),
  online(PaymentMode.online),
  cheque(PaymentMode.cheque),
  other(PaymentMode.other),
  notPaid(null);

  const BillPaymentFilter(this.mode);
  final PaymentMode? mode;

  bool matches({
    required double paidAmount,
    required double pendingAmount,
    required String mode,
  }) => switch (this) {
    all => true,
    // A returned bill owes nothing, so it is not "not paid".
    notPaid =>
      !BillPaymentType.hasPayment(paidAmount) && pendingAmount > 0.009,
    _ => BillPaymentType.of(paidAmount: paidAmount, mode: mode) == this.mode,
  };

  String label(AppLocalizations l) => switch (this) {
    all => l.allPayments,
    notPaid => l.payTypeNotPaid,
    _ => BillPaymentType.label(l, mode!),
  };
}
