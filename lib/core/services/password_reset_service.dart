import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'credentials_manager.dart';

/// How the user continues after asking for a reset.
enum PasswordResetStep { enterCode, openLink }

enum PasswordResetError { email, code, password, tooMany, network, unknown }

class PasswordResetException implements Exception {
  const PasswordResetException(this.error);
  final PasswordResetError error;
}

/// Forgot password, without being signed in.
///
/// Asks the server for a 6-digit email code. Where that is not possible (the
/// server cannot send email, or Windows and Linux, which have no Cloud
/// Functions) Firebase sends its own reset link instead.
class PasswordResetService {
  const PasswordResetService();

  static const _limit = Duration(seconds: 25);

  Future<PasswordResetStep> request(String email, String language) async {
    try {
      await callServer('requestPasswordReset', {
        'email': email,
        'language': language,
      });
      return PasswordResetStep.enterCode;
    } on TimeoutException {
      // The code may still arrive, so do not send a link as well.
      throw const PasswordResetException(PasswordResetError.network);
    } catch (e) {
      if (_reason(e) == 'email') {
        throw const PasswordResetException(PasswordResetError.email);
      }
      debugPrint('[PasswordReset] No email code, using the link: $e');
    }
    await _sendPlainLink(email, language);
    return PasswordResetStep.openLink;
  }

  /// Emails a reset link in the C-Billing design. Firebase sends its own plain
  /// email where the server cannot.
  Future<void> sendLink(String email, String language) async {
    try {
      await callServer('requestPasswordReset', {
        'email': email,
        'language': language,
        'link': true,
      });
      return;
    } on TimeoutException {
      // The email may still arrive, so do not send a second one.
      throw const PasswordResetException(PasswordResetError.network);
    } catch (e) {
      if (_reason(e) == 'email') {
        throw const PasswordResetException(PasswordResetError.email);
      }
      debugPrint('[PasswordReset] Server sent no link, using Firebase: $e');
    }
    await _sendPlainLink(email, language);
  }

  Future<void> _sendPlainLink(String email, String language) async {
    try {
      await sendFirebaseLink(
        email,
        const {'Hindi': 'hi', 'Marathi': 'mr'}[language] ?? 'en',
      ).timeout(_limit);
    } on TimeoutException {
      throw const PasswordResetException(PasswordResetError.network);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          return; // Never tell whether an account exists.
        case 'invalid-email':
          throw const PasswordResetException(PasswordResetError.email);
        case 'too-many-requests':
          throw const PasswordResetException(PasswordResetError.tooMany);
        case 'network-request-failed':
          throw const PasswordResetException(PasswordResetError.network);
      }
      debugPrint('[PasswordReset] Link failed: ${e.code}');
      throw const PasswordResetException(PasswordResetError.unknown);
    }
  }

  Future<void> confirm({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await callServer('confirmPasswordReset', {
        'email': email,
        'otp': code,
        'newPassword': newPassword,
      });
    } on TimeoutException {
      throw const PasswordResetException(PasswordResetError.network);
    } catch (e) {
      debugPrint('[PasswordReset] Confirm failed: $e');
      throw PasswordResetException(switch (_reason(e)) {
        'code' => PasswordResetError.code,
        'password' => PasswordResetError.password,
        'email' => PasswordResetError.email,
        _ =>
          e is FirebaseFunctionsException && e.code == 'unavailable'
              ? PasswordResetError.network
              : PasswordResetError.unknown,
      });
    }
    await updateRemembered(email, newPassword);
  }

  static String? _reason(Object e) {
    final details = e is FirebaseFunctionsException ? e.details : null;
    return details is Map ? details['reason'] as String? : null;
  }

  @protected
  Future<void> callServer(String name, Map<String, dynamic> data) =>
      FirebaseFunctions.instanceFor(
        region: 'asia-south1',
      ).httpsCallable(name).call<dynamic>(data).timeout(_limit);

  @protected
  Future<void> sendFirebaseLink(String email, String languageCode) async {
    try {
      await FirebaseAuth.instance.setLanguageCode(languageCode);
    } catch (_) {
      // Only the language of the email.
    }
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }

  /// "Remember me" on this device must not keep the old password.
  @protected
  Future<void> updateRemembered(String email, String password) async {
    try {
      final saved = await CredentialsManager().getEmail();
      if (saved?.trim().toLowerCase() == email.toLowerCase()) {
        await CredentialsManager().updateStoredPassword(password);
      }
    } catch (e) {
      debugPrint('[PasswordReset] Remembered login not updated: $e');
    }
  }
}
