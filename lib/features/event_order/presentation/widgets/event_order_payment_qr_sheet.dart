import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/upi_payment_uri.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';

/// Which order amount to embed in the UPI QR (`am=`).
enum EventOrderQrAmountKind { advance, pending, total }

/// Shows a UPI payment QR for an event / sales order amount.
///
/// View-only: does **not** write the customer ledger or change advance / due.
/// Caller picks Advance, Pending (due), or Total — matching the order money
/// model (total / advance / remaining on the order itself).
Future<void> showEventOrderPaymentQrSheet({
  required BuildContext context,
  required EventOrder order,
  ShopRepository? shopRepository,
  EventOrderQrAmountKind? initialKind,
}) async {
  final localizations = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );

  final options = _eventOrderQrAmountOptions(order);
  if (options.isEmpty) {
    GlassyToast.show(
      context,
      localizations.noAmountForOrderQr,
      isError: true,
    );
    return;
  }

  GlassyToast.show(
    context,
    localizations.preparingPaymentQr,
    icon: Icons.qr_code_2_rounded,
  );

  Shop shop = Shop.empty;
  final repo = shopRepository ?? ShopRepository();
  try {
    shop = await repo.getShopDetails(forceRefresh: true);
  } catch (e) {
    debugPrint('[EventOrderPaymentQr] Failed to load shop: $e');
  }

  if (!context.mounted) return;
  GlassyToast.dismiss();

  final upiId = shop.upiId?.trim() ?? '';
  if (upiId.isEmpty || !looksLikeUpiId(upiId)) {
    GlassyToast.show(
      context,
      localizations.addUpiIdInShopDetails,
      isError: true,
    );
    return;
  }

  final payeeName = upiPayeeName(
    accountHolderName: shop.accountHolderName,
    shopName: shop.shopName,
  );

  final preferred = initialKind != null
      ? options.where((o) => o.kind == initialKind).toList()
      : const <_QrAmountOption>[];
  final start = preferred.isNotEmpty ? preferred.first : options.first;

  await showAppBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: AppTheme.transparent,
    builder: (ctx) {
      return _EventOrderPaymentQrSheet(
        order: order,
        options: options,
        initialOption: start,
        upiId: upiId,
        payeeName: payeeName,
        localizations: localizations,
      );
    },
  );
}

/// Amount chips offered for an order (only positive values).
List<_QrAmountOption> _eventOrderQrAmountOptions(EventOrder order) {
  final options = <_QrAmountOption>[];
  if (order.advanceAmount > 0.009) {
    options.add(
      _QrAmountOption(
        kind: EventOrderQrAmountKind.advance,
        amount: order.advanceAmount,
      ),
    );
  }
  if (order.remainingAmount > 0.009) {
    options.add(
      _QrAmountOption(
        kind: EventOrderQrAmountKind.pending,
        amount: order.remainingAmount,
      ),
    );
  }
  if (order.totalAmount > 0.009) {
    options.add(
      _QrAmountOption(
        kind: EventOrderQrAmountKind.total,
        amount: order.totalAmount,
      ),
    );
  }
  return options;
}

class _QrAmountOption {
  final EventOrderQrAmountKind kind;
  final double amount;

  const _QrAmountOption({required this.kind, required this.amount});
}

class _EventOrderPaymentQrSheet extends StatefulWidget {
  final EventOrder order;
  final List<_QrAmountOption> options;
  final _QrAmountOption initialOption;
  final String upiId;
  final String payeeName;
  final AppLocalizations localizations;

  const _EventOrderPaymentQrSheet({
    required this.order,
    required this.options,
    required this.initialOption,
    required this.upiId,
    required this.payeeName,
    required this.localizations,
  });

  @override
  State<_EventOrderPaymentQrSheet> createState() =>
      _EventOrderPaymentQrSheetState();
}

class _EventOrderPaymentQrSheetState extends State<_EventOrderPaymentQrSheet> {
  late _QrAmountOption _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialOption;
  }

  String _labelFor(EventOrderQrAmountKind kind, AppLocalizations l10n) {
    switch (kind) {
      case EventOrderQrAmountKind.advance:
        return l10n.qrAmountAdvance;
      case EventOrderQrAmountKind.pending:
        return l10n.qrAmountPending;
      case EventOrderQrAmountKind.total:
        return l10n.qrAmountTotal;
    }
  }

  String get _upiData {
    final note = widget.order.orderType == OrderType.event
        ? 'Event ${widget.order.orderName}'
        : 'Order ${widget.order.orderName}';
    final refSeed = widget.order.id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return buildUpiPaymentUri(
      upiId: widget.upiId,
      payeeName: widget.payeeName,
      amount: _selected.amount,
      note: note,
      transactionRef: 'EVT$refSeed',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.localizations;
    final side = DesktopCanvas.isDesktopPlatform;
    final title = widget.order.orderType == OrderType.event
        ? l10n.event
        : l10n.salesOrder;

    return GlassDraggableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, side ? 12 : 8, 20, 28),
          children: [
            if (!side) const GlassSheetHandle(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.qr_code_2_rounded,
                    color: AppColors.action(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.viewQr,
                        style: TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$title · ${widget.order.orderName}',
                        style: TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Image.asset(
                  'assets/images/app_logo.png',
                  height: 36,
                  width: 36,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.selectQrAmount,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in widget.options)
                  ChoiceChip(
                    label: Text(
                      '${_labelFor(option.kind, l10n)} · ₹${option.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontFamily: 'Literata',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    selected: _selected.kind == option.kind,
                    onSelected: (_) => setState(() => _selected = option),
                    selectedColor: AppColors.accentSoft(context, 0.22),
                    backgroundColor: AppColors.chipFill(context),
                    labelStyle: TextStyle(
                      color: _selected.kind == option.kind
                          ? AppColors.action(context)
                          : AppColors.primaryText(context),
                    ),
                    side: BorderSide(
                      color: _selected.kind == option.kind
                          ? AppColors.action(context)
                          : AppColors.border(context),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: AppColors.headerGradient(context),
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    _labelFor(_selected.kind, l10n),
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '₹${_selected.amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontFamily: 'Literata',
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
                    data: _upiData,
                    drawText: false,
                    color: AppTheme.black,
                    backgroundColor: AppTheme.white,
                    errorBuilder: (context, error) => Center(
                      child: Text(
                        l10n.failedToGenerateQr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Literata',
                          fontSize: 12,
                          color: AppTheme.grey600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.scanQrToPayBillAmount,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Literata',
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
                fontFamily: 'Literata',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: widget.upiId));
                  if (context.mounted) {
                    GlassyToast.show(context, l10n.upiIdCopied);
                  }
                },
                icon: Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: AppColors.action(context),
                ),
                label: Text(
                  widget.upiId,
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w700,
                    color: AppColors.action(context),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.done,
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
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
