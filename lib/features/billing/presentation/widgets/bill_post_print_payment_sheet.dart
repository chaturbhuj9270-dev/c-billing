import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/bill_post_print_payment.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/data/services/customer_transaction_sync_service.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';

/// Payment status chosen (or recorded) in the bill payment sheet.
class BillPostPrintPaymentSheetResult {
  final BillPaymentStatus paymentStatus;
  final double paidAmount;
  final double pendingAmount;
  final PaymentMode mode;

  const BillPostPrintPaymentSheetResult({
    required this.paymentStatus,
    required this.paidAmount,
    required this.pendingAmount,
    required this.mode,
  });

  /// Whole bill collected (bills without a customer name).
  const BillPostPrintPaymentSheetResult.paidInFull({
    required double amount,
    required this.mode,
  }) : paymentStatus = BillPaymentStatus.paid,
       paidAmount = amount,
       pendingAmount = 0;
}

/// Asks how the bill was paid: Cash/UPI, Full/Partial, or pay later (customer).
///
/// * [billLocalId] null: opens before the bill is saved and printed, and only
///   returns the choice. Closing it returns null, so nothing is saved.
/// * [billLocalId] set: the bill is already saved, so the payment is recorded
///   here with [applyBillPostPrintPayment] and the sheet cannot be closed until
///   that succeeds.
Future<BillPostPrintPaymentSheetResult?> showBillPostPrintPaymentSheet({
  required BuildContext context,
  required Bill bill,
  int? billLocalId,
  required bool hasCustomer,
  String? customerId,
  String? customerName,
  void Function(double amount)? onShowQr,
  bool initialFullPayment = true,
  PaymentMode initialMode = PaymentMode.cash,
  double initialReceivedAmount = 0,
}) {
  return showAppFormSheet<BillPostPrintPaymentSheetResult>(
    context: context,
    isDismissible: billLocalId == null,
    enableDrag: billLocalId == null,
    initialChildSize: 0.72,
    minChildSize: 0.55,
    maxChildSize: 0.95,
    builder: (context, scrollController) {
      return _BillPostPrintPaymentSheet(
        bill: bill,
        billLocalId: billLocalId,
        hasCustomer: hasCustomer,
        customerId: customerId,
        customerName: customerName,
        onShowQr: onShowQr,
        initialFullPayment: initialFullPayment,
        initialMode: initialMode,
        initialReceivedAmount: initialReceivedAmount,
        scrollController: scrollController,
      );
    },
  );
}

class _BillPostPrintPaymentSheet extends StatefulWidget {
  final Bill bill;
  final int? billLocalId;
  final bool hasCustomer;
  final String? customerId;
  final String? customerName;
  final void Function(double amount)? onShowQr;
  final bool initialFullPayment;
  final PaymentMode initialMode;
  final double initialReceivedAmount;
  final ScrollController scrollController;

  const _BillPostPrintPaymentSheet({
    required this.bill,
    required this.billLocalId,
    required this.hasCustomer,
    required this.customerId,
    required this.customerName,
    required this.onShowQr,
    required this.initialFullPayment,
    required this.initialMode,
    required this.initialReceivedAmount,
    required this.scrollController,
  });

  @override
  State<_BillPostPrintPaymentSheet> createState() =>
      _BillPostPrintPaymentSheetState();
}

class _BillPostPrintPaymentSheetState extends State<_BillPostPrintPaymentSheet> {
  late bool _isFullPayment;
  late PaymentMode _mode;
  late final TextEditingController _receivedController;
  bool _isSaving = false;
  String? _error;

  final _l10n = AppLocalizations(LanguageService.instance.currentLanguage);

  /// True when the bill is already saved and must not be left without a status.
  bool get _isSavedBill => widget.billLocalId != null;

  double get _chargeable {
    final pending = widget.bill.pendingAmount;
    if (pending > 0.009) return pending;
    final paid = widget.bill.paidAmount;
    final total = widget.bill.finalAmount;
    final remaining = total - paid;
    return remaining > 0 ? remaining : total;
  }

  double get _receivedTyped {
    final raw = _receivedController.text.trim();
    if (raw.isEmpty) return 0;
    return double.tryParse(raw) ?? 0;
  }

  double get _paidPreview => BillPostPrintPayment.clampPaid(
        isFullPayment: _isFullPayment,
        receivedAmount: _receivedTyped,
        chargeable: _chargeable,
      );

  double get _pendingPreview => BillPostPrintPayment.pendingFor(
        paidAmount: _paidPreview,
        chargeable: _chargeable,
      );

  @override
  void initState() {
    super.initState();
    // Walk-in must settle fully — no credit without a customer ledger.
    _isFullPayment = widget.hasCustomer ? widget.initialFullPayment : true;
    _mode = widget.initialMode;
    final seed = _isFullPayment
        ? _chargeable
        : widget.initialReceivedAmount.clamp(0.0, _chargeable);
    _receivedController = TextEditingController(
      text: seed > 0 ? seed.toStringAsFixed(2) : '',
    );
  }

  @override
  void dispose() {
    _receivedController.dispose();
    super.dispose();
  }

  void _setFull() {
    setState(() {
      _isFullPayment = true;
      _error = null;
      _receivedController.text = _chargeable.toStringAsFixed(2);
    });
  }

  void _setPartial() {
    if (!widget.hasCustomer) {
      setState(() {
        _error =
            'Select a customer for partial payment so the ledger updates';
      });
      return;
    }
    setState(() {
      _isFullPayment = false;
      _error = null;
      _receivedController.clear();
    });
  }

  Future<void> _confirm({required bool payLater}) async {
    if (_isSaving) return;

    final paid = payLater
        ? 0.0
        : BillPostPrintPayment.clampPaid(
            isFullPayment: _isFullPayment,
            receivedAmount: _receivedTyped,
            chargeable: _chargeable,
          );
    // An empty partial amount would silently leave the whole bill unpaid.
    if (!payLater && paid <= 0.009 && _chargeable > 0.009) {
      setState(() => _error = _l10n.enterReceivedAmountOrPayLater);
      return;
    }
    final validation = BillPostPrintPayment.validate(
      hasCustomer: widget.hasCustomer,
      paidAmount: paid,
      chargeable: _chargeable,
    );
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }

    final billLocalId = widget.billLocalId;
    if (billLocalId == null) {
      Navigator.of(context).pop(
        BillPostPrintPaymentSheetResult(
          paymentStatus: BillPostPrintPayment.statusFor(
            paidAmount: paid,
            chargeable: _chargeable,
          ),
          paidAmount: paid,
          pendingAmount: BillPostPrintPayment.pendingFor(
            paidAmount: paid,
            chargeable: _chargeable,
          ),
          mode: _mode,
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final result = await applyBillPostPrintPayment(
        billLocalId: billLocalId,
        paidAmount: paid,
        paymentMode: _mode,
        customerId: widget.customerId,
        customerName: widget.customerName,
        billNumber: widget.bill.billNumber,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = e.toString();
      });
      GlassyToast.show(
        context,
        'Payment failed — bill not marked paid. Try again.',
        isError: true,
        icon: Icons.error_outline_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalLabel = MoneyFormat.rupee(_chargeable);
    final pendingLabel = MoneyFormat.rupee(_pendingPreview);

    final sheet = AppFormSheetScaffold(
      icon: Icons.payments_rounded,
      title: 'Record payment',
      subtitle: _isSavedBill
          ? '${widget.bill.billNumber} · Due $totalLabel'
          : '${_l10n.amountToPay} $totalLabel',
      showClose: !_isSavedBill,
      scrollController: widget.scrollController,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isSavedBill
                ? _l10n.billSavedRecordPaymentHint
                : _l10n.recordPaymentBeforePrintHint,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Payment type',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ChoiceChip(
                  label: 'Full payment',
                  selected: _isFullPayment,
                  onTap: _setFull,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChoiceChip(
                  label: 'Partial payment',
                  selected: !_isFullPayment,
                  onTap: _setPartial,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Paid via',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in const [
                PaymentMode.cash,
                PaymentMode.upi,
                PaymentMode.card,
                PaymentMode.online,
                PaymentMode.cheque,
              ])
                _ChoiceChip(
                  label: mode.displayName,
                  selected: _mode == mode,
                  onTap: () => setState(() => _mode = mode),
                ),
            ],
          ),
          if (!_isFullPayment) ...[
            const SizedBox(height: 16),
            Text(
              'Amount received',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _receivedController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              ],
              decoration: InputDecoration(
                prefixText: '₹ ',
                hintText: '0.00',
                filled: true,
                fillColor: AppColors.inputFill(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                errorText: _error,
              ),
              onChanged: (value) {
                final result = PaymentAmountInput.liveClamp(
                  rawText: value,
                  maxAmount: _chargeable,
                );
                if (result.exceeded && result.cappedDisplayText != null) {
                  _receivedController.value = TextEditingValue(
                    text: result.cappedDisplayText!,
                    selection: TextSelection.collapsed(
                      offset: result.cappedDisplayText!.length,
                    ),
                  );
                }
                setState(() {
                  _error = result.exceeded
                      ? 'Cannot exceed ${MoneyFormat.rupee(_chargeable)}'
                      : null;
                });
              },
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Receiving now',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        MoneyFormat.rupee(_paidPreview),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Pending after',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pendingLabel,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: _pendingPreview > 0.009
                              ? AppTheme.orange
                              : AppColors.primaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.onShowQr != null && _paidPreview > 0.009) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                setState(() => _mode = PaymentMode.upi);
                widget.onShowQr!(_paidPreview);
              },
              icon: const Icon(Icons.qr_code_2_rounded, size: 20),
              label: Text(
                '${_l10n.viewQr} · ${MoneyFormat.rupee(_paidPreview)}',
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: AppTheme.red,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: widget.hasCustomer ? 'Pay later' : 'Full cash',
        onCancel: () {
          if (_isSaving) return;
          if (widget.hasCustomer) {
            _confirm(payLater: true);
          } else {
            _setFull();
            _confirm(payLater: false);
          }
        },
        primaryLabel: _isSavedBill
            ? 'Confirm payment'
            : _l10n.confirmAndPrint,
        primaryIcon: Icons.check_rounded,
        primaryLoading: _isSaving,
        onPrimary: _isSaving ? null : () => _confirm(payLater: false),
      ),
    );
    // A saved bill blocks system back until its payment status is recorded.
    return PopScope(canPop: !_isSavedBill, child: sheet);
  }
}

class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.action(context)
          : AppColors.action(context).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? AppTheme.white : AppColors.primaryText(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// Applies the bill's payment to Drift + customer ledger (single local write).
///
/// On ledger failure after [BillOfflineController.updatePayment], reverts the
/// bill payment fields so paid status never drifts from the ledger.
Future<BillPostPrintPaymentSheetResult> applyBillPostPrintPayment({
  required int billLocalId,
  required double paidAmount,
  required PaymentMode paymentMode,
  String? customerId,
  String? customerName,
  String? billNumber,
  String? ledgerDescription,
}) async {
  final ctrl = BillOfflineController.instance;
  final entity = await ctrl.getBillById(billLocalId);
  if (entity == null) {
    throw StateError('Bill not found for payment');
  }

  final previousPaid = entity.paidAmount;
  final previousStatus = entity.paymentStatus;
  final previousMode = entity.paymentMode;
  final chargeable = previousPaid + entity.pendingAmount;
  // Sheet passes the payment for remaining due, not the absolute paid total.
  final credit = BillPostPrintPayment.paymentCredit(
    requestedPayment: paidAmount,
    previousPaid: previousPaid,
    pendingAmount: entity.pendingAmount,
  );
  final paidTotal = BillPostPrintPayment.absolutePaidAfterCredit(
    previousPaid: previousPaid,
    credit: credit,
    chargeable: chargeable,
  );
  final status = BillPostPrintPayment.statusFor(
    paidAmount: paidTotal,
    chargeable: chargeable,
  );
  final pending = BillPostPrintPayment.pendingFor(
    paidAmount: paidTotal,
    chargeable: chargeable,
  );

  await ctrl.updatePayment(
    id: billLocalId,
    paidAmount: paidTotal,
    paymentStatus: status,
    paymentMode: paymentMode.value,
  );

  final cid = customerId?.trim();
  try {
    if (cid != null && cid.isNotEmpty && credit > 0.009) {
      final billKey = entity.serverId ?? 'local_${entity.id}';
      await CustomerTransactionOfflineController.instance.addPaymentTransaction(
        customerId: cid,
        customerName: customerName ?? entity.customerName ?? '',
        amount: credit,
        paymentMethod: paymentMode.displayName,
        billId: billKey,
        description:
            ledgerDescription ??
            'Payment for ${billNumber ?? billKey} (${status == BillPaymentStatus.paid ? 'Full' : 'Partial'})',
      );
    }
  } catch (ledgerError) {
    debugPrint(
      '[BillPostPrintPayment] Ledger failed after updatePayment — reverting: '
      '$ledgerError',
    );
    await ctrl.updatePayment(
      id: billLocalId,
      paidAmount: previousPaid,
      paymentStatus: previousStatus,
      paymentMode: previousMode,
    );
    rethrow;
  }

  unawaited(CustomerTransactionSyncService.instance.syncNow());
  unawaited(BillSyncService.instance.syncNow());
  DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);

  return BillPostPrintPaymentSheetResult(
    paymentStatus: status,
    paidAmount: paidTotal,
    pendingAmount: pending,
    mode: paymentMode,
  );
}
