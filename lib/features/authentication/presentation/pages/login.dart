import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/product_settings_service.dart';
import '../../../../core/services/unit_catalog_service.dart';
import '../../../../core/services/purchase_report_settings_service.dart';
import '../../../../core/services/bill_report_settings_service.dart';
import '../../../../core/services/gst_settings_service.dart';
import '../../../../core/services/stock_report_settings_service.dart';
import '../../../../main.dart' show MyApp, syncAfterLogin;
import '../../../dashboard/presentation/pages/optimized_dashboard_page.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/services/credentials_manager.dart';
import '../../../../core/services/phone_login_service.dart';
import '../../../../core/services/subscription_service.dart';
import '../../../../core/services/logout_service.dart';
import '../../../../core/services/active_session_service.dart';
import '../../../../core/ui/active_session_prompts.dart';
import '../../../../core/ui/subscription_screen.dart';
import 'signup.dart';
import 'email_verification_page.dart';
import 'login_otp_page.dart';
import 'forgot_password_page.dart';
import 'package:c_billing/common_widgets/app_logo_mark.dart';
import 'package:c_billing/common_widgets/twinkling_slogan.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/ui/owner_settings_gate.dart';
import 'package:c_billing/features/authentication/presentation/widgets/landing_preview.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/services/two_step_verification_service.dart';
import 'package:c_billing/core/services/local_user_data_guard.dart';

class LoginPageV2 extends StatefulWidget {
  const LoginPageV2({super.key});

  @override
  State<LoginPageV2> createState() => _LoginPageV2State();
}

class _LoginPageV2State extends State<LoginPageV2>
    with TickerProviderStateMixin {
  final _emailOrPhoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  final Stopwatch _sinceTap = Stopwatch();
  bool _rememberMe = false;
  late AppLocalizations _localizations;
  late final AnimationController _animController;
  late final AnimationController _staggerController;
  late final AnimationController _pulseController;
  late final AnimationController _ringController;
  late final Animation<Offset> _offsetAnimation;
  late final Animation<double> _opacityAnimation;
  late final Animation<double> _pulseScale;
  late final List<Animation<Offset>> _fieldAnimations;
  late final List<Animation<double>> _fieldFadeAnimations;

  @override
  void dispose() {
    _animController.dispose();
    _staggerController.dispose();
    _pulseController.dispose();
    _ringController.dispose();
    _emailOrPhoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations(LanguageService.instance.currentLanguage);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _pulseScale = Tween<double>(begin: 1, end: 1.045).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, -0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeIn));

    // Staggered field animations
    _fieldAnimations = List.generate(4, (index) {
      final start = index * 0.1;
      final end = start + 0.5;
      return Tween<Offset>(
        begin: const Offset(0, 0.15),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(
            start.clamp(0.0, 1.0),
            end.clamp(0.0, 1.0),
            curve: Curves.easeOutCubic,
          ),
        ),
      );
    });

    _fieldFadeAnimations = List.generate(4, (index) {
      final start = index * 0.1;
      final end = start + 0.5;
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _staggerController,
          curve: Interval(
            start.clamp(0.0, 1.0),
            end.clamp(0.0, 1.0),
            curve: Curves.easeOut,
          ),
        ),
      );
    });

    // start after a short delay
    Future.delayed(
      const Duration(milliseconds: 200),
      () => _animController.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 600),
      () => _staggerController.forward(),
    );
    _pulseController.repeat(reverse: true);
    _ringController.repeat();
    _loadRememberedLogin();
    _warmUp();
  }

  /// Opens the connections while the user types, so that is not added to the
  /// sign-in. Both answers are only "not signed in".
  void _warmUp() {
    unawaited(_timed('warm-up server', SubscriptionService().fetchAccessFromApi()));
    unawaited(
      _timed(
        'warm-up database',
        FirebaseFirestore.instance
            .doc('app_config/subscription')
            .get(const GetOptions(source: Source.server)),
      ).then((_) {}, onError: (Object _) {}),
    );
  }

  /// Writes how long a step of the sign-in took to the log.
  static Future<T> _timed<T>(String step, Future<T> work) {
    final clock = Stopwatch()..start();
    return work.whenComplete(
      () => debugPrint('[LoginTime] $step: ${clock.elapsedMilliseconds} ms'),
    );
  }

  /// No animation: the preview already shows the landing screen's shape.
  static Route<void> _landing() => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => const OptimizedDashboardPage(),
    transitionDuration: Duration.zero,
  );

  Future<void> _loadRememberedLogin() async {
    final manager = CredentialsManager();
    await manager.init();
    if (!await manager.isRemembered()) return;
    final email = await manager.getEmail();
    if (!mounted || email == null || email.isEmpty) return;
    setState(() {
      _rememberMe = true;
      _emailOrPhoneController.text = email;
    });
  }

  Future<void> _applyAuthPersistence() async {
    if (!kIsWeb) return;
    try {
      await FirebaseAuth.instance.setPersistence(
        _rememberMe ? Persistence.LOCAL : Persistence.NONE,
      );
    } catch (e) {
      debugPrint('[DEBUG] Auth persistence not applied: $e');
    }
  }

  void _submit() {
    // Becomes the account's email when a contact number was typed, so Remember
    // me and the next pages always work with the email.
    var emailOrPhone = _emailOrPhoneController.text.trim();
    final password = _passwordController.text;
    if (emailOrPhone.isEmpty || password.isEmpty) {
      GlassyToast.show(context, _localizations.enterEmailPhone, kind: GlassyToastKind.warning);
      return;
    }
    final phone = PhoneLoginService.normalize(emailOrPhone);
    if (phone == null && !emailOrPhone.contains('@')) {
      GlassyToast.show(context, _localizations.emailOrContactInvalid, kind: GlassyToastKind.warning);
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _loading = true);
    debugPrint('[DEBUG] Attempting login');
    _sinceTap
      ..reset()
      ..start();

    _applyAuthPersistence().then((_) async {
      if (phone != null) {
        emailOrPhone = await const PhoneLoginService().emailFor(phone, password);
      }
      return _timed(
        'password',
        FirebaseAuth.instance.signInWithEmailAndPassword(
          email: emailOrPhone,
          password: password,
        ),
      );
    }).then((cred) async {
          if (!mounted) return;
          debugPrint('[DEBUG] Login successful for user: ${cred.user?.uid}');

          final user = cred.user;
          if (user == null) {
            setState(() => _loading = false);
            GlassyToast.show(context, _localizations.authError, isError: true);
            return;
          }

          // Require email verification before granting app access. Sign-in just
          // returned a fresh profile, so re-read it only when unverified.
          if (!user.emailVerified) {
            try {
              await user.reload();
            } catch (e) {
              debugPrint('[ERROR] User reload failed: $e');
            }
          }
          final refreshed = FirebaseAuth.instance.currentUser ?? user;
          // Sign-in just made a new token. Only a verification that was read
          // after it is missing in there.
          if (!user.emailVerified) await _refreshIdToken(user);
          if (!refreshed.emailVerified) {
            if (!mounted) return;
            setState(() => _loading = false);
            GlassyToast.show(
              context,
              _localizations.verifyEmailBeforeLogin,
              isError: true,
            );
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => EmailVerificationPage(
                  email: refreshed.email ?? emailOrPhone,
                ),
              ),
            );
            return;
          }

          // The database is far away, so every question that waits for the one
          // before it adds up. These do not depend on each other: ask them all
          // now, and use the answers below in the safe order.
          final uid = refreshed.uid;
          final subscription = SubscriptionService();
          final earlyAccess = _timed(
            'access from server',
            subscription.fetchAccessFromApi(force: true),
          );
          final accessDoc = _timed(
            'access from database',
            subscription.readAccessDoc(),
          );
          final slots = _timed(
            'device places',
            ActiveSessionService.instance.readSlots(uid),
          )..ignore();
          final tenantLoad = _timed(
            'account',
            AccessControlService.instance.loadForCurrentUser(),
          )..ignore();

          // Optional email OTP second factor (flyout setting).
          final twoStep = await _timed(
            'two-step setting',
            TwoStepVerificationService.instance.readEnabled(uid),
          );
          final twoStepOn = twoStep ?? false;

          // Two-device gate: conflict check before OTP; claim only when
          // entering the app (OTP path claims after code verification).
          final sessionGate = await ActiveSessionService.instance.gateLogin(
            uid: uid,
            claimIfAllowed: !twoStepOn,
            slots: slots,
            twoStepOff: twoStep == false,
            onLateRefusal: () => _signOutLate(uid),
          );
          // Until the user is let in, nothing may work with the shop.
          if (!sessionGate.isAllowed || twoStepOn) {
            await tenantLoad.then((_) {}, onError: (Object _) {});
          }
          if (!sessionGate.isAllowed) {
            if (!mounted) return;
            setState(() => _loading = false);
            final continued = await ActiveSessionPrompts.handleGateFailure(
              context: context,
              localizations: _localizations,
              gate: sessionGate,
              uid: refreshed.uid,
            );
            if (!continued) AccessControlService.instance.clear();
            if (!continued || !mounted) return;
            setState(() => _loading = true);
          }

          if (twoStepOn) {
            AccessControlService.instance.clear();
            await _updateRememberedLogin(
              emailOrPhone: emailOrPhone,
              password: password,
              userId: refreshed.uid,
            );

            try {
              await TwoStepVerificationService.instance.sendLoginOtp();
            } catch (e) {
              debugPrint('[ERROR] Failed to send login OTP: $e');
              if (!mounted) return;
              setState(() => _loading = false);
              GlassyToast.show(
                context,
                TwoStepVerificationService.instance
                    .messageFromFunctionsError(e),
                isError: true,
              );
              return;
            }
            if (!mounted) return;
            setState(() => _loading = false);
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => LoginOtpPage(
                  email: refreshed.email ?? emailOrPhone,
                ),
              ),
            );
            return;
          }

          await _enterApp(
            user: refreshed,
            emailOrPhone: emailOrPhone,
            password: password,
            tenantLoad: tenantLoad,
            earlyAccess: earlyAccess,
            accessDoc: accessDoc,
          );
        })
        .catchError((e) {
          if (!mounted) return;
          debugPrint('[ERROR] Login failed: $e');
          setState(() => _loading = false);
          if (e is PhoneLoginException) {
            GlassyToast.show(context, switch (e.error) {
              PhoneLoginError.wrong => _localizations.contactLoginWrong,
              PhoneLoginError.useEmail => _localizations.contactLoginUseEmail,
              PhoneLoginError.tooMany => _localizations.resetTooMany,
              PhoneLoginError.network => _localizations.resetNoInternet,
            }, isError: true);
            return;
          }
          final msg = e is FirebaseAuthException
              ? e.message ?? 'Auth error'
              : e.toString();
          GlassyToast.show(context, GlassyToastStyle.userFacingMessage(msg), isError: true);
        });
  }

  Future<void> _refreshIdToken(User user) async {
    try {
      await (FirebaseAuth.instance.currentUser ?? user).getIdToken(true);
    } catch (e) {
      debugPrint('[ERROR] Token refresh after login failed: $e');
    }
  }

  Future<void> _updateRememberedLogin({
    required String emailOrPhone,
    required String password,
    required String userId,
  }) async {
    final credentialsManager = CredentialsManager();
    try {
      if (_rememberMe) {
        await credentialsManager.saveCredentials(
          email: emailOrPhone,
          password: password,
          userId: userId,
        );
      } else {
        await credentialsManager.clearCredentials();
      }
    } catch (e) {
      debugPrint('[ERROR] Failed to update remembered login: $e');
    }
  }

  /// Another device took the last free place while this one was signing in.
  static Future<void> _signOutLate(String uid) async {
    final context = MyApp.navigatorKey.currentContext;
    if (context == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }
    await LogoutService.instance.logout(context);
  }

  /// The server says there is no paid window, after the app was opened.
  static void _showSubscriptionLate(String uid) {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    MyApp.navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
      (_) => false,
    );
  }

  // The button keeps its spinner until this has opened the next screen.
  Future<void> _enterApp({
    required User user,
    required String emailOrPhone,
    required String password,
    required Future<void> tenantLoad,
    required Future<Map<String, dynamic>?> earlyAccess,
    required Future<AccessDoc?> accessDoc,
  }) async {
    final subscriptionService = SubscriptionService();
    var tenantReady = false;
    try {
      // Tenant path must be the newly signed-in user before settings reads and
      // sync, and the previous account's offline data must be gone.
      await tenantLoad;
      await _timed(
        'clear old data',
        LocalUserDataGuard.ensureBoundToCurrentUser(),
      );
      tenantReady = true;
      // The first bill needs the shop header; do not wait for the sync.
      unawaited(ShopRepository.preload());

      // Initialize session with 2-hour timeout
      SessionManager().initializeSession(user, () {
        debugPrint('[CRITICAL] Session expired - clearing data and logging out');
        // Use LogoutService to ensure all local data is cleared on session expiry
        if (mounted) {
          GlassyToast.show(context, _localizations.sessionExpired, kind: GlassyToastKind.warning);
          LogoutService.instance.onSessionExpired(context);
        }
      });
      debugPrint('[DEBUG] Session timeout set for 2 hours');

      // The dashboard does not calculate with these. The pages that do wait
      // for them in OwnerSettingsGate.
      final settingsReady = _timed('settings', _hydrateOwnerSettings());
      OwnerSettingsGate.waitFor(settingsReady);
      // Local, and never throws. Nothing on the next screen needs it.
      unawaited(
        _updateRememberedLogin(
          emailOrPhone: emailOrPhone,
          password: password,
          userId: user.uid,
        ),
      );

      final isValid = await subscriptionService
          .isValidFromPendingAccess(
            earlyAccess,
            // Staff use the paid window of the shop owner.
            userDoc: AccessControlService.instance.isOwner ? accessDoc : null,
            onLateDeny: () => _showSubscriptionLate(user.uid),
          )
          .timeout(
        const Duration(seconds: 14),
        onTimeout: () => subscriptionService.isWithinLastKnownWindow(),
      );

      // Full server → local sync in background; do not block navigation.
      // Entitlement first: getSubscriptionAccess repairs the paid window so
      // Firestore rules allow the reads. Units first: both load the catalog.
      unawaited(
        Future.wait<void>([earlyAccess, settingsReady]).then((_) async {
          if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
          await syncAfterLogin();
        }).catchError((Object e) {
          debugPrint('[ERROR] Post-login sync failed: $e');
        }),
      );

      if (!mounted || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return;
      }
      final fullName = AccessControlService.instance.accountName;
      final welcomeName = fullName.isNotEmpty
          ? fullName
          : (user.email ?? user.phoneNumber ?? 'user');
      GlassyToast.show(
        context,
        _localizations.loginSuccessful,
        subtitle: '${_localizations.welcomeBack}, $welcomeName',
      );

      if (isValid) {
        debugPrint(
          '[LoginTime] tap to landing: ${_sinceTap.elapsedMilliseconds} ms',
        );
        Navigator.of(context).pushReplacement(_landing());
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
        );
      }
    } catch (e) {
      debugPrint('[ERROR] Error checking subscription/access: $e');
      if (!mounted) return;
      final msg = e.toString();
      if (msg.contains('deactivated') || msg.contains('Employee')) {
        GlassyToast.show(
          context,
          'Account access denied. Contact your shop admin.',
          isError: true,
        );
        await LogoutService.instance.logout(context);
        if (mounted) setState(() => _loading = false);
        return;
      }
      // Never open the app on another account's data: report it as a failed
      // login instead.
      if (!tenantReady) rethrow;
      // Network/access glitches must not interrupt a still-valid paid window.
      final stillValid = await subscriptionService
          .isSubscriptionValid(force: true)
          .timeout(
        const Duration(seconds: 8),
        onTimeout: () => subscriptionService.isWithinLastKnownWindow(),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => stillValid
              ? const OptimizedDashboardPage()
              : const SubscriptionScreen(),
        ),
      );
    }
  }

  /// Hydrate owner-scoped settings from Firestore (reinstall restore).
  ///
  /// Waits for what the first screens calculate with (product columns, units,
  /// GST defaults). Report columns are only used by reports, so they finish in
  /// the background, after product columns so merges see active custom_*.
  Future<void> _hydrateOwnerSettings() async {
    final productColumns = ProductSettingsService.instance.reload();
    unawaited(
      productColumns
          .then(
            (_) => Future.wait([
              PurchaseReportSettingsService.instance.reload(),
              BillReportSettingsService.instance.reload(),
              StockReportSettingsService.instance.reload(),
            ]),
          )
          .then(
            (_) {},
            onError: (Object e, StackTrace _) =>
                debugPrint('[ERROR] Report settings reload failed: $e'),
          ),
    );
    try {
      await Future.wait([
        productColumns,
        UnitCatalogService.instance.reload(),
        GstSettingsService.instance.reload(),
      ]).timeout(const Duration(seconds: 6));
    } catch (e) {
      // Slow network: enter now, the reloads finish in the background.
      debugPrint('[ERROR] Settings reload after login incomplete: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Over the form, not instead of it: after a wrong password everything
    // typed is still there.
    return Stack(
      children: [
        _buildLogin(context),
        if (_loading)
          Positioned.fill(
            child: LandingPreview(label: _localizations.openingYourShop),
          ),
      ],
    );
  }

  Widget _buildLogin(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: AppColors.isDark(context)
                ? const [
                    AppTheme.darkScaffold,
                    AppTheme.darkSurface,
                    AppTheme.darkScaffold,
                  ]
                : const [
                    AppTheme.green50,
                    AppTheme.grey100,
                    AppTheme.green50,
                  ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isTablet = constraints.maxWidth > 600;
              final isDesktop = constraints.maxWidth >= 1000;
              final maxFormWidth = isTablet ? 480.0 : double.infinity;

              // Desktop: side-by-side layout with branding left, form right
              if (isDesktop) {
                return Row(
                  children: [
                    // Left panel - branding
                    Expanded(
                      flex: 5,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.action(context),
                              AppColors.headerEnd(context),
                              AppColors.primaryDark(context),
                            ],
                          ),
                        ),
                        child: Center(
                          child: SlideTransition(
                            position: _offsetAnimation,
                            child: FadeTransition(
                              opacity: _opacityAnimation,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppLogoMark(
                                    isDark: true,
                                    rings: _ringController,
                                    pulse: _pulseScale,
                                    logoSize: 120,
                                  ),
                                  const SizedBox(height: 24),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      _localizations.appName,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 48,
                                        fontWeight: FontWeight.w900,
                                        color: AppTheme.white,
                                        letterSpacing: 3,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TwinklingSlogan(
                                    text: _localizations.backboneOfBusiness,
                                    textAlign: TextAlign.center,
                                    glowColor: AppTheme.white,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w400,
                                      fontStyle: FontStyle.italic,
                                      color: AppTheme.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 48),
                                  // Feature highlights
                                  ...[
                                    '📊 ${_localizations.salesProfitAnalysis}',
                                    '📦 ${_localizations.trackPurchases}',
                                    '👥 ${_localizations.manageCustomers}',
                                  ].map(
                                    (text) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        text,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 14,
                                          color: AppTheme.white.withValues(
                                            alpha: 0.8,
                                          ),
                                        ),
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
                    // Right panel - form
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(
                        child: RepaintBoundary(child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48.0,
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 420,
                                ),
                                child: _buildLoginForm(),
                              ),
                            ),
                          ),
                        )),
                      ),
                    ),
                  ],
                );
              }

              // Mobile/Tablet: existing layout (unchanged)
              return SingleChildScrollView(
                child: RepaintBoundary(child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isTablet ? constraints.maxWidth * 0.1 : 24.0,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SlideTransition(
                          position: _offsetAnimation,
                          child: FadeTransition(
                            opacity: _opacityAnimation,
                            child: Column(
                              children: [
                                AppLogoMark(
                                  isDark: AppColors.isDark(context),
                                  rings: _ringController,
                                  pulse: _pulseScale,
                                  logoSize: 96,
                                ),
                                Text(
                                  _localizations.appName,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primaryText(context),
                                    letterSpacing: 0,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TwinklingSlogan(
                                  text: _localizations.backboneOfBusiness,
                                  textAlign: TextAlign.center,
                                  glowColor: AppColors.action(context),
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    fontStyle: FontStyle.italic,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                        // Login Card with Glassmorphism
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxFormWidth),
                            child: SlideTransition(
                              position: _offsetAnimation,
                              child: FadeTransition(
                                opacity: _opacityAnimation,
                                child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Welcome Back Header
                                          Text(
                                            _localizations.welcomeBack,
                                            style: AppTextStyle(
                                              fontSize: 28,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primaryText(context),
                                              fontFamily: 'Poppins',
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            _localizations.signInToAccount,
                                            style: AppTextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w400,
                                              color: AppColors.mutedText(context),
                                              fontFamily: 'Poppins',
                                            ),
                                          ),
                                          const SizedBox(height: 28),
                                          // Email field with animation
                                          SlideTransition(
                                            position: _fieldAnimations[0],
                                            child: FadeTransition(
                                              opacity: _fieldFadeAnimations[0],
                                              child: _buildAnimatedInputField(
                                                controller:
                                                    _emailOrPhoneController,
                                                hintText:
                                                    _localizations.emailOrContact,
                                                icon: Icons.person_outline,
                                                keyboardType:
                                                    TextInputType.emailAddress,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          // Password field with animation
                                          SlideTransition(
                                            position: _fieldAnimations[1],
                                            child: FadeTransition(
                                              opacity: _fieldFadeAnimations[1],
                                              child:
                                                  _buildAnimatedPasswordField(),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          SlideTransition(
                                            position: _fieldAnimations[2],
                                            child: FadeTransition(
                                              opacity: _fieldFadeAnimations[2],
                                              child: _buildRememberMeRow(
                                                forgotColor: AppColors.accent(
                                                  context,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          // Sign In Button with animation
                                          SlideTransition(
                                            position: _fieldAnimations[3],
                                            child: FadeTransition(
                                              opacity: _fieldFadeAnimations[3],
                                              child: _buildSignInButton(),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          // OR Divider
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Divider(
                                                  color: AppTheme.grey300,
                                                  thickness: 1,
                                                ),
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 16,
                                                    ),
                                                child: Text(
                                                  _localizations.orDivider,
                                                  style: AppTextStyle(
                                                    color: AppColors.mutedText(context),
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    letterSpacing: 1,
                                                    fontFamily: 'Poppins',
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Divider(
                                                  color: AppTheme.grey300,
                                                  thickness: 1,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 24),
                                          // Google Sign In Button
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton(
                                              onPressed: () {},
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 14,
                                                    ),
                                                side: BorderSide(
                                                  color: AppColors.border(
                                                    context,
                                                  ),
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Image.asset(
                                                    'assets/images/google.png',
                                                    width: 22,
                                                    height: 22,
                                                    errorBuilder:
                                                        (
                                                          context,
                                                          error,
                                                          stackTrace,
                                                        ) {
                                                          return Container(
                                                            width: 22,
                                                            height: 22,
                                                            decoration:
                                                                BoxDecoration(
                                                                  color: Colors
                                                                      .white,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        4,
                                                                      ),
                                                                ),
                                                            child: const Center(
                                                              child: Text(
                                                                'G',
                                                                style: TextStyle(
                                                                  fontSize: 14,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Colors
                                                                      .red,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Text(
                                                    _localizations
                                                        .continueWithGoogle,
                                                    style: AppTextStyle(
                                                      color: AppColors.primaryText(context),
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontFamily: 'Poppins',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        const SizedBox(height: 40),
                        // Sign up link
                        SlideTransition(
                          position: _offsetAnimation,
                          child: FadeTransition(
                            opacity: _opacityAnimation,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _localizations.dontHaveAccount,
                                  style: TextStyle(
                                    color: AppColors.mutedText(context),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => SignupPage(),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    _localizations.signUp,
                                    style: TextStyle(
                                      color: AppColors.action(context),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                )),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openForgotPassword() async {
    final typed = _emailOrPhoneController.text;
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        // The reset is by email, so a contact number is not carried over.
        builder: (_) =>
            ForgotPasswordPage(email: typed.contains('@') ? typed : ''),
      ),
    );
    if (!mounted || email == null || email.isEmpty) return;
    // Ready to sign in with the new password.
    _emailOrPhoneController.text = email;
    _passwordController.clear();
  }

  Widget _buildRememberMeRow({required Color forgotColor}) {
    return Row(
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: _rememberMe,
            onChanged: _loading
                ? null
                : (value) {
                    setState(() {
                      _rememberMe = value ?? false;
                    });
                  },
            activeColor: AppColors.action(context),
            checkColor: AppTheme.white,
            side: BorderSide(color: AppColors.border(context)),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _loading
              ? null
              : () {
                  setState(() {
                    _rememberMe = !_rememberMe;
                  });
                },
          child: Text(
            _localizations.rememberMe,
            style: AppTextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
            ),
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: _loading ? null : _openForgotPassword,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            _localizations.forgotPasswordQuestion,
            style: AppTextStyle(
              color: forgotColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }

  // Reusable login form widget used by both desktop and mobile layouts.
  Widget _buildLoginForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Welcome Back Header
        Text(
          _localizations.welcomeBack,
          style: AppTextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _localizations.signInToAccount,
          style: AppTextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.secondaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 28),
        SlideTransition(
          position: _fieldAnimations[0],
          child: FadeTransition(
            opacity: _fieldFadeAnimations[0],
            child: _buildAnimatedInputField(
              controller: _emailOrPhoneController,
              hintText: _localizations.emailOrContact,
              icon: Icons.person_outline,
              keyboardType: TextInputType.emailAddress,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SlideTransition(
          position: _fieldAnimations[1],
          child: FadeTransition(
            opacity: _fieldFadeAnimations[1],
            child: _buildAnimatedPasswordField(),
          ),
        ),
        const SizedBox(height: 12),
        SlideTransition(
          position: _fieldAnimations[2],
          child: FadeTransition(
            opacity: _fieldFadeAnimations[2],
            child: _buildRememberMeRow(forgotColor: AppColors.action(context)),
          ),
        ),
        const SizedBox(height: 24),
        SlideTransition(
          position: _fieldAnimations[3],
          child: FadeTransition(
            opacity: _fieldFadeAnimations[3],
            child: _buildSignInButton(),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Divider(color: AppTheme.grey300, thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _localizations.orDivider,
                style: AppTextStyle(
                  color: AppColors.mutedText(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
            Expanded(child: Divider(color: AppTheme.grey300, thickness: 1)),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 14),
              side: BorderSide(color: AppColors.border(context)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/google.png',
                  width: 22,
                  height: 22,
                  errorBuilder: (_, _, _) => Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Center(
                      child: Text(
                        'G',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.red,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _localizations.continueWithGoogle,
                  style: AppTextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _localizations.dontHaveAccount,
              style: TextStyle(
                color: AppColors.mutedText(context),
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => SignupPage()));
              },
              child: Text(
                _localizations.signUp,
                style: TextStyle(
                  color: AppColors.action(context),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAnimatedInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required TextInputType keyboardType,
    String? label,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label ?? hintText,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.inputFill(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: AppTextStyle(
                color: AppColors.mutedText(context),
                fontSize: 15,
                fontWeight: FontWeight.w400,
                fontFamily: 'Poppins',
              ),
              prefixIcon: Icon(
                icon,
                color: AppColors.mutedText(context),
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
            style: AppTextStyle(
              color: AppColors.primaryText(context),
              fontSize: 15,
              fontWeight: FontWeight.w500,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _localizations.password,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.inputFill(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: TextField(
            controller: _passwordController,
            obscureText: _obscure,
            decoration: InputDecoration(
              hintText: _localizations.password,
              hintStyle: AppTextStyle(
                color: AppColors.mutedText(context),
                fontSize: 15,
                fontWeight: FontWeight.w400,
                fontFamily: 'Poppins',
              ),
              prefixIcon: Icon(
                Icons.lock_outline,
                color: AppColors.mutedText(context),
                size: 20,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.mutedText(context),
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
            style: AppTextStyle(
              color: AppColors.primaryText(context),
              fontSize: 15,
              fontWeight: FontWeight.w500,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSignInButton() {
    final fill = AppColors.action(context);
    const label = AppTheme.white;
    const radius = BorderRadius.all(Radius.circular(28));
    return Container(
      width: double.infinity,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: fill.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _loading ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: label,
          disabledBackgroundColor: fill.withValues(alpha: 0.5),
          disabledForegroundColor: label,
          elevation: 0,
          minimumSize: const Size.fromHeight(54),
          shape: const RoundedRectangleBorder(borderRadius: radius),
        ),
        child: _loading
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(label),
                  strokeWidth: 2,
                ),
              )
            : Text(
                _localizations.signIn,
                style: AppTextStyle(
                  color: label,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Poppins',
                ),
              ),
      ),
    );
  }
}
