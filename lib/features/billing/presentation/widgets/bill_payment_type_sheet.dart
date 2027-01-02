import 'dart:async';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/bill_payment_type.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/customer/data/services/customer_transaction_sync_service.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:flutter/material.dart';

/// Lets the user correct how the received money of [bill] was paid. Returns
/// the changed bill, or null when nothing was changed.
Future<Bill?> showBillPaymentTypeSheet(
  BuildContext context,
  Bill bill,
  AppLocalizations localizations,
) => showAppFormSheet<Bill>(
  context: context,
  initialChildSize: 0.72,
  builder: (_, controller) => _BillPaymentTypeSheet(
    bill: bill,
    l: localizations,
    controller: controller,
  ),
);

class _BillPaymentTypeSheet extends StatefulWidget {
  final Bill bill;
  final AppLocalizations l;
  final ScrollController controller;

  const _BillPaymentTypeSheet({
    required this.bill,
    required this.l,
    required this.controller,
  });

  @override
  State<_BillPaymentTypeSheet> createState() => _BillPaymentTypeSheetState();
}

class _BillPaymentTypeSheetState extends State<_BillPaymentTypeSheet> {
  late final PaymentMode _before = PaymentModeExtension.fromString(
    widget.bill.paymentMode,
  );
  late PaymentMode _mode = _before;
  bool _saving = false;

  static IconData _icon(PaymentMode mode) => switch (mode) {
    PaymentMode.cash => Icons.payments_outlined,
    PaymentMode.upi => Icons.qr_code_2_rounded,
    PaymentMode.card => Icons.credit_card_rounded,
    PaymentMode.online => Icons.account_balance_outlined,
    PaymentMode.cheque => Icons.edit_note_rounded,
    PaymentMode.other => Icons.more_horiz_rounded,
  };

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bills = BillOfflineController.instance;
      // The server id stays the same; the local number of a bill can change.
      final entity =
          await bills.getBillByServerId(widget.bill.id) ??
          await bills.getBillById(
            widget.bill.localId ?? int.tryParse(widget.bill.id) ?? -1,
          );
      final changed = entity == null
          ? null
          : await bills.changePaymentMode(entity.id, _mode);
      if (changed == null) throw StateError('No received payment to change');
      unawaited(BillSyncService.instance.syncNow());
      unawaited(CustomerTransactionSyncService.instance.syncNow());
      if (!mounted) return;
      GlassyToast.show(context, widget.l.paymentTypeChanged);
      Navigator.pop(context, Bill.fromBillEntity(changed));
    } catch (e) {
      debugPrint('[BillPaymentType] $e');
      if (!mounted) return;
      setState(() => _saving = false);
      GlassyToast.show(context, widget.l.paymentTypeFailed, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final brand = AppColors.actionBright(context);
    TextStyle style(double size, FontWeight weight, Color color) =>
        AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: size,
          fontWeight: weight,
          color: color,
        );
    return AppFormSheetScaffold(
      scrollController: widget.controller,
      icon: Icons.payments_outlined,
      title: l.paymentType,
      subtitle: widget.bill.billNumber,
      onClose: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l.paidAmount}: ₹${widget.bill.paidAmount.toStringAsFixed(2)}',
            style: style(15, FontWeight.w700, AppColors.primaryText(context)),
          ),
          const SizedBox(height: 4),
          Text(
            l.paymentTypeNote,
            style: style(13, FontWeight.w500, AppColors.secondaryText(context)),
          ),
          const SizedBox(height: 16),
          for (final mode in [
            ...BillPaymentType.choices,
            if (_before == PaymentMode.other) PaymentMode.other,
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                button: true,
                selected: mode == _mode,
                child: Material(
                  color: mode == _mode
                      ? brand.withValues(alpha: 0.1)
                      : AppColors.card(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: mode == _mode ? brand : AppColors.border(context),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('bill-pay-type-${mode.name}'),
                    onTap: _saving ? null : () => setState(() => _mode = mode),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            _icon(mode),
                            size: 20,
                            color: AppColors.secondaryText(context),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              BillPaymentType.label(l, mode),
                              style: style(
                                14,
                                FontWeight.w600,
                                AppColors.primaryText(context),
                              ),
                            ),
                          ),
                          if (mode == _mode)
                            Icon(Icons.check_rounded, size: 20, color: brand),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: l.cancel,
        onCancel: () => Navigator.pop(context),
        primaryIcon: Icons.check_rounded,
        primaryLabel: l.saveChanges,
        primaryLoading: _saving,
        onPrimary: _mode == _before || _saving ? null : _save,
      ),
    );
  }
}
