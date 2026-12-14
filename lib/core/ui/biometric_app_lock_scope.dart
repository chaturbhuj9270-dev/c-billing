import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/biometric_service.dart';
import '../services/language_service.dart';
import '../theme/app_theme.dart';

/// Re-locks the app when it resumes from paused/hidden if biometric lock is on.
///
/// Fail-closed: when lock is enabled and auth fails or cannot run, the overlay
/// stays until a successful unlock.
class BiometricAppLockScope extends StatefulWidget {
  final Widget child;

  const BiometricAppLockScope({super.key, required this.child});

  @override
  State<BiometricAppLockScope> createState() => _BiometricAppLockScopeState();
}

class _BiometricAppLockScopeState extends State<BiometricAppLockScope>
    with WidgetsBindingObserver {
  bool _locked = false;
  bool _prompting = false;
  bool _leftForeground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftForeground = true;
      return;
    }
    if (state == AppLifecycleState.resumed && _leftForeground) {
      _leftForeground = false;
      _maybeLockOnResume();
    }
  }

  Future<void> _maybeLockOnResume() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    bool enabled;
    try {
      enabled = await BiometricService.instance.isBiometricLockEnabled(
        userId: uid,
      );
    } catch (e) {
      debugPrint('[BiometricAppLock] lock read failed — fail closed: $e');
      enabled = true;
    }
    if (!enabled || !mounted) return;

    setState(() => _locked = true);
    await _promptUnlock();
  }

  Future<void> _promptUnlock() async {
    if (_prompting || !_locked || !mounted) return;
    _prompting = true;
    try {
      final ok = await BiometricService.instance.authenticate(
        reason: AppLocalizations(LanguageService.instance.currentLanguage)
            .unlockWithBiometric,
        stickyAuth: true,
      );
      if (!mounted) return;
      if (ok) {
        setState(() => _locked = false);
      }
    } catch (e) {
      debugPrint('[BiometricAppLock] unlock failed: $e');
    } finally {
      _prompting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: Material(
              color: Colors.black.withValues(alpha: 0.72),
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fingerprint,
                            size: 56,
                            color: AppColors.accent(context),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations(
                              LanguageService.instance.currentLanguage,
                            ).biometricLock,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.primaryText(context),
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppLocalizations(
                              LanguageService.instance.currentLanguage,
                            ).unlockWithBiometric,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.secondaryText(context),
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _promptUnlock,
                              child: Text(
                                AppLocalizations(
                                  LanguageService.instance.currentLanguage,
                                ).unlockNow,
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
      ],
    );
  }
}
