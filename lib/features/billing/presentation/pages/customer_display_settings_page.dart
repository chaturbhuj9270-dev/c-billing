import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/customer_display/customer_display_link.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';

/// Pair a customer-facing phone that shows the payment QR.
///
/// Display-only. This screen never writes bills, stock, or the customer ledger.
class CustomerDisplaySettingsPage extends StatefulWidget {
  const CustomerDisplaySettingsPage({super.key});

  @override
  State<CustomerDisplaySettingsPage> createState() =>
      _CustomerDisplaySettingsPageState();
}

class _CustomerDisplaySettingsPageState extends State<CustomerDisplaySettingsPage> {
  late final AppLocalizations _loc;
  String? _pairingUri;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loc = AppLocalizations(LanguageService.instance.currentLanguage);
    CustomerDisplayLink.instance.addListener(_onLink);
    _prepare();
  }

  @override
  void dispose() {
    CustomerDisplayLink.instance.removeListener(_onLink);
    super.dispose();
  }

  void _onLink() {
    if (mounted) setState(() {});
  }

  Future<void> _prepare() async {
    var shopName = 'C-BILLINGS';
    try {
      final shop = await ShopRepository().getShopDetails();
      if (shop.shopName.trim().isNotEmpty) shopName = shop.shopName.trim();
    } catch (_) {}
    final uri = await CustomerDisplayLink.instance.setRemoteQrEnabled(
      true,
      shopName: shopName,
    );
    if (!mounted) return;
    setState(() {
      _pairingUri = uri;
      _loading = false;
    });
  }

  Future<void> _unpair() async {
    await CustomerDisplayLink.instance.unpair();
    if (!mounted) return;
    GlassyToast.show(context, _loc.remoteQrUnpaired);
    await _prepare();
  }

  @override
  Widget build(BuildContext context) {
    final link = CustomerDisplayLink.instance;
    final status = link.isDisplayConnected
        ? _loc.remoteQrConnected
        : link.isCloudReady
        ? _loc.remoteQrInternet
        : (link.isPaired ? _loc.remoteQrWaiting : _loc.customerQrDisplayNotPaired);
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _loc.remoteQr,
            subtitle: _loc.remoteQrSubtitle,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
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
                      if (_pairingUri != null)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: BarcodeWidget(
                              barcode: Barcode.qrCode(),
                              data: _pairingUri!,
                              width: 240,
                              height: 240,
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (link.canUnpair)
                        OutlinedButton(
                          onPressed: _unpair,
                          child: Text(_loc.remoteQrUnpair),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
