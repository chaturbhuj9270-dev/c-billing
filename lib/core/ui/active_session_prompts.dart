import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../services/active_session_service.dart';
import 'glassy_toast.dart';

/// Shared UI for the single-device login gate (no force-takeover).
abstract final class ActiveSessionPrompts {
  /// Sign out the half-open Firebase session and show the blocking reason.
  static Future<void> abortLogin({
    required BuildContext context,
    required AppLocalizations localizations,
    required ActiveSessionGateResult gate,
  }) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    if (!context.mounted) return;

    if (gate.status == ActiveSessionGateStatus.blockedOtherDevice) {
      final name = gate.otherDeviceName?.trim().isNotEmpty == true
          ? gate.otherDeviceName!.trim()
          : 'another device';
      await showBlockedDialog(
        context: context,
        localizations: localizations,
        deviceName: name,
      );
      return;
    }

    GlassyToast.show(
      context,
      localizations.unableToVerifyDeviceSession,
      isError: true,
    );
  }

  static Future<void> showBlockedDialog({
    required BuildContext context,
    required AppLocalizations localizations,
    required String deviceName,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(localizations.alreadyLoggedInTitle),
        content: Text(localizations.alreadyLoggedInOnDevice(deviceName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(localizations.close),
          ),
        ],
      ),
    );
  }
}
