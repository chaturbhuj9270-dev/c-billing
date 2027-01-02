import 'dart:async';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

AppLocalizations get _l =>
    AppLocalizations.of(LanguageService.instance.currentLanguage);

/// The bill with the scanned or typed [code], as it is saved now. Null when
/// there is none, or when none of several was chosen.
Future<Bill?> findBillForCode(BuildContext context, String code) async {
  final found = [
    for (final entity
        in await BillOfflineController.instance.findBillsByCode(code))
      Bill.fromBillEntity(entity),
  ];
  if (found.length < 2) return found.firstOrNull;
  if (!context.mounted) return null;
  return showAppDialog<Bill>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(_l.billCodeSeveral),
      children: [
        for (final bill in found)
          ListTile(
            title: Text(
              (bill.customerName ?? '').trim().isEmpty
                  ? _l.walkInCustomer
                  : bill.customerName!.trim(),
            ),
            subtitle: Text(bill.billNumber),
            trailing: Text(MoneyFormat.rupee(bill.finalAmount)),
            onTap: () => Navigator.pop(context, bill),
          ),
      ],
    ),
  );
}

/// Asks for the barcode of a printed bill: with the camera on phones, with a
/// USB reader or the keyboard on computers. It only finds the bill.
Future<Bill?> showBillScanSheet(BuildContext context) {
  if (DesktopCanvas.isDesktopPlatform) {
    return showAppDialog<Bill>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const _BillScan(camera: false),
        ),
      ),
    );
  }
  // A plain sheet: a blurred one would cover the camera picture.
  return showModalBottomSheet<Bill>(
    context: context,
    sheetAnimationStyle: AppMotion.sheetStyle,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: const _BillScan(camera: true),
    ),
  );
}

class _BillScan extends StatefulWidget {
  final bool camera;

  const _BillScan({required this.camera});

  @override
  State<_BillScan> createState() => _BillScanState();
}

class _BillScanState extends State<_BillScan> {
  final _code = TextEditingController();
  final _focus = FocusNode();

  /// Only the kind of barcode on the bill, so the payment QR beside it is not
  /// read by mistake.
  late final _camera = widget.camera
      ? MobileScannerController(formats: const [BarcodeFormat.code128])
      : null;
  bool _busy = false;
  bool _notFound = false;
  String? _lastScan;
  DateTime _lastScanAt = DateTime(0);

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    unawaited(_camera?.dispose());
    super.dispose();
  }

  void _onScan(BarcodeCapture capture) {
    final code = capture.barcodes.firstOrNull?.rawValue ?? '';
    if (code.isEmpty || _busy) return;
    // The camera reports the same barcode many times a second. It is tried
    // again after a while: the bill may have been synced since.
    final now = DateTime.now();
    final again = code == _lastScan;
    if (again && now.difference(_lastScanAt) < const Duration(seconds: 3)) {
      return;
    }
    _lastScan = code;
    _lastScanAt = now;
    if (!again) HapticFeedback.mediumImpact();
    _code.text = code;
    _open(code);
  }

  Future<void> _open(String code) async {
    if (code.trim().isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _notFound = false;
    });
    Bill? bill;
    try {
      bill = await findBillForCode(context, code);
    } catch (e) {
      debugPrint('[BillScan] Lookup failed: $e');
    }
    if (!mounted) return;
    if (bill != null) return Navigator.pop(context, bill);
    setState(() {
      _busy = false;
      _notFound = true;
    });
    // It may have been made on another device a moment ago.
    unawaited(BillSyncService.instance.syncNow());
    // The next scan replaces this code.
    _code.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _code.text.length,
    );
    if (!widget.camera) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    final muted = AppColors.secondaryText(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.qr_code_scanner_rounded,
                color: AppColors.actionBright(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l.scanBill,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l.scanBillHint,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: muted,
            ),
          ),
          if (_camera case final camera?) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 220,
                child: MobileScanner(
                  controller: camera,
                  onDetect: _onScan,
                  errorBuilder: (context, _) => ColoredBox(
                    color: AppColors.inputFill(context),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          l.billScanNoCamera,
                          textAlign: TextAlign.center,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('bill-scan-code'),
            controller: _code,
            focusNode: _focus,
            autofocus: !widget.camera,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: _open,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(context),
            ),
            decoration: InputDecoration(
              labelText: l.billCode,
              errorText: _notFound ? l.billCodeNotFound : null,
              errorMaxLines: 4,
              filled: true,
              fillColor: AppColors.inputFill(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('bill-scan-open'),
            onPressed: _busy ? null : () => _open(_code.text),
            child: Text(l.openBill),
          ),
        ],
      ),
    );
  }
}
