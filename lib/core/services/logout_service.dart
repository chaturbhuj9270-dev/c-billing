import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'active_session_service.dart';
import 'local_user_data_guard.dart';
import 'session_manager.dart';
import 'credentials_manager.dart';
import 'subscription_service.dart';
import 'sync_bootstrap.dart';

// Centralized logout service to ensure all local data is cleared when a user logs out or session expires
class LogoutService {
  static final LogoutService _instance = LogoutService._internal();

  factory LogoutService() => _instance;

  LogoutService._internal();

  static LogoutService get instance => _instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Perform complete logout - clears all local data and signs out
  Future<void> logout(BuildContext context) async {
    debugPrint('[LogoutService] Starting logout process...');

    try {
      // 1. End session timer
      SessionManager().endSession();
      debugPrint('[LogoutService] Session ended');

      // 2. Clear this device's remote session slot while Auth is still valid
      var sessionReleased = true;
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        sessionReleased =
            await ActiveSessionService.instance.clearIfOwned(uid);
      }

      // 3. Clear access / tenant context
      AccessControlService.instance.clear();
      await SubscriptionService().clearAccessCache();

      // 4. Clear stored credentials
      await CredentialsManager().clearCredentials();
      debugPrint('[LogoutService] Credentials cleared');

      // 5. Best-effort sync flush so pending local writes reach Firestore
      // before the wipe (timed; never blocks logout forever).
      await SyncBootstrap.flushPendingBeforeLogout();

      // 6. Clear ALL local database data - THIS IS CRITICAL FOR SECURITY
      await LocalUserDataGuard.clearAllUserData();
      await LocalUserDataGuard.clearBinding();
      debugPrint('[LogoutService] Local data cleared');

      // 7. Clear in-memory sync cursors so next login does a full pull
      SyncBootstrap.resetOnLogout();

      // 8. Sign out from Firebase
      await _auth.signOut();
      debugPrint('[LogoutService] Firebase sign out complete');

      // 9. Navigate to login screen
      if (context.mounted) {
        if (!sessionReleased) {
          final localizations =
              AppLocalizations(LanguageService.instance.currentLanguage);
          GlassyToast.show(
            context,
            localizations.logoutSessionReleaseFailed,
            isError: true,
          );
        }
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
      }

      debugPrint('[LogoutService] Logout complete');
    } catch (e) {
      debugPrint('[LogoutService] Error during logout: $e');
      // Even if there's an error, still sign out and navigate
      try {
        await _auth.signOut();
      } catch (_) {}
      
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
      }
    }
  }

  // Called when session expires - clears data and signs out
  Future<void> onSessionExpired(BuildContext context) async {
    debugPrint('[LogoutService] Session expired - clearing data');
    
    try {
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        await ActiveSessionService.instance.clearIfOwned(uid);
      }
      AccessControlService.instance.clear();
      await SubscriptionService().clearAccessCache();
      await SyncBootstrap.flushPendingBeforeLogout();
      await LocalUserDataGuard.clearAllUserData();
      await LocalUserDataGuard.clearBinding();
      SyncBootstrap.resetOnLogout();

      await _auth.signOut();

      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
      }
    } catch (e) {
      debugPrint('[LogoutService] Error during session expiry: $e');
      try {
        await SyncBootstrap.flushPendingBeforeLogout();
        await LocalUserDataGuard.clearAllUserData();
        await LocalUserDataGuard.clearBinding();
        SyncBootstrap.resetOnLogout();
        await _auth.signOut();
      } catch (_) {}

      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
      }
    }
  }

  // Clear data only (without signing out) - useful for data refresh
  Future<void> clearLocalDataOnly() async {
    await LocalUserDataGuard.clearAllUserData();
  }
}
