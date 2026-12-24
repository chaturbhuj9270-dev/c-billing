import 'dart:async';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/customer_display/customer_display_link.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/printing.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/data/services/customer_transaction_sync_service.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';

/// Amount the customer should pay for this bill (amount still owed).
///
/// Prefers [Bill.pendingAmount] so partial payments QR the remainder, not the
/// full [Bill.finalAmount]. When pending is unset/zero (e.g. unpaid draft
/// without pending filled), falls back to net printable total.
double billAmountToPay(Bill bill) {
  if (bill.pendingAmount > 0.009) {
    return bill.pendingAmount;
  }
  // Pre-print drafts are never collected. Full Payment on the cart is only a
  // post-print intent, so a paid-looking draft still QRs the unpaid total.
  if (isDraftBillForPaymentQr(bill)) {
    final net = billPrintAmountToPay(
      grandTotal: bill.finalAmount,
      returnedAmount: bill.totalReturnedAmount,
    );
    if (net > 0.009) return net;
  }
  return billQrAmountToPay(
    pendingAmount: bill.pendingAmount,
    paidAmount: bill.paidAmount,
    grandTotal: bill.finalAmount,
    returnedAmount: bill.totalReturnedAmount,
  );
}

/// Which bill amount the UPI QR asks for.
enum BillQrAmountKind { received, pending }

class BillQrAmountOption {
  final BillQrAmountKind kind;
  final double amount;

  const BillQrAmountOption(this.kind, this.amount);
}

/// Amounts the payment QR can show, the one to open with first.
///
/// [showReceived] is true on the billing screen, where the QR is for the money
/// taken with this bill (800 of 1000). Bills opened from Invoices start with
/// what is still owed (200). A partly paid bill offers both.
///
/// A fully paid bill has nothing to collect, so only the billing screen shows
/// its received amount. Drafts keep the single amount being paid now.
List<BillQrAmountOption> billQrAmountOptions(
  Bill bill, {
  bool showReceived = false,
}) {
  final due = billAmountToPay(bill);
  final pending = BillQrAmountOption(BillQrAmountKind.pending, due);
  final received = BillQrAmountOption(
    BillQrAmountKind.received,
    bill.paidAmount,
  );
  final hasReceived = !isDraftBillForPaymentQr(bill) && received.amount > 0.009;
  if (due <= 0.009) return [if (showReceived && hasReceived) received];
  if (!hasReceived) return [pending];
  return showReceived ? [received, pending] : [pending, received];
}

/// Paid / pending rows for the bill preview side panel.
List<MapEntry<String, String>> billPreviewPaymentExtras(
  AppLocalizations l10n,
  Bill bill,
) {
  return [
    MapEntry(l10n.paidAmount, '₹${bill.paidAmount.toStringAsFixed(2)}'),
    MapEntry(l10n.pendingAmount, '₹${bill.pendingAmount.toStringAsFixed(2)}'),
  ];
}

/// Amounts for the billing-page QR shown before Print.
///
/// The QR asks for what the customer is paying now: the whole total for Full
/// Payment, or the received amount for Partial. Partial with no amount typed
/// yet asks for the total. Nothing is collected at this point, so
/// [paidAmount] is always 0 and [pendingAmount] is the amount to collect.
class PrePrintPaymentQrAmounts {
  final double paidAmount;
  final double pendingAmount;
  final PaymentStatus paymentStatus;

  const PrePrintPaymentQrAmounts({
    required this.paidAmount,
    required this.pendingAmount,
    required this.paymentStatus,
  });
}

PrePrintPaymentQrAmounts prePrintPaymentQrAmounts({
  required bool isFullPayment,
  required double finalAmount,
  required double receivedAmount,
}) {
  final received = receivedAmount.clamp(0.0, finalAmount).toDouble();
  return PrePrintPaymentQrAmounts(
    paidAmount: 0,
    pendingAmount: isFullPayment || received <= 0.009 ? finalAmount : received,
    paymentStatus: PaymentStatus.pending,
  );
}

/// Unsaved cart marker used by [buildDraftBillForPaymentQr].
const String kDraftBillPaymentQrId = 'draft';

/// True for pre-print QR drafts (not a Drift/Firestore bill).
bool isDraftBillForPaymentQr(Bill bill) => bill.id == kDraftBillPaymentQrId;

/// Draft (unsaved) bill for pre-print payment QR on the billing page.
///
/// Not persisted. The sheet shows Done (not Payment Received) for drafts so
/// no ledger write and no receipt preview run before Print/save.
Bill buildDraftBillForPaymentQr({
  required double finalAmount,
  required double totalAmount,
  required double totalQuantity,
  String? customerId,
  String? customerName,
  String? customerContact,
  double paidAmount = 0,
  double pendingAmount = 0,
  double discountAmount = 0,
  double discountPercent = 0,
  PaymentStatus paymentStatus = PaymentStatus.pending,
  String paymentMode = 'UPI',
  DateTime? billDate,
}) {
  final now = billDate ?? DateTime.now();
  return Bill(
    id: kDraftBillPaymentQrId,
    customerId: customerId,
    customerName: customerName,
    customerContact: customerContact,
    items: const [],
    totalQuantity: totalQuantity,
    totalAmount: totalAmount,
    discountAmount: discountAmount,
    discountPercent: discountPercent,
    finalAmount: finalAmount,
    billDate: now,
    createdAt: now,
    updatedAt: now,
    paymentStatus: paymentStatus,
    paidAmount: paidAmount,
    pendingAmount: pendingAmount,
    paymentMode: paymentMode,
    isSynced: false,
  );
}

/// Shows a dynamic UPI payment QR with bill amount embedded (`am=`).
///
/// After **Payment Received**, marks the bill paid (if needed) and opens the
/// printable receipt preview. The received amount is already recorded, so its
/// QR only offers Done and never writes the bill or the ledger.
Future<void> showBillPaymentQrSheet({
  required BuildContext context,
  required Bill bill,
  ShopRepository? shopRepository,
  bool showReceived = false,
}) async {
  final localizations = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );
  // The caller's copy can be older than a payment made from this same sheet.
  final current = await _latestSavedBill(bill);
  if (!context.mounted) return;
  final options = billQrAmountOptions(current, showReceived: showReceived);
  if (options.isEmpty) {
    GlassyToast.show(
      context,
      localizations.noAmountToCollect,
      kind: GlassyToastKind.warning,
    );
    return;
  }

  GlassyToast.show(
    context,
    localizations.preparingPaymentQr,
    kind: GlassyToastKind.primary,
    icon: Icons.qr_code_2_rounded,
  );

  Shop shop = Shop.empty;
  final repo = shopRepository ?? ShopRepository();
  try {
    shop = await repo.getShopDetails(forceRefresh: true);
  } catch (e) {
    debugPrint('[BillPaymentQr] Failed to load shop: $e');
  }

  if (!context.mounted) return;
  GlassyToast.dismiss();

  final upiId = shop.upiId?.trim() ?? '';
  if (upiId.isEmpty || !looksLikeUpiId(upiId)) {
    GlassyToast.show(
      context,
      localizations.addUpiIdInShopDetails,
      kind: GlassyToastKind.warning,
    );
    return;
  }

  final payeeName = upiPayeeName(
    accountHolderName: shop.accountHolderName,
    shopName: shop.shopName,
  );

  final paidBill = await showAppBottomSheet<Bill>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: AppTheme.transparent,
    builder: (ctx) {
      return _BillPaymentQrSheet(
        bill: current,
        options: options,
        upiId: upiId,
        payeeName: payeeName,
        localizations: localizations,
      );
    },
  );

  if (paidBill == null || !context.mounted) return;
  await _openPaymentReceiptPreview(
    context: context,
    bill: paidBill,
    shopRepository: repo,
    localizations: localizations,
  );
}

Future<BillEntity?> _resolveBillEntity(Bill bill) async {
  if (isDraftBillForPaymentQr(bill)) return null;
  final ctrl = BillOfflineController.instance;
  final byServer = await ctrl.getBillByServerId(bill.id);
  if (byServer != null) return byServer;
  final localId = int.tryParse(bill.id);
  if (localId != null) return ctrl.getBillById(localId);
  return null;
}

/// Stored copy of [bill], or [bill] itself for drafts and when it is not found.
Future<Bill> _latestSavedBill(Bill bill) async {
  try {
    final entity = await _resolveBillEntity(bill);
    return entity == null ? bill : Bill.fromBillEntity(entity);
  } catch (e) {
    debugPrint('[BillPaymentQr] Using the opened copy of the bill: $e');
    return bill;
  }
}

Future<void> _openPaymentReceiptPreview({
  required BuildContext context,
  required Bill bill,
  required ShopRepository shopRepository,
  required AppLocalizations localizations,
}) async {
  try {
    GlassyToast.show(
      context,
      localizations.preparingPdf,
      kind: GlassyToastKind.primary,
      icon: Icons.receipt_long_rounded,
    );

    final printData = PrintBillData.fromBill(
      bill,
      totalDueAmount: bill.pendingAmount > 0 ? bill.pendingAmount : null,
    );
    final shop = await shopRepository.getShopDetailsForPrint();
    final pdfService = PdfBillService();
    final printPageFormat = await pdfService.resolvePrintPageFormat(printData);

    if (kIsWeb) {
      final bytes = await pdfService.buildPdfBytes(
        billData: printData,
        shopDetails: shop,
      );
      if (!context.mounted) return;
      GlassyToast.dismiss();
      await FilePreviewPage.open(
        context,
        bytes: bytes,
        fileName: '${localizations.bills} - ${bill.billNumber}',
        fileType: FilePreviewType.pdf,
        subtitle: DateFormat('dd MMM yyyy, hh:mm a').format(bill.billDate),
        customerPhone: bill.customerContact,
        printPageFormat: printPageFormat,
        rebuildPdfForPrint: (format) => pdfService.buildPdfBytesForPageFormat(
          billData: printData,
          shopDetails: shop,
          pageFormat: format,
        ),
        details: FilePreviewDetails(
          title: localizations.paymentReceipt,
          documentNo: bill.billNumber,
          dateLabel: DateFormat('dd MMM yyyy, hh:mm a').format(bill.billDate),
          customer: (bill.customerName?.trim().isNotEmpty ?? false)
              ? bill.customerName!.trim()
              : 'Walk-in customer',
          itemsQty: '${bill.items.length} · ${bill.totalQuantity}',
          amount: '₹${bill.finalAmount.toStringAsFixed(2)}',
          extras: billPreviewPaymentExtras(localizations, bill),
        ),
      );
      return;
    }

    final file = await pdfService.savePdfToFile(
      billData: printData,
      shopDetails: shop,
    );
    if (!context.mounted) return;
    GlassyToast.dismiss();
    await FilePreviewPage.open(
      context,
      file: file,
      fileName: '${localizations.bills} - ${bill.billNumber}',
      fileType: FilePreviewType.pdf,
      subtitle: DateFormat('dd MMM yyyy, hh:mm a').format(bill.billDate),
      customerPhone: bill.customerContact,
      printPageFormat: printPageFormat,
      rebuildPdfForPrint: (format) => pdfService.buildPdfBytesForPageFormat(
        billData: printData,
        shopDetails: shop,
        pageFormat: format,
      ),
      details: FilePreviewDetails(
        title: localizations.paymentReceipt,
        documentNo: bill.billNumber,
        dateLabel: DateFormat('dd MMM yyyy, hh:mm a').format(bill.billDate),
        customer: (bill.customerName?.trim().isNotEmpty ?? false)
            ? bill.customerName!.trim()
            : 'Walk-in customer',
        itemsQty: '${bill.items.length} · ${bill.totalQuantity}',
        amount: '₹${bill.finalAmount.toStringAsFixed(2)}',
        extras: billPreviewPaymentExtras(localizations, bill),
      ),
    );
  } catch (e) {
    debugPrint('[BillPaymentQr] Receipt preview failed: $e');
    if (context.mounted) {
      GlassyToast.dismiss();
      GlassyToast.show(
        context,
        '${localizations.failedToGeneratePdf}: $e',
        isError: true,
      );
    }
  }
}

class _BillPaymentQrSheet extends StatefulWidget {
  final Bill bill;
  final List<BillQrAmountOption> options;
  final String upiId;
  final String payeeName;
  final AppLocalizations localizations;

  const _BillPaymentQrSheet({
    required this.bill,
    required this.options,
    required this.upiId,
    required this.payeeName,
    required this.localizations,
  });

  @override
  State<_BillPaymentQrSheet> createState() => _BillPaymentQrSheetState();
}

class _BillPaymentQrSheetState extends State<_BillPaymentQrSheet> {
  bool _isProcessing = false;

  late BillQrAmountOption _selected = widget.options.first;

  bool get _isDraft => isDraftBillForPaymentQr(widget.bill);

  bool get _isReceived => _selected.kind == BillQrAmountKind.received;

  /// Nothing to record: unsaved draft, or money already on the bill.
  bool get _isViewOnly => _isDraft || _isReceived;

  String get _upiData {
    final ref = widget.bill.billNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return buildUpiPaymentUri(
      upiId: widget.upiId,
      payeeName: widget.payeeName,
      amount: _selected.amount,
      note: 'Bill ${widget.bill.billNumber}',
      // UPI apps can refuse a repeated reference, so each amount has its own.
      transactionRef: 'BILL$ref${_isReceived ? 'R' : ''}',
    );
  }

  String _labelFor(BillQrAmountKind kind) => switch (kind) {
    BillQrAmountKind.received => widget.localizations.receivedAmount,
    BillQrAmountKind.pending => widget.localizations.pendingAmount,
  };

  @override
  void initState() {
    super.initState();
    _pushDisplayQr();
  }

  /// Mirror the UPI QR on a paired customer display.
  /// Amount and ledger rules stay on this sheet.
  void _pushDisplayQr() {
    unawaited(
      CustomerDisplayLink.instance.showQr(
        amount: _selected.amount,
        upi: _upiData,
        label: 'Bill ${widget.bill.billNumber}',
      ),
    );
  }

  @override
  void dispose() {
    unawaited(CustomerDisplayLink.instance.clear());
    super.dispose();
  }

  /// Draft or received amount: close only — no ledger, no fake receipt.
  void _onDraftDone() {
    Navigator.of(context).pop();
  }

  Future<void> _onPaymentReceived() async {
    if (_isProcessing || _isViewOnly) return;
    setState(() => _isProcessing = true);

    final l10n = widget.localizations;
    Bill paidBill = widget.bill;

    try {
      final entity = await _resolveBillEntity(widget.bill);
      if (entity != null) {
        final due = entity.pendingAmount > 0.009 ? entity.pendingAmount : 0.0;

        if (due > 0.009) {
          final chargeable = entity.paidAmount + entity.pendingAmount;
          final previousPaid = entity.paidAmount;
          final previousStatus = entity.paymentStatus;
          final previousMode = entity.paymentMode;

          await BillOfflineController.instance.updatePayment(
            id: entity.id,
            paidAmount: chargeable,
            paymentStatus: BillPaymentStatus.paid,
            paymentMode: 'UPI',
          );

          final customerId = entity.customerId;
          try {
            if (customerId != null && customerId.isNotEmpty) {
              final billKey = entity.serverId ?? 'local_${entity.id}';
              await CustomerTransactionOfflineController.instance
                  .addPaymentTransaction(
                    customerId: customerId,
                    customerName: entity.customerName ?? '',
                    amount: due,
                    paymentMethod: 'UPI',
                    billId: billKey,
                    description: 'UPI payment for ${widget.bill.billNumber}',
                  );
            }
          } catch (ledgerError) {
            // Never leave the bill paid without a ledger credit.
            debugPrint(
              '[BillPaymentQr] Ledger failed after updatePayment — reverting: '
              '$ledgerError',
            );
            await BillOfflineController.instance.updatePayment(
              id: entity.id,
              paidAmount: previousPaid,
              paymentStatus: previousStatus,
              paymentMode: previousMode,
            );
            rethrow;
          }

          unawaited(CustomerTransactionSyncService.instance.syncNow());
          unawaited(BillSyncService.instance.syncNow());
          DashboardRefreshService.instance.notifyDataChanged(
            DataChangeType.bill,
          );
        }

        final latest = await BillOfflineController.instance.getBillById(
          entity.id,
        );
        if (latest != null) {
          paidBill = Bill.fromBillEntity(latest);
        }
      }

      if (!mounted) return;
      GlassyToast.show(
        context,
        l10n.paymentReceivedReceiptReady,
        icon: Icons.check_circle_rounded,
      );
      Navigator.of(context).pop(paidBill);
    } catch (e) {
      debugPrint('[BillPaymentQr] Payment received failed: $e');
      if (mounted) {
        GlassyToast.show(
          context,
          '${l10n.error}: ${GlassyToastStyle.userFacingMessage(e)}',
          isError: true,
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.localizations;
    final side = DesktopCanvas.isDesktopPlatform;

    return GlassDraggableSheet(
      // Tall enough to show the whole QR above the button on small phones.
      initialChildSize: 0.95,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Column(
          children: [
            AppFormSheetHeader(
              icon: Icons.qr_code_2_rounded,
              title: l10n.viewQr,
              subtitle: '${l10n.bills} ${widget.bill.billNumber}',
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(20, side ? 12 : 16, 20, 28),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.options.length > 1) ...[
                        Expanded(
                          child: _QrAmountSwitch(
                            options: widget.options,
                            selected: _selected,
                            labelFor: _labelFor,
                            onChanged: _isProcessing
                                ? null
                                : (option) {
                                    setState(() => _selected = option);
                                    _pushDisplayQr();
                                  },
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Image.asset(
                        'assets/images/app_logo.png',
                        height: 36,
                        width: 36,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: AppColors.headerGradient(context),
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Text(
                          widget.options.length > 1 || _isReceived
                              ? _labelFor(_selected.kind)
                              : l10n.amountToPay,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '₹${_selected.amount.toStringAsFixed(2)}',
                          style: const AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.white,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border(context)),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.black.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: BarcodeWidget(
                          barcode: Barcode.qrCode(
                            errorCorrectLevel: BarcodeQRCorrectionLevel.medium,
                          ),
                          data: _upiData,
                          drawText: false,
                          color: AppTheme.black,
                          backgroundColor: AppTheme.white,
                          errorBuilder: (context, error) =>
                              _QrPlaceholder(message: l10n.failedToGenerateQr),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isReceived
                        ? l10n.receivedQrAlreadyRecorded
                        : l10n.scanQrToPayBillAmount,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.payViaAnyUPIApp,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: widget.upiId),
                        );
                        if (context.mounted) {
                          GlassyToast.show(context, l10n.upiIdCopied);
                        }
                      },
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: AppColors.actionBright(context),
                      ),
                      label: Text(
                        widget.upiId,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Always visible, however small the screen.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _isViewOnly
                        ? _onDraftDone
                        : (_isProcessing ? null : _onPaymentReceived),
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.white,
                            ),
                          )
                        : Icon(
                            _isViewOnly
                                ? Icons.done_rounded
                                : Icons.check_circle_rounded,
                            size: 20,
                          ),
                    label: Text(
                      _isViewOnly
                          ? l10n.done
                          : (_isProcessing
                                ? l10n.generatingLabel
                                : l10n.paymentReceived),
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.action(context),
                      foregroundColor: AppTheme.white,
                      disabledBackgroundColor: AppColors.action(
                        context,
                      ).withValues(alpha: 0.55),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Two-way switch between the amounts of a partly paid bill.
class _QrAmountSwitch extends StatelessWidget {
  final List<BillQrAmountOption> options;
  final BillQrAmountOption selected;
  final String Function(BillQrAmountKind kind) labelFor;
  final ValueChanged<BillQrAmountOption>? onChanged;

  const _QrAmountSwitch({
    required this.options,
    required this.selected,
    required this.labelFor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.chipFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(child: _segment(context, option)),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, BillQrAmountOption option) {
    final isSelected = option.kind == selected.kind;
    final color = isSelected ? AppTheme.white : AppColors.primaryText(context);
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        key: ValueKey(option.kind),
        color: isSelected ? AppColors.action(context) : AppTheme.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onChanged == null ? null : () => onChanged!(option),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    labelFor(option.kind),
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  Text(
                    '₹${option.amount.toStringAsFixed(2)}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QrPlaceholder extends StatelessWidget {
  final String message;

  const _QrPlaceholder({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.qr_code_2_outlined, size: 48, color: AppTheme.grey400),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }
}
