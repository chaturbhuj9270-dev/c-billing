import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Activates Firebase App Check after [Firebase.initializeApp].
///
/// Console setup (required for enforcement):
/// 1. Firebase Console → App Check → register Android (Play Integrity) + iOS
///    (DeviceCheck / App Attest).
/// 2. Enable enforcement for Auth, Firestore, Functions, Storage when ready.
/// 3. Restrict the browser/Android/iOS API keys in Google Cloud Console to this
///    app's package name + SHA-1 / bundle id (see docs/SECURITY_HARDENING.md).
///
/// Debug builds use the debug provider; copy the debug token from logcat into
/// App Check → Manage debug tokens so local/dev still works.
abstract final class AppCheckService {
  static bool _activated = false;

  static Future<void> activate() async {
    if (_activated) return;
    // Desktop / web: skip until a provider is registered for those apps.
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      debugPrint('[AppCheck] skipped on ${defaultTargetPlatform.name}');
      _activated = true;
      return;
    }

    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
        appleProvider:
            kDebugMode ? AppleProvider.debug : AppleProvider.appAttest,
      );
      _activated = true;
      debugPrint(
        '[AppCheck] activated (${kDebugMode ? "debug" : "production"} provider)',
      );
    } catch (e) {
      // Never block app start — rules + Auth remain the primary boundary.
      debugPrint('[AppCheck] activate failed: $e');
    }
  }
}
