import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../main.dart' show MyApp, initializeServices, syncAfterLogin;
import '../../features/authentication/presentation/pages/login.dart';
import '../../features/authentication/presentation/pages/email_verification_page.dart';
import '../../features/authentication/presentation/pages/login_otp_page.dart';
import '../../features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import '../services/two_step_verification_service.dart';
import '../services/live_sync_service.dart';
import '../services/local_user_data_guard.dart';
import '../services/sync_bootstrap.dart';
import '../services/bill_report_settings_service.dart';
import '../services/gst_settings_service.dart';
import '../services/purchase_report_settings_service.dart';
import '../services/product_settings_service.dart';
import '../services/unit_catalog_service.dart';
import '../services/stock_report_settings_service.dart';
import '../../core/services/biometric_service.dart';
import '../services/credentials_manager.dart';
import '../services/language_service.dart';
import '../services/subscription_service.dart';
import '../services/active_session_service.dart';
import '../services/logout_service.dart';
import '../services/startup_answer.dart';
import '../localization/app_localizations.dart';
import 'active_session_prompts.dart';
import 'subscription_screen.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_logo_mark.dart';
import 'package:c_billing/common_widgets/twinkling_slogan.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';

class SplashPage extends StatefulWidget {
  final Duration duration;

  const SplashPage({
    super.key,
    this.duration = const Duration(milliseconds: 400),
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  static const _stepLabels = [
    'Checking license',
    'Connecting to cloud sync',
    'Loading your workspace',
    'Preparing dashboard',
  ];

  Timer? _timer;
  Timer? _creepTimer;
  Timer? _watchdogTimer;
  bool _didNavigate = false;
  bool _sessionPrepared = false;
  late CredentialsManager _credentialsManager;
  late AppLocalizations _localizations;
  final SubscriptionService _subscriptionService = SubscriptionService();
  bool _showUnlockButton = false;

  /// True while biometric sheet is open or app is opening after success.
  bool _isUnlocking = false;
  bool _didAutoPromptBiometric = false;

  /// Index of the step currently running (0..3). Steps below are done.
  int _activeStep = 0;
  double _creepCeiling = 0.12;

  late final AnimationController _introController;
  late final AnimationController _pulseController;
  late final AnimationController _ringController;
  late final AnimationController _bgRingController;
  late final AnimationController _progressController;

  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _nameFade;
  late final Animation<Offset> _nameSlide;
  late final Animation<double> _lineProgress;
  late final Animation<double> _taglineFade;
  late final Animation<double> _footerFade;
  late final Animation<Offset> _footerSlide;
  late final Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _bgRingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8400),
    );
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: 0,
    );

    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.55, end: 1).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOutBack),
      ),
    );
    _nameFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.28, 0.62, curve: Curves.easeOut),
    );
    _nameSlide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _introController,
            curve: const Interval(0.28, 0.68, curve: Curves.easeOutCubic),
          ),
        );
    _lineProgress = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.48, 0.75, curve: Curves.easeOutCubic),
    );
    _taglineFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.55, 0.85, curve: Curves.easeOut),
    );
    _footerFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.68, 1, curve: Curves.easeOut),
    );
    _footerSlide = Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _introController,
            curve: const Interval(0.68, 1, curve: Curves.easeOutCubic),
          ),
        );
    _pulseScale = Tween<double>(begin: 1, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _introController.forward();
    _pulseController.repeat(reverse: true);
    _ringController.repeat();
    _bgRingController.repeat();

    _credentialsManager = CredentialsManager();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        precacheImage(const AssetImage('assets/images/app_logo.png'), context);
      }
    });

    // Hard ceiling: never leave the user stuck on splash forever.
    _watchdogTimer = Timer(const Duration(seconds: 18), () {
      if (!mounted || _didNavigate || _showUnlockButton) return;
      debugPrint('[ERROR] Splash watchdog — forcing login');
      _goToLogin();
    });

    Future.microtask(() => _initializeApp());
  }

  // Server checks of a returning user run together and share this time. After
  // it the last confirmed answers open the app; a late "no" still ends the
  // session (see [_endSession]).
  static const _checkBudget = Duration(milliseconds: 2000);
  final Stopwatch _checkClock = Stopwatch();
  Duration get _budgetLeft {
    final left = _checkBudget - _checkClock.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  Future<bool>? _tenantLoad;
  Future<Map<String, dynamic>?>? _accessAnswer;
  DateTime? _gatePassedAt;

  /// Set when no code was asked because two-step was off at the last check.
  bool _openedWithoutCode = false;

  /// Requests everything that does not depend on another answer.
  void _startServerChecks() {
    _checkClock
      ..reset()
      ..start();
    _tenantLoad = _loadTenant()..ignore();
    _accessAnswer = _subscriptionService.fetchAccessFromApi(force: true);
  }

  /// True once the app may work with a shop: from an earlier start in this
  /// process, or the last confirmed one.
  /// Set in [_loadTenant]: Firebase is not ready yet when this page is made.
  bool _shopInUse = false;

  Future<bool> _loadTenant() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    var gaveUp = false;
    final access = AccessControlService.instance;
    _shopInUse = access.isLoaded;
    final load = access.loadForCurrentUser(holdShopChange: () => _shopInUse);
    // The load can answer after the limit below, and still counts.
    load.then<void>(
      (_) {
        if (gaveUp && access.shopChangePending) {
          unawaited(_startWithNewShop(uid));
        }
      },
      onError: (Object e) {
        if (gaveUp && e is StateError) unawaited(_endSession(uid, '$e'));
      },
    );
    return load
        .then((_) => true)
        .timeout(
          const Duration(seconds: 6),
          onTimeout: () {
            gaveUp = _shopInUse = true;
            throw TimeoutException('Account load');
          },
        );
  }

  /// The server refused this session after the app was already open.
  static Future<void> _endSession(String uid, String reason) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    debugPrint('[Splash] Ending session: $reason');
    final context = MyApp.navigatorKey.currentContext;
    if (context == null || !context.mounted) {
      await FirebaseAuth.instance.signOut();
      return;
    }
    await LogoutService.instance.logout(context);
  }

  /// The account now belongs to another shop. Running syncs finish with the
  /// old shop first, so records of the two shops never mix.
  static Future<bool> _switchShop(String uid) async {
    final access = AccessControlService.instance;
    LiveSyncService.instance.stop();
    while (SyncBootstrap.isSyncing) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    // Signed out, or handled already, while waiting.
    if (FirebaseAuth.instance.currentUser?.uid != uid) return false;
    return access.shopChangePending && await access.adoptNewShop(uid);
  }

  /// Same, when the app is already open: clear the old data and open again.
  static Future<void> _startWithNewShop(String uid) async {
    if (!await _switchShop(uid)) return;
    try {
      await LocalUserDataGuard.ensureBoundToCurrentUser();
    } catch (e) {
      debugPrint('[Splash] Clearing old shop data failed: $e');
    }
    _replaceAll(const SplashPage());
  }

  static void _replaceAll(Widget page) {
    MyApp.navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => page),
      (_) => false,
    );
  }

  Future<void> _prepareSession({bool force = false}) async {
    if (_sessionPrepared && !force && AccessControlService.instance.isLoaded) {
      return;
    }
    final access = AccessControlService.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    await answerWithin<bool>(
      _tenantLoad ?? _loadTenant(),
      budget: _budgetLeft,
      known: () async {
        // First, so an answer that arrives right now does not switch the shop.
        final before = _shopInUse;
        _shopInUse = true;
        if (await access.restoreLastConfirmed(uid)) return true;
        _shopInUse = before;
        return null;
      },
      onLate: (_) {
        if (access.shopChangePending) unawaited(_startWithNewShop(uid));
      },
      onLateError: (e) {
        if (e is StateError) unawaited(_endSession(uid, '$e'));
      },
    );
    if (access.shopChangePending) await _switchShop(uid);
    await LocalUserDataGuard.ensureBoundToCurrentUser().timeout(
      const Duration(seconds: 3),
    );
    _sessionPrepared = true;
  }

  void _startCreep(double ceiling) {
    _creepCeiling = ceiling.clamp(0.0, 1.0);
    _creepTimer?.cancel();
    _creepTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (!mounted || _showUnlockButton) return;
      final cur = _progressController.value;
      if (cur >= _creepCeiling) return;
      final next = (cur + 0.01).clamp(0.0, _creepCeiling);
      // Progress bar listens to the controller; avoid rebuilding the whole page.
      _progressController.value = next;
    });
  }

  void _stopCreep() {
    _creepTimer?.cancel();
    _creepTimer = null;
  }

  Future<void> _setLoadState({
    required int step,
    required double progress,
  }) async {
    if (!mounted) return;
    final next = progress.clamp(0.0, 1.0);
    _stopCreep();
    setState(() {
      _activeStep = step.clamp(0, _stepLabels.length - 1);
    });
    // Animate without blocking startup work — awaiting 500ms+ per step
    // previously stacked several seconds onto splash alone.
    unawaited(
      _progressController.animateTo(
        next,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      ),
    );
    // Keep the bar alive between milestones.
    final ceiling = (next + 0.14).clamp(0.0, 0.96);
    if (next < 0.96) _startCreep(ceiling);
  }

  Future<void> _initializeApp() async {
    try {
      unawaited(_setLoadState(step: 0, progress: 0.12));

      await initializeServices();
      unawaited(_setLoadState(step: 1, progress: 0.36));

      // CredentialsManager.init() already ran inside initializeServices().
      _credentialsManager = CredentialsManager();
      if (mounted) {
        setState(() {
          _localizations = AppLocalizations.of(
            LanguageService.instance.currentLanguage,
          );
        });
      }

      debugPrint('[DEBUG] Splash page - checking for remembered login');
      unawaited(_setLoadState(step: 1, progress: 0.45));

      if (await _credentialsManager.isRemembered()) {
        debugPrint('[DEBUG] Remembered login found, attempting auto-login');
        unawaited(_setLoadState(step: 2, progress: 0.58));

        final currentUser = await _restoredUser();
        if (currentUser != null) {
          debugPrint(
            '[DEBUG] Firebase user already authenticated: ${currentUser.uid}',
          );
          final reload = currentUser
              .reload()
              .timeout(const Duration(seconds: 3))
              .catchError((Object e) {
                debugPrint('[ERROR] User reload on splash failed: $e');
              });
          // A verified email stays verified, so only an unverified one waits.
          if (!currentUser.emailVerified) await reload;
          final refreshed = FirebaseAuth.instance.currentUser ?? currentUser;
          if (!refreshed.emailVerified) {
            debugPrint('[DEBUG] Email not verified — opening verification page');
            unawaited(_setLoadState(step: 3, progress: 1));
            _goToEmailVerification(refreshed.email ?? '');
            return;
          }
          _startServerChecks();
          // Claim now unless OTP is required (OTP page claims after verify).
          // Claiming before biometric unlock closes the race where another
          // device could log in while this splash is waiting for fingerprint.
          final twoStep = TwoStepVerificationService.instance;
          final twoStepOn = await answerWithin<bool>(
            twoStep.isEnabledForUid(refreshed.uid),
            budget: _budgetLeft,
            known: () => twoStep.lastKnownEnabled(refreshed.uid),
            onLate: (enabled) {
              // Turned on elsewhere: start again and ask for the code.
              if (enabled &&
                  _openedWithoutCode &&
                  FirebaseAuth.instance.currentUser?.uid == refreshed.uid) {
                _replaceAll(const SplashPage());
              }
            },
          );
          _openedWithoutCode = !twoStepOn;
          if (!await _passActiveSessionGate(
            user: refreshed,
            claimIfAllowed: !twoStepOn,
          )) {
            return;
          }
          if (twoStepOn && await _requireLoginOtpIfEnabled(refreshed)) {
            return;
          }
          unawaited(_setLoadState(step: 3, progress: 0.92));
          _reloadSettingsInBackground();
          _goToDashboard();
          return;
        }

        if (kIsWeb) {
          debugPrint('[DEBUG] No web session to restore, going to login');
          unawaited(_setLoadState(step: 3, progress: 1));
          _goToLogin();
          return;
        }

        await _attemptAutoLogin();
      } else {
        debugPrint('[DEBUG] Remember me is off, going to login');
        try {
          if (FirebaseAuth.instance.currentUser != null) {
            await FirebaseAuth.instance.signOut();
          }
        } catch (e) {
          debugPrint('[ERROR] Sign out before login failed: $e');
        }
        unawaited(_setLoadState(step: 3, progress: 1));
        _timer = Timer(widget.duration, _goToLogin);
      }
    } catch (e) {
      debugPrint('[ERROR] Error during initialization: $e');
      unawaited(_setLoadState(step: 3, progress: 1));
      _timer = Timer(widget.duration, _goToLogin);
    }
  }

  Future<User?> _restoredUser() async {
    final existing = FirebaseAuth.instance.currentUser;
    if (existing != null) return existing;
    try {
      return await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 2));
    } on TimeoutException {
      return FirebaseAuth.instance.currentUser;
    }
  }

  Future<void> _attemptAutoLogin() async {
    try {
      final credentials = await _credentialsManager.getStoredCredentials();

      if (credentials == null) {
        debugPrint('[DEBUG] Stored credentials are invalid');
        unawaited(_setLoadState(step: 3, progress: 1));
        _timer = Timer(const Duration(milliseconds: 400), _goToLogin);
        return;
      }

      final email = credentials['email'] as String;
      final password = credentials['password'] as String;

      debugPrint('[DEBUG] Attempting auto-login with email: ***');
      unawaited(_setLoadState(step: 2, progress: 0.7));

      final userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password)
          .timeout(const Duration(seconds: 6));

      if (userCredential.user != null) {
        debugPrint(
          '[DEBUG] Auto-login successful for: ${userCredential.user!.uid}',
        );
        try {
          await userCredential.user!
              .reload()
              .timeout(const Duration(seconds: 3));
        } catch (e) {
          debugPrint('[ERROR] Auto-login user reload failed: $e');
        }
        final refreshed =
            FirebaseAuth.instance.currentUser ?? userCredential.user!;
        if (!refreshed.emailVerified) {
          unawaited(_setLoadState(step: 3, progress: 1));
          _goToEmailVerification(refreshed.email ?? email);
          return;
        }
        _startServerChecks();
        final twoStepOn = await TwoStepVerificationService.instance
            .isEnabledForUid(refreshed.uid);
        _openedWithoutCode = !twoStepOn;
        if (!await _passActiveSessionGate(
          user: refreshed,
          claimIfAllowed: !twoStepOn,
        )) {
          return;
        }
        if (twoStepOn &&
            await _requireLoginOtpIfEnabled(refreshed, emailHint: email)) {
          return;
        }
        unawaited(_setLoadState(step: 3, progress: 0.95));
        _reloadSettingsInBackground();
        _goToDashboard();
      } else {
        debugPrint('[ERROR] Auto-login failed: user is null');
        _goToLogin();
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('[ERROR] Auto-login failed: ${e.code} - ${e.message}');
      await _credentialsManager.clearCredentials();
      unawaited(_setLoadState(step: 3, progress: 1));
      _timer = Timer(const Duration(milliseconds: 400), _goToLogin);
    } on TimeoutException catch (_) {
      debugPrint('[ERROR] Auto-login timed out - going to login');
      unawaited(_setLoadState(step: 3, progress: 1));
      _timer = Timer(const Duration(milliseconds: 300), _goToLogin);
    } catch (e) {
      debugPrint('[ERROR] Unexpected error during auto-login: $e');
      unawaited(_setLoadState(step: 3, progress: 1));
      _timer = Timer(const Duration(milliseconds: 400), _goToLogin);
    }
  }

  void _goToLogin() {
    if (_didNavigate) return;
    _didNavigate = true;
    _watchdogTimer?.cancel();
    _stopCreep();
    if (mounted) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPageV2()));
    }
  }

  void _goToEmailVerification(String email) {
    if (_didNavigate) return;
    _didNavigate = true;
    _watchdogTimer?.cancel();
    _stopCreep();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => EmailVerificationPage(email: email),
        ),
      );
    }
  }

  // Returns true when navigation to OTP page was started (caller should return).
  Future<bool> _requireLoginOtpIfEnabled(
    User user, {
    String? emailHint,
  }) async {
    final enabled =
        await TwoStepVerificationService.instance.isEnabledForUid(user.uid);
    if (!enabled) return false;

    // Recent server/in-session OTP stamp — skip another OTP challenge.
    if (await TwoStepVerificationService.instance
        .hasRecentLoginVerified(user.uid)) {
      return false;
    }

    try {
      await TwoStepVerificationService.instance.sendLoginOtp();
    } catch (e) {
      debugPrint('[ERROR] Splash login OTP send failed: $e');
      if (mounted) {
        GlassyToast.show(
          context,
          TwoStepVerificationService.instance.messageFromFunctionsError(e),
          isError: true,
        );
      }
      _goToLogin();
      return true;
    }

    unawaited(_setLoadState(step: 3, progress: 1));
    _stopCreep();
    if (!mounted) return true;
    if (_didNavigate) return true;
    _didNavigate = true;
    _watchdogTimer?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LoginOtpPage(
          email: user.email ?? emailHint ?? '',
        ),
      ),
    );
    return true;
  }

  void _reloadSettingsInBackground() {
    Future.microtask(() async {
      try {
        // Owner-scoped report + product custom columns (survive reinstall).
        await ProductSettingsService.instance.reload();
        await UnitCatalogService.instance.reload();
        await Future.wait([
          BillReportSettingsService.instance.reload(),
          PurchaseReportSettingsService.instance.reload(),
          StockReportSettingsService.instance.reload(),
          GstSettingsService.instance.reload(),
        ]);
      } catch (e) {
        debugPrint(
          '[DEBUG] Background settings reload error (non-critical): $e',
        );
      }
    });
  }

  void _goToDashboard() {
    if (mounted) {
      debugPrint('[DEBUG] User logged in, checking biometric lock status');
      _checkBiometricLockAndNavigate();
    }
  }

  Future<void> _checkBiometricLockAndNavigate() async {
    try {
      final biometricService = BiometricService.instance;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final isLockEnabled = await biometricService.isBiometricLockEnabled(
        userId: uid,
      );

      debugPrint('[DEBUG] Biometric lock enabled: $isLockEnabled');

      if (isLockEnabled && mounted) {
        setState(() => _showUnlockButton = true);
        // Auto-prompt biometric so unlock is one gesture, not tap + scan.
        _autoPromptBiometricOnce();
      } else {
        _navigateToDashboard();
      }
    } catch (e) {
      debugPrint('[ERROR] Error checking biometric lock: $e');
      final canUse = await BiometricService.instance.canUseBiometrics();
      if (!mounted) return;
      if (canUse) {
        setState(() => _showUnlockButton = true);
        _autoPromptBiometricOnce();
      } else {
        _navigateToDashboard();
      }
    }
  }

  void _autoPromptBiometricOnce() {
    if (_didAutoPromptBiometric) return;
    _didAutoPromptBiometric = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isUnlocking) return;
      _showUnlockBiometric();
    });
  }

  Future<void> _signInWithPasswordInstead() async {
    if (_isUnlocking) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      debugPrint('[ERROR] Sign out before password login failed: $e');
    }
    _goToLogin();
  }

  Future<void> _showFingerprintDialog(String userId) async {
    if (_isUnlocking) return;
    if (mounted) setState(() => _isUnlocking = true);

    try {
      final biometricService = BiometricService.instance;

      final isAuthenticated = await biometricService.authenticate(
        reason: 'Verify your identity to continue',
        useErrorDialogs: true,
        stickyAuth: true,
      );

      if (isAuthenticated && mounted) {
        debugPrint('[DEBUG] Fingerprint authentication successful');
        // Keep loader visible until landing page replaces splash.
        await _navigateToDashboard();
      } else {
        debugPrint('[DEBUG] Fingerprint authentication cancelled/failed');
        if (mounted) {
          setState(() => _isUnlocking = false);
          GlassyToast.show(
            context,
            'Authentication cancelled. Tap "Unlock Now" to try again.',
          );
        }
      }
    } catch (e) {
      debugPrint('[ERROR] Error during fingerprint authentication: $e');
      if (mounted) {
        setState(() => _isUnlocking = false);
        GlassyToast.show(
          context,
          'Authentication error: ${e.toString()}',
          isError: true,
        );
      }
    }
  }

  /// Two-device login gate. On block: pick a device to sign out, or abort.
  Future<bool> _passActiveSessionGate({
    required User user,
    required bool claimIfAllowed,
  }) async {
    // The gate already ran moments ago; ask again only after a long unlock.
    final passedAt = _gatePassedAt;
    if (passedAt != null &&
        DateTime.now().difference(passedAt) < const Duration(minutes: 1)) {
      return true;
    }
    if (passedAt != null) _checkClock.reset();
    final sessions = ActiveSessionService.instance;
    final gate = await answerWithin<ActiveSessionGateResult>(
      sessions.gateLogin(uid: user.uid, claimIfAllowed: claimIfAllowed),
      budget: _budgetLeft,
      // With two-step on, the slot is only given after the server's answer.
      known: () async =>
          _openedWithoutCode && await sessions.wasClaimedHere(user.uid)
          ? const ActiveSessionGateResult.allowed()
          : null,
      onLate: (late) {
        if (late.status == ActiveSessionGateStatus.sessionRevoked ||
            late.status == ActiveSessionGateStatus.blockedOtherDevice) {
          unawaited(_endSession(user.uid, 'signed out by another device'));
        }
      },
    );
    if (gate.isAllowed) {
      if (claimIfAllowed) _gatePassedAt = DateTime.now();
      return true;
    }

    if (!mounted) return false;
    final continued = await ActiveSessionPrompts.handleGateFailure(
      context: context,
      localizations: _localizations,
      gate: gate,
      uid: user.uid,
    );
    if (continued) return true;

    try {
      await _credentialsManager.clearCredentials();
    } catch (e) {
      debugPrint('[ERROR] Clear credentials after session block: $e');
    }
    unawaited(_setLoadState(step: 3, progress: 1));
    _goToLogin();
    return false;
  }

  Future<void> _navigateToDashboard() async {
    if (!mounted || _didNavigate) return;

    final authed = FirebaseAuth.instance.currentUser;
    if (authed == null) {
      _goToLogin();
      return;
    }
    if (!await _passActiveSessionGate(user: authed, claimIfAllowed: true)) {
      return;
    }

    try {
      await _prepareSession();
    } catch (e) {
      debugPrint('[ERROR] Access control load failed: $e');
      final msg = e.toString();
      if (msg.contains('deactivated') || msg.contains('Employee')) {
        if (mounted) {
          GlassyToast.show(
            context,
            'Account access denied. Contact your shop admin.',
            isError: true,
          );
          _goToLogin();
        }
        return;
      }
      // Network glitches: continue with offline entitlement path below.
      debugPrint('[DEBUG] Continuing after access soft-fail: $e');
    }

    try {
      debugPrint('[DEBUG] Checking subscription status...');
      unawaited(_setLoadState(step: 3, progress: 0.98));
      // Offline-warm devices still recheck the server briefly so admin
      // Inactive revoke wins; timeout keeps last-known window (fail-open).
      final isSubscriptionValid = await _subscriptionService
          .isSubscriptionValidQuick(
            pending: _accessAnswer,
            warmBudget: _budgetLeft,
            onLateDeny: () {
              if (FirebaseAuth.instance.currentUser?.uid == authed.uid) {
                _replaceAll(const SubscriptionScreen());
              }
            },
          )
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () => _subscriptionService.isWithinLastKnownWindow(),
          );

      if (!isSubscriptionValid) {
        debugPrint(
          '[DEBUG] Subscription required, redirecting to subscription screen',
        );
        if (!mounted || _didNavigate) return;
        _didNavigate = true;
        _watchdogTimer?.cancel();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
        );
        return;
      }

      syncAfterLogin().catchError((e) {
        debugPrint('[ERROR] Post-login sync failed: $e');
      });

      debugPrint('[DEBUG] Subscription valid, navigating to dashboard');
      if (!mounted || _didNavigate) return;
      _didNavigate = true;
      _watchdogTimer?.cancel();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OptimizedDashboardPage()),
      );
    } catch (e) {
      debugPrint('[ERROR] Error checking subscription: $e');
      // Only show paywall when access is definitively expired.
      final stillValid = await _subscriptionService
          .hasOfflineEntitlement();
      if (stillValid) {
        syncAfterLogin().catchError((err) {
          debugPrint('[ERROR] Post-login sync failed: $err');
        });
      }
      if (!mounted || _didNavigate) return;
      _didNavigate = true;
      _watchdogTimer?.cancel();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => stillValid
              ? const OptimizedDashboardPage()
              : const SubscriptionScreen(),
        ),
      );
    }
  }

  void _showUnlockBiometric() {
    if (_isUnlocking) return;
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      debugPrint('[DEBUG] Unlock Now tapped, showing fingerprint dialog');
      _showFingerprintDialog(currentUser.uid);
    } else {
      debugPrint('[ERROR] No current user found');
      GlassyToast.show(context, 'Please log in first', isError: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watchdogTimer?.cancel();
    _stopCreep();
    _introController.dispose();
    _pulseController.dispose();
    _ringController.dispose();
    _bgRingController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  String get _appTitle => _localizations.appName;

  @override
  Widget build(BuildContext context) {
    if (DesktopCanvas.isDesktopPlatform) return _buildDesktopSplash(context);
    return _buildMobileSplash(context);
  }

  // Desktop and web compact splash. Phones keep the centered mobile layout.
  Widget _buildDesktopSplash(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = isDark ? const Color(0xFF3DDC84) : const Color(0xFF1E9A62);
    final titleColor = isDark ? AppTheme.white : const Color(0xFF161A18);
    final muted = isDark ? const Color(0xFF9AA59E) : const Color(0xFF6A756F);
    final ring = isDark
        ? AppTheme.white.withValues(alpha: 0.10)
        : const Color(0xFFD5DED8);
    const loading = 'Loading your workspace...';

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF07110D)
          : const Color(0xFFF4F7F5),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.08, -0.12),
            radius: 1.15,
            colors: isDark
                ? const [
                    Color(0xFF173528),
                    Color(0xFF0C1A14),
                    Color(0xFF07110D),
                  ]
                : const [
                    Color(0xFFF7FBF8),
                    Color(0xFFF3F6F4),
                    Color(0xFFE7EEEA),
                  ],
            stops: const [0.0, 0.46, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _bgRingController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _CompactSplashRingsPainter(
                    color: ring,
                    progress: _bgRingController.value,
                  ),
                );
              },
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 24, 36, 28),
                child: Column(
                  children: [
                    const Spacer(),
                    FadeTransition(
                      opacity: _logoFade,
                      child: SlideTransition(
                        position: _nameSlide,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _DesktopBrandLockup(
                              title: _appTitle,
                              tagline: _localizations.backboneOfBusiness,
                              titleColor: titleColor,
                              muted: muted,
                              accent: accent,
                              line: _lineProgress,
                              taglineFade: _taglineFade,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    FadeTransition(
                      opacity: _footerFade,
                      child: _showUnlockButton
                          ? Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: _buildUnlockButton(accent),
                              ),
                            )
                          : Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.6,
                                    color: muted,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    loading,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: muted,
                                    ),
                                  ),
                                ),
                                Text(
                                  _localizations.version,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // —— Mobile / narrow splash (existing centered layout) ——

  Widget _buildMobileSplash(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final titleColor = isDark ? AppTheme.white : AppTheme.headerDarkEnd;
    final muted = isDark ? AppTheme.paletteFF8E9892 : AppTheme.paletteFF5E6B64;
    final themeColor = AppColors.action(context);
    final tagline = _localizations.backboneOfBusiness;

    return Scaffold(
      backgroundColor: isDark
          ? AppTheme.paletteFF070908
          : AppTheme.darkTextPrimary,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.22),
            radius: isDark ? 0.95 : 1.05,
            colors: isDark
                ? const [
                    AppTheme.paletteFF1A4034,
                    AppTheme.paletteFF0E1C17,
                    AppTheme.paletteFF070908,
                  ]
                : const [
                    AppTheme.paletteFFD7F6E8,
                    AppTheme.paletteFFEEF6F2,
                    AppTheme.darkTextPrimary,
                  ],
            stops: const [0.0, 0.42, 1],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _logoFade,
                    child: ScaleTransition(
                      scale: _logoScale,
                      child: Center(
                        child: AppLogoMark(
                          isDark: isDark,
                          rings: _ringController,
                          pulse: _pulseScale,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  FadeTransition(
                    opacity: _nameFade,
                    child: SlideTransition(
                      position: _nameSlide,
                      child: SizedBox(
                        width: double.infinity,
                        child: Text(
                          _appTitle,
                          textAlign: TextAlign.center,
                          style: AppTextStyle(
                            color: titleColor,
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Poppins',
                            letterSpacing: -0.4,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedBuilder(
                    animation: _lineProgress,
                    builder: (context, _) {
                      return Center(
                        child: Container(
                          width: 42 * _lineProgress.value,
                          height: 3,
                          decoration: BoxDecoration(
                            color: themeColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: SizedBox(
                      width: double.infinity,
                      child: _buildSplashTagline(tagline),
                    ),
                  ),
                  const Spacer(flex: 2),
                  FadeTransition(
                    opacity: _footerFade,
                    child: Center(
                      child: _showUnlockButton
                          ? _buildUnlockButton(themeColor)
                          : _buildMobileProgress(isDark, muted, themeColor),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: _footerFade,
                    child: SlideTransition(
                      position: _footerSlide,
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: isDark
                                      ? AppTheme.darkOutline
                                      : AppTheme.paletteFFD3DDD7,
                                ),
                              ),
                              child: Text(
                                'PREMIUM BUSINESS SOLUTIONS',
                                textAlign: TextAlign.center,
                                style: AppTextStyle(
                                  color: muted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Poppins',
                                  letterSpacing: 1.3,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Version 1.0.0',
                              textAlign: TextAlign.center,
                              style: AppTextStyle(
                                color: muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileProgress(bool isDark, Color muted, Color themeColor) {
    return AnimatedBuilder(
      animation: _progressController,
      builder: (context, _) {
        final value = _progressController.value.clamp(0.0, 1.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 200,
              child: _SplashProgressBar(
                value: value < 0.08 ? 0.08 : value,
                trackColor: isDark
                    ? AppTheme.paletteFF2A3330
                    : AppTheme.paletteFFD7E0DB,
                fillColor: themeColor,
                height: 4,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _stepLabels[_activeStep.clamp(0, _stepLabels.length - 1)],
              textAlign: TextAlign.center,
              style: AppTextStyle(
                color: muted,
                fontSize: 13,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildUnlockButton(Color themeColor) {
    final unlocking = _isUnlocking;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: Material(
              color: themeColor,
              borderRadius: BorderRadius.circular(26),
              child: InkWell(
                onTap: unlocking ? null : _showUnlockBiometric,
                borderRadius: BorderRadius.circular(26),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (unlocking) ...[
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppTheme.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _localizations.loadingData,
                        style: const AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ] else ...[
                      const Icon(
                        Icons.fingerprint,
                        color: AppTheme.white,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _localizations.unlockNow,
                        style: const AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (!unlocking)
            TextButton(
              onPressed: _signInWithPasswordInstead,
              child: Text(
                _localizations.signIn,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  color: themeColor,
                ),
              ),
            )
          else
            const SizedBox(height: 48),
        ],
      ),
    );
  }
}

class _SplashProgressBar extends StatelessWidget {
  final double value;
  final Color trackColor;
  final Color fillColor;
  final double height;

  const _SplashProgressBar({
    required this.value,
    required this.trackColor,
    required this.fillColor,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillWidth = constraints.maxWidth * clamped;
        return ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: SizedBox(
            height: height,
            width: constraints.maxWidth,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: trackColor)),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: fillWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          fillColor,
                          Color.lerp(fillColor, AppTheme.greenAccent, 0.35)!,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DesktopBrandLockup extends StatelessWidget {
  final String title;
  final String tagline;
  final Color titleColor;
  final Color muted;
  final Color accent;
  final Animation<double> line;
  final Animation<double> taglineFade;

  const _DesktopBrandLockup({
    required this.title,
    required this.tagline,
    required this.titleColor,
    required this.muted,
    required this.accent,
    required this.line,
    required this.taglineFade,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.28),
                blurRadius: 22,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/images/app_logo.png',
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
        ),
        const SizedBox(width: 22),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 48,
                fontWeight: FontWeight.w800,
                color: titleColor,
                letterSpacing: -0.8,
                height: 1,
              ),
            ),
            const SizedBox(height: 8),
            FadeTransition(
              opacity: taglineFade,
              child: _buildSplashTagline(
                tagline,
                textAlign: TextAlign.start,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 14),
            AnimatedBuilder(
              animation: line,
              builder: (context, _) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 220 * line.value,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _CompactSplashRingsPainter extends CustomPainter {
  final Color color;
  final double progress;

  const _CompactSplashRingsPainter({
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.52, size.height * 0.46);
    final base = math.min(size.width, size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final t = (progress + (i / 3)) % 1.0;
      final fade = math.sin(t * math.pi);
      paint.color = color.withValues(alpha: color.a * fade);
      canvas.drawCircle(center, base * (0.16 + (t * 0.74)), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CompactSplashRingsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}

// Same slogan treatment as the login screen (TwinklingSlogan, Poppins italic).
Widget _buildSplashTagline(
  String text, {
  TextAlign textAlign = TextAlign.center,
  double fontSize = 14,
}) {
  return TwinklingSlogan(
    text: text,
    textAlign: textAlign,
    style: AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.italic,
    ),
  );
}
