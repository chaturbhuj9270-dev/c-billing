import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

enum PhoneLoginError { wrong, useEmail, tooMany, network }

class PhoneLoginException implements Exception {
  const PhoneLoginException(this.error);
  final PhoneLoginError error;
}

/// Sign in with a contact number.
///
/// Firebase signs in by email. The server checks the password against the
/// accounts with this number and answers with the email, which the login page
/// then signs in with as usual.
class PhoneLoginService {
  const PhoneLoginService();

  /// The 10 digits when [input] is an Indian mobile number, else null.
  static String? normalize(String input) => RegExp(r'^(?:\+?91|0)?([6-9]\d{9})$')
      .firstMatch(input.replaceAll(RegExp(r'[\s\-().]'), ''))
      ?.group(1);

  Future<String> emailFor(String phone, String password) async {
    try {
      final email = await callServer({'phone': phone, 'password': password});
      if (email != null && email.isNotEmpty) return email;
    } on TimeoutException {
      throw const PhoneLoginException(PhoneLoginError.network);
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[PhoneLogin] ${e.code}');
      final details = e.details;
      final reason = details is Map ? details['reason'] : null;
      throw PhoneLoginException(switch (reason) {
        'wrong' => PhoneLoginError.wrong,
        'too-many' => PhoneLoginError.tooMany,
        _ when e.code == 'unavailable' => PhoneLoginError.network,
        _ => PhoneLoginError.useEmail,
      });
    } catch (e) {
      // Windows and Linux have no Cloud Functions.
      debugPrint('[PhoneLogin] Not available: ${e.runtimeType}');
    }
    throw const PhoneLoginException(PhoneLoginError.useEmail);
  }

  @protected
  Future<String?> callServer(Map<String, dynamic> data) async {
    final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
        .httpsCallable('resolvePhoneLogin')
        .call<dynamic>(data)
        .timeout(const Duration(seconds: 20));
    return (result.data as Map?)?['email'] as String?;
  }
}
