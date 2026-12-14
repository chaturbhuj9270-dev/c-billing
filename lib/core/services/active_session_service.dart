import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'active_session_policy.dart';
import 'device_identity_service.dart';
import 'two_step_verification_service.dart';

/// Outcome of the single-device login gate (check-at-login, no remote kick).
enum ActiveSessionGateStatus {
  allowed,
  blockedOtherDevice,
  verificationFailed,
}

class ActiveSessionGateResult {
  final ActiveSessionGateStatus status;
  final String? otherDeviceName;

  const ActiveSessionGateResult._(this.status, {this.otherDeviceName});

  const ActiveSessionGateResult.allowed()
      : this._(ActiveSessionGateStatus.allowed);

  const ActiveSessionGateResult.blocked(String deviceName)
      : this._(
          ActiveSessionGateStatus.blockedOtherDevice,
          otherDeviceName: deviceName,
        );

  const ActiveSessionGateResult.verificationFailed()
      : this._(ActiveSessionGateStatus.verificationFailed);

  bool get isAllowed => status == ActiveSessionGateStatus.allowed;
}

/// Registers / clears `users/{uid}/session/active` for single-device login.
///
/// Session is per Firebase Auth uid (owner or employee account).
class ActiveSessionService {
  ActiveSessionService._();
  static final ActiveSessionService instance = ActiveSessionService._();

  static const String _claimedUidKey = 'active_session_claimed_uid';

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _sessionRef(String uid) =>
      _db.collection('users').doc(uid).collection('session').doc('active');

  /// Check existing session; optionally claim/refresh when allowed.
  ///
  /// [claimIfAllowed] false = conflict check only (e.g. before OTP), no write.
  /// When claiming, if two-step is enabled, requires a recent loginVerified
  /// stamp (or in-session OTP success) before writing session/active.
  Future<ActiveSessionGateResult> gateLogin({
    required String uid,
    bool claimIfAllowed = true,
  }) async {
    final identity = await DeviceIdentityService.instance.getIdentity();

    if (claimIfAllowed) {
      final mfaOk = await _mfaAllowsClaim(uid);
      if (!mfaOk) {
        return const ActiveSessionGateResult.verificationFailed();
      }
    }

    ActiveSessionSnapshot? existing;
    try {
      existing = await _readServerSession(uid);
    } catch (e) {
      debugPrint('[ActiveSession] server read failed: $e');
      // Offline / flaky network: allow only if this device previously claimed.
      if (await _locallyClaimedUid() == uid) {
        if (claimIfAllowed) {
          try {
            await _claimSessionTransactional(
              uid: uid,
              identity: identity,
              replaceOtherDevice: false,
            );
          } catch (writeErr) {
            debugPrint('[ActiveSession] offline refresh write: $writeErr');
          }
        }
        return const ActiveSessionGateResult.allowed();
      }
      return const ActiveSessionGateResult.verificationFailed();
    }

    final decision = ActiveSessionPolicy.decide(
      localDeviceId: identity.deviceId,
      existing: existing,
    );
    if (decision == ActiveSessionDecision.blockedOtherDevice) {
      return ActiveSessionGateResult.blocked(
        ActiveSessionPolicy.displayDeviceName(existing),
      );
    }

    if (claimIfAllowed) {
      try {
        await _claimSessionTransactional(
          uid: uid,
          identity: identity,
          replaceOtherDevice: false,
        );
        await _setLocallyClaimedUid(uid);
      } catch (e) {
        debugPrint('[ActiveSession] claim write failed: $e');
        // Same device already allowed by policy; don't block navigation solely
        // on a transient write — next successful login/splash will refresh.
        if (existing != null &&
            existing.deviceId.trim() == identity.deviceId.trim()) {
          return const ActiveSessionGateResult.allowed();
        }
        // Another device may have claimed in the race — treat as blocked.
        if (e.toString().contains('blockedOtherDevice')) {
          try {
            final again = await _readServerSession(uid);
            return ActiveSessionGateResult.blocked(
              ActiveSessionPolicy.displayDeviceName(again),
            );
          } catch (_) {}
        }
        return const ActiveSessionGateResult.verificationFailed();
      }
    }
    return const ActiveSessionGateResult.allowed();
  }

  /// Explicit user action: replace any other device's session with this one.
  ///
  /// Used when the previous phone was uninstalled / lost and cannot logout.
  /// Does not listen for remote kick — only overwrites `session/active`.
  Future<bool> claimReplacingOtherDevice(String uid) async {
    if (uid.trim().isEmpty) return false;
    final identity = await DeviceIdentityService.instance.getIdentity();
    try {
      // MFA is enforced on the subsequent gateLogin(claimIfAllowed: true)
      // after OTP — this path only wins the device slot.
      await _claimSessionTransactional(
        uid: uid,
        identity: identity,
        replaceOtherDevice: true,
      );
      await _setLocallyClaimedUid(uid);
      debugPrint('[ActiveSession] replaced other device session for $uid');
      return true;
    } catch (e) {
      debugPrint('[ActiveSession] claimReplacingOtherDevice failed: $e');
      return false;
    }
  }

  /// Clear remote session only when it still matches this device.
  ///
  /// Returns `true` when the remote slot is free (deleted, absent, or not
  /// owned by us). Returns `false` when this device still owns a session that
  /// could not be deleted (usually offline) — caller should warn the user.
  Future<bool> clearIfOwned(String uid) async {
    if (uid.trim().isEmpty) return true;
    final identity = await DeviceIdentityService.instance.getIdentity();
    try {
      final existing = await _readSessionAnySource(uid);
      if (!ActiveSessionPolicy.shouldClearOnLogout(
        localDeviceId: identity.deviceId,
        existing: existing,
      )) {
        debugPrint('[ActiveSession] skip clear — session not owned by device');
        await _clearLocalClaimIfUid(uid);
        return true;
      }
      await _sessionRef(uid).delete();
      debugPrint('[ActiveSession] cleared session for $uid');
      await _clearLocalClaimIfUid(uid);
      return true;
    } catch (e) {
      debugPrint('[ActiveSession] clear failed: $e');
      // Best-effort: still drop local claim so splash won't soft-allow wrongly.
      await _clearLocalClaimIfUid(uid);
      return false;
    }
  }

  Future<bool> _mfaAllowsClaim(String uid) async {
    final twoStepOn =
        await TwoStepVerificationService.instance.isEnabledForUid(uid);
    if (!twoStepOn) return true;
    return TwoStepVerificationService.instance.hasRecentLoginVerified(uid);
  }

  /// Atomic read-modify-write so two devices cannot both succeed a claim.
  Future<void> _claimSessionTransactional({
    required String uid,
    required DeviceIdentity identity,
    required bool replaceOtherDevice,
  }) async {
    await _db.runTransaction((tx) async {
      final ref = _sessionRef(uid);
      final snap = await tx.get(ref);
      final existing = _fromDoc(snap);
      if (!replaceOtherDevice) {
        final decision = ActiveSessionPolicy.decide(
          localDeviceId: identity.deviceId,
          existing: existing,
        );
        if (decision == ActiveSessionDecision.blockedOtherDevice) {
          throw StateError('blockedOtherDevice');
        }
      }
      tx.set(ref, {
        'deviceId': identity.deviceId,
        'deviceName': identity.deviceName,
        'platform': identity.platform,
        'loggedInAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<ActiveSessionSnapshot?> _readServerSession(String uid) async {
    final snap = await _sessionRef(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    return _fromDoc(snap);
  }

  Future<ActiveSessionSnapshot?> _readSessionAnySource(String uid) async {
    final snap = await _sessionRef(uid).get().timeout(
      const Duration(seconds: 8),
    );
    return _fromDoc(snap);
  }

  ActiveSessionSnapshot? _fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snap,
  ) {
    if (!snap.exists) return null;
    final data = snap.data();
    if (data == null) return null;
    final deviceId = (data['deviceId'] as String?)?.trim() ?? '';
    if (deviceId.isEmpty) return null;
    DateTime? loggedInAt;
    final raw = data['loggedInAt'];
    if (raw is Timestamp) {
      loggedInAt = raw.toDate();
    }
    return ActiveSessionSnapshot(
      deviceId: deviceId,
      deviceName: (data['deviceName'] as String?)?.trim() ?? '',
      platform: (data['platform'] as String?)?.trim() ?? '',
      loggedInAt: loggedInAt,
    );
  }

  Future<String?> _locallyClaimedUid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_claimedUidKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _setLocallyClaimedUid(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_claimedUidKey, uid);
    } catch (e) {
      debugPrint('[ActiveSession] local claim write failed: $e');
    }
  }

  Future<void> _clearLocalClaimIfUid(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_claimedUidKey) == uid) {
        await prefs.remove(_claimedUidKey);
      }
    } catch (_) {}
  }
}
