import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/customer_display/customer_display_link.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/printing.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/bill_pdf_preview.dart';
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
        shopRepository: repo,
        localizations: localizations,
      );
    },
  );

  if (paidBill == null || !context.mounted) return;
  await _openBillPreview(
    context: context,
    bill: paidBill,
    shopRepository: repo,
    localizations: localizations,
    title: localizations.paymentReceipt,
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

Future<void> _openBillPreview({
  required BuildContext context,
  required Bill bill,
  required ShopRepository shopRepository,
  required AppLocalizations localizations,
  required String title,
}) => openBillPdfPreview(
  context: context,
  bill: bill,
  printData: PrintBillData.fromBill(
    bill,
    totalDueAmount: bill.pendingAmount > 0 ? bill.pendingAmount : null,
  ),
  shopRepository: shopRepository,
  localizations: localizations,
  title: title,
);

class _BillPaymentQrSheet extends StatefulWidget {
  final Bill bill;
  final List<BillQrAmountOption> options;
  final String upiId;
  final String payeeName;
  final ShopRepository shopRepository;
  final AppLocalizations localizations;

  const _BillPaymentQrSheet({
    required this.bill,
    required this.options,
    required this.upiId,
    required this.payeeName,
    required this.shopRepository,
    required this.localizations,
  });

  @override
  State<_BillPaymentQrSheet> createState() => _BillPaymentQrSheetState();
}

class _BillPaymentQrSheetState extends State<_BillPaymentQrSheet> {
  bool _isProcessing = false;
  bool _isSharing = false;
  bool _isPrinting = false;

  /// White card area that [_shareQr] sends as a picture.
  final _qrCardKey = GlobalKey();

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

  Future<void> _copyUpiId() async {
    await Clipboard.setData(ClipboardData(text: widget.upiId));
    if (mounted) GlassyToast.show(context, widget.localizations.upiIdCopied);
  }

  /// Sends the amount and QR as a picture. Nothing is recorded.
  Future<void> _shareQr(BuildContext buttonContext) async {
    if (_isSharing || _isProcessing) return;
    setState(() => _isSharing = true);
    try {
      final button = buttonContext.findRenderObject()! as RenderBox;
      final origin = button.localToGlobal(Offset.zero) & button.size;
      final card =
          _qrCardKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await card.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/payment_qr_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(png!.buffer.asUint8List());
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'image/png'),
      ], sharePositionOrigin: origin);
    } catch (e) {
      debugPrint('[BillPaymentQr] Share QR failed: $e');
      if (mounted) {
        GlassyToast.show(
          context,
          widget.localizations.shareQrFailed,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  /// Opens the normal print preview above this sheet. Nothing is recorded.
  Future<void> _printBill() async {
    if (_isPrinting || _isProcessing) return;
    _isPrinting = true;
    try {
      await _openBillPreview(
        context: context,
        bill: widget.bill,
        shopRepository: widget.shopRepository,
        localizations: widget.localizations,
        title: widget.localizations.printBill,
      );
    } finally {
      _isPrinting = false;
    }
  }

  String get _subtitle {
    final customer = widget.bill.customerName?.trim() ?? '';
    return [
      if (!_isDraft) widget.bill.billNumber,
      if (customer.isNotEmpty) customer,
      '${widget.localizations.total} '
          '₹${widget.bill.finalAmount.toStringAsFixed(2)}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.localizations;

    return GlassDraggableSheet(
      // Tall enough to show the whole QR above the button on small phones.
      initialChildSize: 0.95,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Column(
          children: [
            AppFormSheetHeader(title: l10n.scanToPay, subtitle: _subtitle),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final hasSwitch = widget.options.length > 1;
                  // The QR takes the space the rest of the sheet leaves free.
                  final freeHeight =
                      constraints.maxHeight -
                      (hasSwitch ? 280 : 210) -
                      (_isReceived ? 46 : 0);
                  final qrSize = math
                      .min(constraints.maxWidth - 72, freeHeight)
                      .clamp(180.0, 330.0);
                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    children: [
                      if (hasSwitch) ...[
                        _QrAmountSwitch(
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
                        const SizedBox(height: 12),
                      ],
                      _buildQrCard(qrSize),
                    ],
                  );
                },
              ),
            ),
            // Always visible, however small the screen.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Column(
                  children: [
                    _buildShareAndPrint(),
                    const SizedBox(height: 10),
                    _buildMainButton(),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// White in every theme, so the QR scans well and the shared picture is
  /// readable.
  Widget _buildQrCard(double qrSize) {
    final l10n = widget.localizations;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          RepaintBoundary(
            key: _qrCardKey,
            child: Container(
              width: double.infinity,
              color: AppTheme.white,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                children: [
                  Text(
                    widget.options.length > 1 || _isReceived
                        ? _labelFor(_selected.kind)
                        : l10n.amountToPay,
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.grey700,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '₹${_selected.amount.toStringAsFixed(2)}',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.black,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox.square(
                    dimension: qrSize,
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
                  const SizedBox(height: 12),
                  Text(
                    l10n.scanAnyUpiAmountFilled,
                    textAlign: TextAlign.center,
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Kept out of the shared picture: this note is for the cashier.
          if (_isReceived)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.receivedQrAlreadyRecorded,
                textAlign: TextAlign.center,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppTheme.grey700,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: TextButton(
              onPressed: _copyUpiId,
              style: TextButton.styleFrom(
                backgroundColor: AppColors.action(
                  context,
                ).withValues(alpha: 0.1),
                foregroundColor: AppColors.action(context),
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: const StadiumBorder(),
              ),
              child: Text(
                '${widget.upiId} · ${l10n.copyLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// An unsaved draft has no bill to print yet, so it only offers Share QR.
  Widget _buildShareAndPrint() {
    final l10n = widget.localizations;
    return Row(
      children: [
        Expanded(
          child: Builder(
            builder: (buttonContext) => _secondaryButton(
              l10n.shareQr,
              _isSharing || _isProcessing
                  ? null
                  : () => _shareQr(buttonContext),
            ),
          ),
        ),
        if (!_isDraft) ...[
          const SizedBox(width: 12),
          Expanded(
            child: _secondaryButton(
              l10n.printBill,
              _isProcessing ? null : _printBill,
            ),
          ),
        ],
      ],
    );
  }

  Widget _secondaryButton(String label, VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.actionBright(context),
        backgroundColor: AppColors.card(context),
        side: BorderSide(color: AppColors.border(context)),
        minimumSize: const Size.fromHeight(46),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildMainButton() {
    final l10n = widget.localizations;
    // ₹60 reads better than ₹60.00 on a button; paise stay when there are any.
    final amount =
        '₹${_selected.amount.toStringAsFixed(2).replaceFirst('.00', '')}';
    return SizedBox(
      width: double.infinity,
      height: 50,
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
            : const Icon(Icons.check_rounded, size: 20),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _isViewOnly
                ? l10n.done
                : (_isProcessing
                      ? l10n.generatingLabel
                      : l10n.markAmountReceived(amount)),
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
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
