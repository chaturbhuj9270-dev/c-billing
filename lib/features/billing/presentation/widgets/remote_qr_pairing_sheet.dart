import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/config/app_store_config.dart';
import 'package:c_billing/core/customer_display/customer_display_link.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';

/// Pairing drawer for the CB-Agent QR app.
///
/// Display-only. Opening this sheet never writes bills, stock, or the ledger.
Future<void> showRemoteQrPairingSheet(
  BuildContext context, {
  bool showHelp = false,
}) {
  return showAppBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => RemoteQrPairingSheet(initiallyShowHelp: showHelp),
  );
}

/// Help copy for pairing CB-Agent. Safe to open while Remote QR is off.
Future<void> showRemoteQrPairingHelp(BuildContext context) {
  return showRemoteQrPairingSheet(context, showHelp: true);
}

class RemoteQrPairingSheet extends StatefulWidget {
  final bool initiallyShowHelp;

  const RemoteQrPairingSheet({super.key, this.initiallyShowHelp = false});

  @override
  State<RemoteQrPairingSheet> createState() => _RemoteQrPairingSheetState();
}

class _RemoteQrPairingSheetState extends State<RemoteQrPairingSheet> {
  late final AppLocalizations _loc;
  late bool _showHelp;

  @override
  void initState() {
    super.initState();
    _loc = AppLocalizations(LanguageService.instance.currentLanguage);
    _showHelp = widget.initiallyShowHelp;
    CustomerDisplayLink.instance.addListener(_onLink);
  }

  @override
  void dispose() {
    CustomerDisplayLink.instance.removeListener(_onLink);
    super.dispose();
  }

  void _onLink() {
    if (!mounted) return;
    if (!CustomerDisplayLink.instance.isRemoteQrEnabled &&
        !widget.initiallyShowHelp) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {});
  }

  Future<void> _openPlayStore() async {
    final uri = Uri.parse(AppStoreConfig.qrAgentPlayStoreUrl);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      GlassyToast.show(context, _loc.remoteQrPlayStoreFailed, isError: true);
    }
  }

  Future<void> _unpair() async {
    await CustomerDisplayLink.instance.unpair();
    if (!mounted) return;
    GlassyToast.show(context, _loc.remoteQrUnpaired);
  }

  @override
  Widget build(BuildContext context) {
    final link = CustomerDisplayLink.instance;
    final uri = link.pairingUri;
    final status = !link.isRemoteQrEnabled
        ? _loc.enableRemoteQrSubtitle
        : (link.isDisplayConnected
            ? _loc.remoteQrConnected
            : link.isCloudReady
            ? _loc.remoteQrInternet
            : (link.isPaired
                ? _loc.remoteQrWaiting
                : _loc.customerQrDisplayNotPaired));
    final side = DesktopCanvas.isDesktopPlatform;

    return GlassDraggableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.52,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Column(
          children: [
            AppFormSheetHeader(
              icon: Icons.qr_code_2_rounded,
              title: _loc.remoteQrPairTitle,
              subtitle: _loc.remoteQrSubtitle,
              trailing: IconButton(
                tooltip: _loc.remoteQrHelp,
                onPressed: () => setState(() => _showHelp = !_showHelp),
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.help_outline_rounded,
                    size: 18,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(20, side ? 12 : 16, 20, 28),
                children: [
                  if (_showHelp) ...[
                    _HelpCard(
                      loc: _loc,
                      onDownload: _openPlayStore,
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    status,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _loc.remoteQrScanHint,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (uri != null)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: BarcodeWidget(
                          barcode: Barcode.qrCode(),
                          data: uri,
                          width: 240,
                          height: 240,
                        ),
                      ),
                    )
                  else if (link.isRemoteQrEnabled)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  if (link.canUnpair) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: _unpair,
                        child: Text(_loc.remoteQrUnpair),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HelpCard extends StatelessWidget {
  final AppLocalizations loc;
  final VoidCallback onDownload;

  const _HelpCard({required this.loc, required this.onDownload});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc.remoteQrHelpTitle,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loc.remoteQrHelpMessage,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              height: 1.35,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onDownload,
              icon: const Icon(Icons.shop_rounded, size: 18),
              label: Text(loc.remoteQrDownloadAgent),
            ),
          ),
        ],
      ),
    );
  }
}
