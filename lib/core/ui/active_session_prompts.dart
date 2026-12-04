import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/active_session_service.dart';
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
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(localizations.alreadyLoggedInTitle),
        content: Text(localizations.alreadyLoggedInOnDevice(deviceName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(localizations.close),
          ),
          TextButton(
            onPressed: () async {
              if (uid.trim().isEmpty) {
                Navigator.of(dialogContext).pop(false);
                return;
              }
              final ok = await ActiveSessionService.instance
                  .claimReplacingOtherDevice(uid);
              if (!dialogContext.mounted) return;
              if (!ok) {
                GlassyToast.show(
                  dialogContext,
                  localizations.unableToVerifyDeviceSession,
                  isError: true,
                );
                Navigator.of(dialogContext).pop(false);
                return;
              }
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(localizations.signOutOtherDeviceAndContinue),
          ),
        ],
      ),
    );
    return result == true;
  }
}
