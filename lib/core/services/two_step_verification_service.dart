import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'login_verified_policy.dart';

// Email OTP two-step verification for login (flag on users/{uid}).
class TwoStepVerificationService {
  TwoStepVerificationService._();
  static final TwoStepVerificationService instance =
      TwoStepVerificationService._();

  /// Hidden from the settings for now; set to true to offer it again. People
  /// who already use it still see it, so that they can turn it off.
  static const bool offered = false;

  static const String _functionsRegion = 'asia-south1';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(
    region: _functionsRegion,
  );

  /// In-session flag set after a successful [verifyLoginOtp] so gateLogin can
  /// proceed before the loginVerified serverTimestamp is readable.
  DateTime? _justVerifiedAt;
  String? _justVerifiedUid;

  String? get _uid => _auth.currentUser?.uid;

  Future<bool> isEnabledForCurrentUser() async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      final snap = await _firestore.collection('users').doc(uid).get();
      return snap.data()?['twoStepVerificationEnabled'] == true;
    } catch (e) {
      debugPrint('[TwoStep] isEnabled failed: $e');
      return false;
    }
  }

  Future<bool> isEnabledForUid(String uid) async =>
      await readEnabled(uid) ?? false;

  /// Like [isEnabledForUid], but null when the server gave no answer.
  Future<bool?> readEnabled(String uid) async {
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 3));
      return snap.data()?['twoStepVerificationEnabled'] == true;
    } catch (e) {
      debugPrint('[TwoStep] readEnabled failed: $e');
      return null;
    }
  }

  /// Last flag this device read from the server, or null if it has none.
  Future<bool?> lastKnownEnabled(String uid) async {
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.cache))
          .timeout(const Duration(seconds: 1));
      if (!snap.exists) return null;
      return snap.data()?['twoStepVerificationEnabled'] == true;
    } catch (_) {
      return null;
    }
  }

  // Sends OTP email. Pass [force] when enabling 2FA from settings.
  Future<String> sendLoginOtp({bool force = false}) async {
    final callable = _functions.httpsCallable('sendLoginOtp');
    final result = await callable
        .call(<String, dynamic>{'force': force})
        .timeout(const Duration(seconds: 15));
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    return (data['email'] as String?) ??
        (_auth.currentUser?.email ?? '');
  }

  Future<void> verifyLoginOtp(String otp) async {
    final callable = _functions.httpsCallable('verifyLoginOtp');
    await callable.call(<String, dynamic>{'otp': otp.trim()});
    final uid = _uid;
    if (uid != null) {
      _justVerifiedUid = uid;
      _justVerifiedAt = DateTime.now();
    }
  }

  /// True when OTP was verified in this process within [LoginVerifiedPolicy.validity]
  /// or when users/{uid}/security/loginVerified is recent on the server.
  Future<bool> hasRecentLoginVerified(String uid) async {
    if (uid.trim().isEmpty) return false;
    if (_justVerifiedUid == uid &&
        LoginVerifiedPolicy.isRecent(_justVerifiedAt)) {
      return true;
    }
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .collection('security')
          .doc('loginVerified')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
      if (!snap.exists) return false;
      final raw = snap.data()?['verifiedAt'];
      DateTime? at;
      if (raw is Timestamp) {
        at = raw.toDate();
      }
      return LoginVerifiedPolicy.isRecent(at);
    } catch (e) {
      debugPrint('[TwoStep] hasRecentLoginVerified failed: $e');
      // Fail closed unless this process just verified.
      return _justVerifiedUid == uid &&
          LoginVerifiedPolicy.isRecent(_justVerifiedAt);
    }
  }

  void clearInSessionVerified() {
    _justVerifiedAt = null;
    _justVerifiedUid = null;
  }

  Future<void> setEnabled({required bool enabled, String? otp}) async {
    final callable = _functions.httpsCallable('setTwoStepVerification');
    await callable.call(<String, dynamic>{
      'enabled': enabled,
      if (otp != null) 'otp': otp.trim(),
    });
  }

  String messageFromFunctionsError(Object e) {
    if (e is FirebaseFunctionsException) {
      return e.message?.trim().isNotEmpty == true
          ? e.message!
          : e.code;
    }
    return e.toString();
  }
}
