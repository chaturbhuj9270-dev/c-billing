import 'dart:ui';

import 'package:c_billing/common_widgets/glass_bevel_frame.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/active_session_service.dart';
import '../theme/app_theme.dart';
import 'glassy_toast.dart';

/// Shared UI for the single-device login gate.
///
/// Default: block and ask user to logout on the other device.
/// Escape hatch: user can explicitly sign out the other session (e.g. after
/// uninstall) via [claimReplacingOtherDevice] — no background remote kick.
abstract final class ActiveSessionPrompts {
  /// Handle a failed session gate.
  ///
  /// Returns `true` when the user chose to replace the other device's session
  /// and login may continue. Returns `false` when login was cancelled (Firebase
  /// signed out).
  static Future<bool> handleGateFailure({
    required BuildContext context,
    required AppLocalizations localizations,
    required ActiveSessionGateResult gate,
    required String uid,
  }) async {
    if (!context.mounted) return false;

    if (gate.status == ActiveSessionGateStatus.blockedOtherDevice) {
      final name = gate.otherDeviceName?.trim().isNotEmpty == true
          ? gate.otherDeviceName!.trim()
          : 'another device';
      final replaced = await showBlockedDialog(
        context: context,
        localizations: localizations,
        deviceName: name,
        uid: uid,
      );
      if (replaced) return true;
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      return false;
    }

    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    if (!context.mounted) return false;
    GlassyToast.show(
      context,
      localizations.unableToVerifyDeviceSession,
      isError: true,
    );
    return false;
  }

  /// Legacy name kept for call sites; prefers [handleGateFailure].
  static Future<void> abortLogin({
    required BuildContext context,
    required AppLocalizations localizations,
    required ActiveSessionGateResult gate,
  }) async {
    await handleGateFailure(
      context: context,
      localizations: localizations,
      gate: gate,
      uid: FirebaseAuth.instance.currentUser?.uid ?? '',
    );
  }

  /// Returns `true` if the user replaced the other device session.
  static Future<bool> showBlockedDialog({
    required BuildContext context,
    required AppLocalizations localizations,
    required String deviceName,
    required String uid,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: AppTheme.black.withValues(alpha: 0.45),
      builder: (dialogContext) => _GlassySessionBlockedDialog(
        localizations: localizations,
        deviceName: deviceName,
        uid: uid,
      ),
    );
    return result == true;
  }
}

/// Frosted glass warning card — same chrome as [GlassyToast] / bottom tabs.
class _GlassySessionBlockedDialog extends StatefulWidget {
  final AppLocalizations localizations;
  final String deviceName;
  final String uid;

  const _GlassySessionBlockedDialog({
    required this.localizations,
    required this.deviceName,
    required this.uid,
  });

  @override
  State<_GlassySessionBlockedDialog> createState() =>
      _GlassySessionBlockedDialogState();
}

class _GlassySessionBlockedDialogState
    extends State<_GlassySessionBlockedDialog> {
  static const double _radius = 22;
  bool _claiming = false;

  Future<void> _claimAndContinue() async {
    if (_claiming) return;
    final uid = widget.uid.trim();
    if (uid.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _claiming = true);
    final ok =
        await ActiveSessionService.instance.claimReplacingOtherDevice(uid);
    if (!mounted) return;
    if (!ok) {
      setState(() => _claiming = false);
      GlassyToast.show(
        context,
        widget.localizations.unableToVerifyDeviceSession,
        isError: true,
      );
      Navigator.of(context).pop(false);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = GlassyToastStyle.warningAccent;
    final action = AppColors.action(context);
    final textColor = isDark ? AppTheme.darkTextPrimary : AppTheme.black87;
    final mutedColor =
        isDark ? AppTheme.darkTextMuted : AppTheme.black.withValues(alpha: 0.58);
    final screenW = MediaQuery.sizeOf(context).width;
    final cardW = (screenW - 40).clamp(280.0, 400.0);

    return Dialog(
      backgroundColor: AppTheme.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Material(
        color: AppTheme.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.36 : 0.22),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: AppTheme.black.withValues(alpha: isDark ? 0.45 : 0.14),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_radius),
            child: BackdropFilter(
              filter: ImageFilter.compose(
                outer: const ColorFilter.matrix(<double>[
                  1.25, -0.12, -0.12, 0, 0, //
                  -0.12, 1.25, -0.12, 0, 0, //
                  -0.12, -0.12, 1.25, 0, 0, //
                  0, 0, 0, 1, 0,
                ]),
                inner: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              ),
              child: CustomPaint(
                foregroundPainter: GlassBevelBorderPainter(
                  isDark: isDark,
                  themeColor: accent,
                  radius: _radius,
                  strokeWidth: 1.35,
                ),
                child: SizedBox(
                  width: cardW,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(
                                  AppTheme.white,
                                  accent,
                                  isDark ? 0.22 : 0.12,
                                )!
                                    .withValues(alpha: isDark ? 0.32 : 0.62),
                                accent.withValues(
                                  alpha: isDark ? 0.20 : 0.22,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 48,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppTheme.white.withValues(
                                    alpha: isDark ? 0.30 : 0.78,
                                  ),
                                  AppTheme.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: accent.withValues(
                                      alpha: isDark ? 0.28 : 0.18,
                                    ),
                                    border: Border.all(
                                      color: AppTheme.white.withValues(
                                        alpha: isDark ? 0.22 : 0.55,
                                      ),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.28),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: Image.asset(
                                      'assets/images/app_logo.png',
                                      width: 44,
                                      height: 44,
                                      fit: BoxFit.cover,
                                      gaplessPlayback: true,
                                      errorBuilder: (context, error, stackTrace) =>
                                          Icon(
                                        Icons.devices_other_rounded,
                                        color: accent,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.localizations
                                            .alreadyLoggedInTitle,
                                        style: TextStyle(
                                          fontFamily: 'Literata',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          height: 1.25,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        widget.localizations
                                            .alreadyLoggedInOnDevice(
                                          widget.deviceName,
                                        ),
                                        style: TextStyle(
                                          fontFamily: 'Literata',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                          height: 1.4,
                                          color: mutedColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            // Primary: sign out other device
                            _GlassDialogButton(
                              label: widget.localizations
                                  .signOutOtherDeviceAndContinue,
                              filled: true,
                              accent: action,
                              isDark: isDark,
                              busy: _claiming,
                              onPressed: _claiming ? null : _claimAndContinue,
                            ),
                            const SizedBox(height: 10),
                            // Secondary: close
                            _GlassDialogButton(
                              label: widget.localizations.close,
                              filled: false,
                              accent: action,
                              isDark: isDark,
                              busy: false,
                              onPressed: _claiming
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                            ),
                          ],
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
    );
  }
}

class _GlassDialogButton extends StatelessWidget {
  final String label;
  final bool filled;
  final Color accent;
  final bool isDark;
  final bool busy;
  final VoidCallback? onPressed;

  const _GlassDialogButton({
    required this.label,
    required this.filled,
    required this.accent,
    required this.isDark,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final radius = 14.0;
    final enabled = onPressed != null;
    final child = busy
        ? SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: filled ? AppTheme.white : accent,
            ),
          )
        : Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.25,
              color: filled
                  ? AppTheme.white
                  : (enabled
                      ? accent
                      : accent.withValues(alpha: 0.45)),
            ),
          );

    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          foregroundPainter: GlassBevelBorderPainter(
            isDark: isDark,
            themeColor: accent,
            radius: radius,
            strokeWidth: filled ? 1.15 : 1.0,
          ),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: filled
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.lerp(accent, AppTheme.white, 0.18)!,
                        accent,
                        Color.lerp(accent, AppTheme.black, 0.12)!,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppTheme.white.withValues(
                          alpha: isDark ? 0.14 : 0.55,
                        ),
                        accent.withValues(alpha: isDark ? 0.10 : 0.08),
                      ],
                    ),
              boxShadow: filled
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
