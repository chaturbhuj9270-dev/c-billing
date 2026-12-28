import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_store_config.dart';
import '../localization/app_localizations.dart';
import '../services/language_service.dart';
import '../services/play_billing_service.dart';
import '../services/subscription_service.dart';
import '../../features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/theme/subscription_ui_colors.dart';

/// Yearly subscription checkout.
///
/// - Android → Google Play Billing
/// - Web / iOS / desktop → support-assisted activation (no Cashfree)
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  static const String contactNumber = AppStoreConfig.supportPhone;
  static const String supportEmail = AppStoreConfig.supportEmail;

  bool _isPaying = false;
  bool _loadingProduct = true;
  String? _statusMessage;
  String? _productError;
  SubscriptionPricing _pricing = SubscriptionPricing.defaults;

  final PlayBillingService _playBilling = PlayBillingService();
  final SubscriptionService _subscriptionService = SubscriptionService();

  AppLocalizations get _localizations =>
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  /// Google Play only works on Android devices.
  bool get _usePlayBilling =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Non-Android platforms use support-assisted activation.
  bool get _isSupportCheckout => !_usePlayBilling;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );

    _animController.forward();
    _bootstrapCheckout();
  }

  Future<void> _bootstrapCheckout() async {
    final pricing = await _subscriptionService.fetchPricing(force: true);
    if (!mounted) return;
    setState(() => _pricing = pricing);

    if (_isSupportCheckout) {
      setState(() {
        _loadingProduct = false;
        _productError = null;
      });
      return;
    }

    await _loadStoreProduct();
  }

  Future<void> _loadStoreProduct() async {
    setState(() {
      _loadingProduct = true;
      _productError = null;
    });
    try {
      await _playBilling.initialize();
      if (!mounted) return;
      setState(() {
        _loadingProduct = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProduct = false;
        _productError = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _startPlayPurchase() async {
    if (_isPaying) return;

    setState(() {
      _isPaying = true;
      _statusMessage = _localizations.preparingSecurePayment;
      _productError = null;
    });

    try {
      // Retry product load if bootstrap failed earlier (button used to be dead).
      if (!_playBilling.hasProduct || _productError != null) {
        setState(() => _statusMessage = _localizations.preparingSecurePayment);
        await _playBilling.initialize(forceReload: true);
      }

      final result = await _playBilling.purchaseYearlySubscription();
      if (!mounted) return;
      await _handlePlayResult(result);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('StateError: ', '');
      GlassyToast.show(
        context,
        message.isNotEmpty ? message : _localizations.paymentFailedTryAgain,
        isError: true,
      );
      setState(() {
        _statusMessage = null;
        _isPaying = false;
        _productError = message;
      });
    }
  }

  Future<void> _restorePurchases() async {
    if (_isPaying || !_usePlayBilling) return;

    setState(() {
      _isPaying = true;
      _statusMessage = _localizations.restoringPurchases;
    });

    try {
      final result = await _playBilling.restorePurchases();
      if (!mounted) return;
      await _handlePlayResult(result);
    } catch (e) {
      if (!mounted) return;
      GlassyToast.show(
        context,
        '${_localizations.paymentFailedTryAgain}: $e',
        isError: true,
      );
      setState(() {
        _statusMessage = null;
        _isPaying = false;
      });
    }
  }

  Future<void> _handlePlayResult(PlayBillingResult result) async {
    if (result.success) {
      setState(() => _statusMessage = _localizations.activatingSubscription);

      // verifyPlayPurchase already activated on the server — cache expiry & enter app.
      final fromPurchase = result.expiresAt;
      if (fromPurchase != null && fromPurchase.isNotEmpty) {
        await _subscriptionService.cacheServerExpiresAt(
          fromPurchase,
          source: 'paid',
        );
        // Same repair splash runs after restart: rewrite paid expiry as a
        // Timestamp so the first shop_details save is not permission-denied.
        await _subscriptionService.fetchAccessFromApi(force: true);
      } else {
        final active = await _subscriptionService.waitUntilActive(
          timeout: const Duration(seconds: 12),
        );
        if (!mounted) return;
        if (!active) {
          GlassyToast.show(
            context,
            _localizations.paymentReceivedActivatingSoon,
          );
          setState(() {
            _statusMessage = _localizations.paymentReceivedActivatingSoon;
            _isPaying = false;
          });
          return;
        }
        final access = await _subscriptionService.fetchAccessFromApi(force: true);
        final serverExpiry = access?['expiresAt']?.toString();
        if (serverExpiry != null) {
          await _subscriptionService.cacheServerExpiresAt(
            serverExpiry,
            source: 'paid',
          );
        } else {
          await _subscriptionService.cachePaidSubscriptionLocally(DateTime.now());
        }
      }

      if (!mounted) return;
      GlassyToast.show(context, _localizations.subscriptionActivatedSuccess);
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const OptimizedDashboardPage()),
        (_) => false,
      );
      return;
    }

    final canceled = result.status == 'CANCELED';
    if (!canceled) {
      GlassyToast.show(
        context,
        result.message.isNotEmpty
            ? result.message
            : _localizations.paymentFailedTryAgain,
        isError: true,
      );
    }

    setState(() {
      _statusMessage = null;
      _isPaying = false;
    });
  }

  Future<void> _checkSubscriptionStatus() async {
    if (_isPaying) return;
    setState(() {
      _isPaying = true;
      _statusMessage = _localizations.activatingSubscription;
    });

    final active = await _subscriptionService.isSubscriptionValid(force: true);
    if (!mounted) return;

    if (active) {
      GlassyToast.show(context, _localizations.subscriptionActivatedSuccess);
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const OptimizedDashboardPage()),
        (_) => false,
      );
      return;
    }

    GlassyToast.show(
      context,
      'Subscription not active yet. Call support after payment.',
      isError: true,
    );
    setState(() {
      _statusMessage = null;
      _isPaying = false;
    });
  }

  Future<void> _callSupport() async {
    final Uri phoneUrl = Uri.parse('tel:$contactNumber');
    if (await canLaunchUrl(phoneUrl)) {
      await launchUrl(phoneUrl);
      return;
    }
    // Desktop often has no dialer — copy number instead.
    await Clipboard.setData(const ClipboardData(text: contactNumber));
    if (!mounted) return;
    GlassyToast.show(context, _localizations.phoneNumberCopied);
  }

  Future<void> _emailSupport() async {
    final Uri emailUrl = Uri.parse(
      'mailto:$supportEmail?subject=${Uri.encodeComponent('C-BILLINGS subscription support')}',
    );
    if (await canLaunchUrl(emailUrl)) {
      await launchUrl(emailUrl);
      return;
    }
    await Clipboard.setData(const ClipboardData(text: supportEmail));
    if (!mounted) return;
    GlassyToast.show(context, _localizations.emailCopied);
  }

  Future<void> _openWhatsApp() async {
    final uri = Uri.parse(
      'https://wa.me/91$contactNumber?text=${Uri.encodeComponent('Hi, I want to activate C-BILLINGS yearly subscription (${_pricing.priceLabel}) on desktop.')}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
    if (!mounted) return;
    GlassyToast.show(context, _localizations.couldNotOpenWhatsApp, isError: true);
  }

  SubscriptionUiColors _ui(BuildContext context) =>
      SubscriptionUiColors.of(context);

  @override
  Widget build(BuildContext context) {
    final ui = _ui(context);
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(color: ui.pageFill),
        child: SafeArea(
          top: false,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: Column(
                children: [
                  _buildAppBar(),
                  Expanded(
                    child: SingleChildScrollView(
                      child: RepaintBoundary(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: [
                            const SizedBox(height: 20),
                            _buildAmountSection(),
                            const SizedBox(height: 28),
                            if (_isSupportCheckout)
                              _buildDesktopCheckoutCard()
                            else
                              _buildPlayBillingCard(),
                            const SizedBox(height: 24),
                            _buildInstructions(),
                            const SizedBox(height: 28),
                            _buildActionButtons(),
                            const SizedBox(height: 30),
                            _buildBottomBranding(),
                            const SizedBox(height: 20),
                          ],
                        ),
                      )),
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

  Widget _buildAppBar() {
    return AppTopBar(
      title: _localizations.payment,
      onBack: _isPaying ? () {} : () => Navigator.pop(context),
    );
  }

  Widget _buildAmountSection() {
    final ui = _ui(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: ui.pricingPanelGradient,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: ui.pricingPanelBorder,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Text(
                _localizations.amountToPay,
                style: AppTextStyle(
                  fontSize: 13,
                  color: ui.onPricingMuted,
                  fontFamily: 'Poppins',
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              if (_loadingProduct)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: ui.onPricing,
                    ),
                  ),
                )
              else ...[
                if (_pricing.showOffer && !_usePlayBilling) ...[
                  Text(
                    _pricing.originalPriceLabel,
                    style: AppTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: ui.onPricingFaint,
                      fontFamily: 'Poppins',
                      decoration: TextDecoration.lineThrough,
                      decorationColor: ui.onPricingFaint,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  _usePlayBilling
                      ? _playBilling.displayPrice
                      : _pricing.priceLabel,
                  style: AppTextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w700,
                    color: ui.onPricing,
                    fontFamily: 'Poppins',
                    height: 1,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: ui.pricingCtaFill,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  _localizations.oneYearSubscription,
                  style: AppTextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ui.pricingCtaText,
                    fontFamily: 'Poppins',
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopCheckoutCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentSoft(context, 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.desktop_windows_outlined,
              size: 34,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Desktop subscription',
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.actionBright(context),
              fontFamily: 'Poppins',
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Google Play Billing works on Android only. On Mac/Windows, activate your yearly plan via support.',
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
              fontFamily: 'Poppins',
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SelectableText(
            contactNumber,
            style: AppTextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.accent(context),
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(
            supportEmail,
            style: AppTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.accent(context),
              fontFamily: 'Poppins',
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 18),
            Text(
              _statusMessage!,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayBillingCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentSoft(context, 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.shop_outlined,
              size: 34,
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _localizations.payViaGooglePlay,
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.actionBright(context),
              fontFamily: 'Poppins',
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _localizations.googlePlayPaymentModesHint,
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
              fontFamily: 'Poppins',
              height: 1.4,
            ),
          ),
          if (_productError != null) ...[
            const SizedBox(height: 14),
            Text(
              _localizations.playProductNotReady,
              textAlign: TextAlign.center,
              style: const AppTextStyle(
                fontSize: 12,
                color: AppTheme.red700,
                fontFamily: 'Poppins',
                height: 1.35,
              ),
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isPaying)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.accent(context),
                    ),
                  ),
                if (_isPaying) const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    _statusMessage!,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInstructions() {
    final isDark = AppColors.isDark(context);
    final text = _isSupportCheckout
        ? 'Call or WhatsApp support to pay ${_pricing.priceLabel} for 1 year. Share your registered login after payment — access unlocks once support activates your account.'
        : _localizations.googlePlayPaymentInstructions;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark
            ? Color.alphaBlend(
                AppTheme.amber.withValues(alpha: 0.10),
                AppColors.card(context),
              )
            : AppTheme.amber50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.amber200.withValues(alpha: isDark ? 0.25 : 0.5),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppTheme.amber600.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.info_outline,
                  size: 16,
                  color: isDark ? AppTheme.amber300 : AppTheme.amber800,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _localizations.important,
                style: AppTextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppTheme.amber300 : AppTheme.orange900,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            text,
            style: AppTextStyle(
              fontSize: 13,
              color: AppColors.secondaryText(context),
              fontFamily: 'Poppins',
              height: 1.4,
            ),
          ),
          if (_isSupportCheckout) ...[
            const SizedBox(height: 10),
            Text(
              _localizations.subscriptionActivatedWithin24Hours,
              style: AppTextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
                fontFamily: 'Poppins',
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required VoidCallback? onTap,
    IconData icon = Icons.payment,
    bool enabled = true,
  }) {
    final isEnabled = enabled && onTap != null && !_isPaying;
    return Opacity(
      opacity: isEnabled || _isPaying ? 1 : 0.55,
      child: SizedBox(
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.action(context).withValues(alpha: 0.95),
                    AppTheme.green800.withValues(alpha: 0.88),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentSoft(context, 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: AppTheme.transparent,
                child: InkWell(
                  onTap: _isPaying ? null : onTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isPaying)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.white,
                            ),
                          )
                        else
                          Icon(icon, size: 22, color: AppTheme.white),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            _isPaying
                                ? _localizations.processingPayment
                                : label,
                            textAlign: TextAlign.center,
                            style: const AppTextStyle(
                              color: AppTheme.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    final ui = _ui(context);
    final fg = ui.secondaryButtonForeground;
    return SizedBox(
      width: double.infinity,
      child: Container(
        decoration: BoxDecoration(
          color: ui.secondaryButtonFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ui.secondaryButtonBorder,
            width: 1.5,
          ),
        ),
        child: Material(
          color: AppTheme.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTextStyle(
                        color: fg,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                      ),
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

  Widget _buildActionButtons() {
    if (_isSupportCheckout) {
      return Column(
        children: [
          _buildPrimaryButton(
            label: _localizations.callSupport,
            icon: Icons.call_outlined,
            onTap: _isPaying ? null : _callSupport,
          ),
          const SizedBox(height: 12),
          _buildSecondaryButton(
            label: _localizations.emailSupport,
            icon: Icons.email_outlined,
            onTap: _isPaying ? null : _emailSupport,
          ),
          const SizedBox(height: 12),
          _buildSecondaryButton(
            label: _localizations.shareOnWhatsApp,
            icon: Icons.chat_outlined,
            onTap: _isPaying ? null : _openWhatsApp,
          ),
          const SizedBox(height: 12),
          _buildSecondaryButton(
            label: "I've paid — Check status",
            icon: Icons.verified_outlined,
            onTap: _isPaying ? null : _checkSubscriptionStatus,
          ),
        ],
      );
    }

    // Keep Pay tappable even after a product load error so the user can retry.
    final canPay = !_isPaying && !_loadingProduct;
    return Column(
      children: [
        _buildPrimaryButton(
          label: _localizations.payWithGooglePlay,
          onTap: canPay ? _startPlayPurchase : null,
          enabled: canPay,
        ),
        if (_productError != null) ...[
          const SizedBox(height: 8),
          Text(
            _localizations.playProductNotReady,
            textAlign: TextAlign.center,
            style: const AppTextStyle(
              fontSize: 11,
              color: AppTheme.red700,
              fontFamily: 'Poppins',
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildSecondaryButton(
          label: _localizations.restorePurchases,
          icon: Icons.restore,
          onTap: _isPaying ? null : _restorePurchases,
        ),
        const SizedBox(height: 12),
        _buildSecondaryButton(
          label: _localizations.callSupport,
          icon: Icons.call_outlined,
          onTap: _callSupport,
        ),
        const SizedBox(height: 12),
        _buildSecondaryButton(
          label: _localizations.emailSupport,
          icon: Icons.email_outlined,
          onTap: _emailSupport,
        ),
      ],
    );
  }

  Widget _buildBottomBranding() {
    final brand = _isSupportCheckout
        ? 'Activation via Chaturbhuj Solutions support'
        : _localizations.securePaymentPoweredByGooglePlay;

    return Column(
      children: [
        Container(
          width: 150,
          height: 1.5,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.action(context).withValues(alpha: 0.05),
                AppColors.action(context),
                AppColors.action(context).withValues(alpha: 0.05),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.security,
              size: 14,
              color: AppColors.accentSoft(context, 0.4),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                brand,
                textAlign: TextAlign.center,
                style: AppTextStyle(
                  fontSize: 11,
                  color: AppColors.accentSoft(context, 0.4),
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
