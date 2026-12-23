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
/// Full / Partial on the cart is only an intent for the post-print sheet.
/// The bill is still unpaid at that point, so Full Payment must QR the whole
/// total. Partial QRs the remainder after any received amount already typed.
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
  final paid = isFullPayment
      ? 0.0
      : receivedAmount.clamp(0.0, finalAmount).toDouble();
  final pending = (finalAmount - paid).clamp(0.0, finalAmount).toDouble();
  final PaymentStatus status;
  if (pending <= 0.009) {
    status = PaymentStatus.paid;
  } else if (paid > 0.009) {
    status = PaymentStatus.partiallyPaid;
  } else {
    status = PaymentStatus.pending;
  }
  return PrePrintPaymentQrAmounts(
    paidAmount: paid,
    pendingAmount: pending,
    paymentStatus: status,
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
/// printable receipt preview.
Future<void> showBillPaymentQrSheet({
  required BuildContext context,
  required Bill bill,
  ShopRepository? shopRepository,
}) async {
  final localizations = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );
  final amount = billAmountToPay(bill);
  if (amount <= 0) {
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

  final upiData = buildUpiPaymentUri(
    upiId: upiId,
    payeeName: payeeName,
    amount: amount,
    note: 'Bill ${bill.billNumber}',
    transactionRef:
        'BILL${bill.billNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}',
  );

  debugPrint('[BillPaymentQr] URI: $upiData');

  final paidBill = await showAppBottomSheet<Bill>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: AppTheme.transparent,
    builder: (ctx) {
      return _BillPaymentQrSheet(
        bill: bill,
        amount: amount,
        upiId: upiId,
        upiData: upiData,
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
    final shop = await shopRepository.getShopDetails();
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
  final double amount;
  final String upiId;
  final String upiData;
  final AppLocalizations localizations;

  const _BillPaymentQrSheet({
    required this.bill,
    required this.amount,
    required this.upiId,
    required this.upiData,
    required this.localizations,
  });

  @override
  State<_BillPaymentQrSheet> createState() => _BillPaymentQrSheetState();
}

class _BillPaymentQrSheetState extends State<_BillPaymentQrSheet> {
  bool _isProcessing = false;

  bool get _isDraft => isDraftBillForPaymentQr(widget.bill);

  @override
  void initState() {
    super.initState();
    // Mirror the already-built UPI QR on a paired customer display.
    // Amount and ledger rules stay on this sheet.
    unawaited(
      CustomerDisplayLink.instance.showQr(
        amount: widget.amount,
        upi: widget.upiData,
        label: 'Bill ${widget.bill.billNumber}',
      ),
    );
  }

  @override
  void dispose() {
    unawaited(CustomerDisplayLink.instance.clear());
    super.dispose();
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

  /// Pre-print draft: close only — no ledger, no fake receipt.
  void _onDraftDone() {
    Navigator.of(context).pop();
  }

  Future<void> _onPaymentReceived() async {
    if (_isProcessing || _isDraft) return;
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
      initialChildSize: 0.78,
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      height: 36,
                      width: 36,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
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
                          l10n.amountToPay,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '₹${widget.amount.toStringAsFixed(2)}',
                          style: const TextStyle(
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
                  const SizedBox(height: 20),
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
                          data: widget.upiData,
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
                    l10n.scanQrToPayBillAmount,
                    textAlign: TextAlign.center,
                    style: TextStyle(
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
                    style: TextStyle(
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
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _isDraft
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
                              _isDraft
                                  ? Icons.done_rounded
                                  : Icons.check_circle_rounded,
                              size: 20,
                            ),
                      label: Text(
                        _isDraft
                            ? l10n.done
                            : (_isProcessing
                                  ? l10n.generatingLabel
                                  : l10n.paymentReceived),
                        style: const TextStyle(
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
                ],
              ),
            ),
          ],
        );
      },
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
            style: TextStyle(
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
