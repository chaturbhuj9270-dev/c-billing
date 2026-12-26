import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'active_session_policy.dart';
import 'device_identity_service.dart';
import 'two_step_verification_service.dart';

/// Outcome of the two-device login gate (check-at-login, no remote kick listener).
enum ActiveSessionGateStatus {
  allowed,
  blockedOtherDevice,
  verificationFailed,
  sessionRevoked,
}

class ActiveSessionGateResult {
  final ActiveSessionGateStatus status;
  final String? otherDeviceName;
  final List<ActiveSessionSnapshot> otherDevices;

  const ActiveSessionGateResult._(
    this.status, {
    this.otherDeviceName,
    this.otherDevices = const [],
  });

  const ActiveSessionGateResult.allowed()
      : this._(ActiveSessionGateStatus.allowed);

  const ActiveSessionGateResult.blocked(
    String deviceName, {
    List<ActiveSessionSnapshot> devices = const [],
  }) : this._(
          ActiveSessionGateStatus.blockedOtherDevice,
          otherDeviceName: deviceName,
          otherDevices: devices,
        );

  const ActiveSessionGateResult.verificationFailed()
      : this._(ActiveSessionGateStatus.verificationFailed);

  const ActiveSessionGateResult.sessionRevoked()
      : this._(ActiveSessionGateStatus.sessionRevoked);

  bool get isAllowed => status == ActiveSessionGateStatus.allowed;
}

/// Registers / clears `users/{uid}/session/active` for two-device login.
///
/// Session is per Firebase Auth uid (owner or employee account).
/// Doc shape (backward compatible):
/// ```
/// {
///   deviceId, deviceName, platform, loggedInAt,  // legacy mirror of first slot
///   devices: [ { deviceId, deviceName, platform, loggedInAt }, ... ]  // max 2
/// }
/// ```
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
  ///
  /// Sign-in passes what it already asked for: [slots] from [readSlots], and
  /// [twoStepOff] when the server just said that two-step is off. With
  /// [onLateRefusal] a free slot is claimed after the gate has opened; it is
  /// called when another device took that slot in the meantime.
  Future<ActiveSessionGateResult> gateLogin({
    required String uid,
    bool claimIfAllowed = true,
    Future<List<ActiveSessionSnapshot>>? slots,
    bool twoStepOff = false,
    void Function()? onLateRefusal,
  }) async {
    final identity = await DeviceIdentityService.instance.getIdentity();

    // Read the slots while the two-step check runs: they do not depend on each
    // other, and nothing is claimed until both have answered.
    final occupiedRead = slots ?? _readServerOccupied(uid);
    if (claimIfAllowed) {
      // The error is still handled where the read is awaited below.
      occupiedRead.ignore();
      final mfaOk = twoStepOff || await _mfaAllowsClaim(uid);
      if (!mfaOk) {
        return const ActiveSessionGateResult.verificationFailed();
      }
    }

    List<ActiveSessionSnapshot> occupied;
    try {
      occupied = await occupiedRead;
    } catch (e) {
      debugPrint('[ActiveSession] server read failed: $e');
      // Offline / flaky network: allow only if this device previously claimed.
      if (await _locallyClaimedUid() == uid) {
        if (claimIfAllowed) {
          try {
            await _claimSessionTransactional(
              uid: uid,
              identity: identity,
              replaceDeviceId: null,
            );
          } catch (writeErr) {
            debugPrint('[ActiveSession] offline refresh write: $writeErr');
          }
        }
        return const ActiveSessionGateResult.allowed();
      }
      return const ActiveSessionGateResult.verificationFailed();
    }

    final previouslyClaimed = await _locallyClaimedUid() == uid;
    if (ActiveSessionPolicy.isKickedFromSession(
      localDeviceId: identity.deviceId,
      occupied: occupied,
      previouslyClaimedHere: previouslyClaimed,
    )) {
      await _clearLocalClaimIfUid(uid);
      return const ActiveSessionGateResult.sessionRevoked();
    }

    final decision = ActiveSessionPolicy.decideSlots(
      localDeviceId: identity.deviceId,
      occupied: occupied,
    );
    if (decision == ActiveSessionDecision.blockedOtherDevice) {
      return _blockedResult(identity.deviceId, occupied);
    }

    if (claimIfAllowed &&
        ActiveSessionPolicy.containsDevice(
          localDeviceId: identity.deviceId,
          occupied: occupied,
        )) {
      // This device already holds its slot, so nobody can take it and a failed
      // refresh never blocks. Only the sign-in time is updated; do not wait.
      unawaited(_refreshOwnSlot(uid, identity));
      return const ActiveSessionGateResult.allowed();
    }

    if (claimIfAllowed && onLateRefusal != null) {
      _pendingClaim = _claimFreeSlot(uid, identity, onLateRefusal);
      return const ActiveSessionGateResult.allowed();
    }

    if (claimIfAllowed) {
      try {
        await _claimSessionTransactional(
          uid: uid,
          identity: identity,
          replaceDeviceId: null,
        );
        await _setLocallyClaimedUid(uid);
      } catch (e) {
        debugPrint('[ActiveSession] claim write failed: $e');
        // Same device already allowed by policy; don't block navigation solely
        // on a transient write — next successful login/splash will refresh.
        if (ActiveSessionPolicy.containsDevice(
          localDeviceId: identity.deviceId,
          occupied: occupied,
        )) {
          return const ActiveSessionGateResult.allowed();
        }
        // Another device may have claimed in the race — treat as blocked.
        if (e.toString().contains('blockedOtherDevice')) {
          try {
            final again = await _readServerOccupied(uid);
            return _blockedResult(identity.deviceId, again);
          } catch (_) {}
        }
        return const ActiveSessionGateResult.verificationFailed();
      }
    }
    return const ActiveSessionGateResult.allowed();
  }

  /// Occupied slots from the server, for [gateLogin].
  Future<List<ActiveSessionSnapshot>> readSlots(String uid) =>
      _readServerOccupied(uid)..ignore();

  /// Sign-out waits for it, so the slot is not taken again afterwards.
  Future<void>? _pendingClaim;

  /// Without an answer the app stays open: signing out offline would lose new
  /// bills. The next start or sign-in goes through the gate again.
  Future<void> _claimFreeSlot(
    String uid,
    DeviceIdentity identity,
    void Function() onRefused,
  ) async {
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        await _claimSessionTransactional(
          uid: uid,
          identity: identity,
          replaceDeviceId: null,
        );
        await _setLocallyClaimedUid(uid);
        return;
      } catch (e) {
        debugPrint('[ActiveSession] claim $attempt after opening failed: $e');
        if (e.toString().contains('blockedOtherDevice')) {
          // Not awaited: the sign-out it starts waits for this claim.
          onRefused();
          return;
        }
      }
    }
  }

  Future<void> _refreshOwnSlot(String uid, DeviceIdentity identity) async {
    try {
      await _claimSessionTransactional(
        uid: uid,
        identity: identity,
        replaceDeviceId: null,
        onlyIfHeld: true,
      );
      await _setLocallyClaimedUid(uid);
    } catch (e) {
      debugPrint('[ActiveSession] slot refresh failed: $e');
    }
  }

  /// True when this device was allowed for [uid] before and not signed out.
  Future<bool> wasClaimedHere(String uid) async =>
      await _locallyClaimedUid() == uid;

  /// One-shot server read used on splash/resume. True when this device was
  /// previously claimed here and is no longer in the occupied slots.
  Future<bool> isCurrentDeviceRevoked(String uid) async {
    if (uid.trim().isEmpty) return false;
    if (await _locallyClaimedUid() != uid) return false;
    final identity = await DeviceIdentityService.instance.getIdentity();
    try {
      final occupied = await _readServerOccupied(uid);
      return ActiveSessionPolicy.isKickedFromSession(
        localDeviceId: identity.deviceId,
        occupied: occupied,
        previouslyClaimedHere: true,
      );
    } catch (e) {
      debugPrint('[ActiveSession] revoke check failed: $e');
      return false;
    }
  }

  /// Explicit user action: replace one chosen device's session with this one.
  ///
  /// Used when two other devices are already signed in (or a listed phone was
  /// uninstalled / lost). [replaceDeviceId] is required when both slots are
  /// taken by other devices. Does not listen for remote kick.
  Future<bool> claimReplacingOtherDevice(
    String uid, {
    String? replaceDeviceId,
  }) async {
    if (uid.trim().isEmpty) return false;
    final identity = await DeviceIdentityService.instance.getIdentity();
    try {
      // MFA is enforced on the subsequent gateLogin(claimIfAllowed: true)
      // after OTP — this path only wins the device slot.
      await _claimSessionTransactional(
        uid: uid,
        identity: identity,
        replaceDeviceId: replaceDeviceId,
      );
      await _setLocallyClaimedUid(uid);
      debugPrint('[ActiveSession] replaced other device session for $uid');
      return true;
    } catch (e) {
      debugPrint('[ActiveSession] claimReplacingOtherDevice failed: $e');
      return false;
    }
  }

  /// Clear remote slot only when it still matches this device.
  ///
  /// Returns `true` when this device's slot is free (deleted, absent, or not
  /// owned by us). Returns `false` when this device still owns a slot that
  /// could not be cleared (usually offline) — caller should warn the user.
  Future<bool> clearIfOwned(String uid) async {
    if (uid.trim().isEmpty) return true;
    await _pendingClaim?.timeout(const Duration(seconds: 5), onTimeout: () {});
    _pendingClaim = null;
    final identity = await DeviceIdentityService.instance.getIdentity();
    try {
      await _db.runTransaction((tx) async {
        final ref = _sessionRef(uid);
        final snap = await tx.get(ref);
        final occupied = _occupiedFromDoc(snap);
        if (!ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: identity.deviceId,
          occupied: occupied,
        )) {
          debugPrint('[ActiveSession] skip clear — session not owned by device');
          return;
        }
        final remaining = ActiveSessionPolicy.slotsAfterLogout(
          localDeviceId: identity.deviceId,
          occupied: occupied,
        );
        if (remaining.isEmpty) {
          tx.delete(ref);
        } else {
          tx.set(ref, _sessionPayload(remaining, localDeviceId: null));
        }
      });
      debugPrint('[ActiveSession] cleared this device slot for $uid');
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

  ActiveSessionGateResult _blockedResult(
    String localDeviceId,
    List<ActiveSessionSnapshot> occupied,
  ) {
    final others = ActiveSessionPolicy.othersExcept(
      localDeviceId: localDeviceId,
      occupied: occupied,
    );
    final name = others.isEmpty
        ? 'another device'
        : ActiveSessionPolicy.displayDeviceName(others.first);
    return ActiveSessionGateResult.blocked(name, devices: others);
  }

  /// Atomic read-modify-write so two devices cannot both succeed a claim.
  Future<void> _claimSessionTransactional({
    required String uid,
    required DeviceIdentity identity,
    required String? replaceDeviceId,
    bool onlyIfHeld = false,
  }) async {
    await _db.runTransaction((tx) async {
      final ref = _sessionRef(uid);
      final snap = await tx.get(ref);
      final occupied = _occupiedFromDoc(snap);
      // Signed out meanwhile: a refresh must not take the slot back.
      if (onlyIfHeld &&
          !ActiveSessionPolicy.containsDevice(
            localDeviceId: identity.deviceId,
            occupied: occupied,
          )) {
        throw StateError('slot no longer held');
      }
      final local = ActiveSessionSnapshot(
        deviceId: identity.deviceId,
        deviceName: identity.deviceName,
        platform: identity.platform,
      );
      var effectiveReplace = replaceDeviceId?.trim();
      if ((effectiveReplace == null || effectiveReplace.isEmpty) &&
          ActiveSessionPolicy.decideSlots(
                localDeviceId: identity.deviceId,
                occupied: occupied,
              ) ==
              ActiveSessionDecision.blockedOtherDevice) {
        // Caller asked to replace but did not choose — refuse.
        throw StateError('blockedOtherDevice');
      }
      final next = ActiveSessionPolicy.slotsAfterClaim(
        local: local,
        occupied: occupied,
        replaceDeviceId: effectiveReplace,
      );
      if (next == null) {
        throw StateError('blockedOtherDevice');
      }
      tx.set(ref, _sessionPayload(next, localDeviceId: identity.deviceId));
    });
  }

  Map<String, dynamic> _sessionPayload(
    List<ActiveSessionSnapshot> slots, {
    required String? localDeviceId,
  }) {
    final local = localDeviceId?.trim() ?? '';
    final devices = <Map<String, dynamic>>[];
    for (final slot in slots) {
      final isLocal = local.isNotEmpty && slot.deviceId.trim() == local;
      devices.add({
        'deviceId': slot.deviceId,
        'deviceName': slot.deviceName,
        'platform': slot.platform,
        // devices[] cannot hold FieldValue.serverTimestamp() — Firestore
        // rejects transforms inside arrays and login then fails closed.
        'loggedInAt': Timestamp.fromDate(
          ActiveSessionPolicy.slotLoggedInAt(
            refresh: isLocal || slot.loggedInAt == null,
            existing: slot.loggedInAt,
          ),
        ),
      });
    }
    ActiveSessionSnapshot? mirror;
    if (slots.isNotEmpty) {
      mirror = slots.first;
      if (local.isNotEmpty) {
        for (final slot in slots) {
          if (slot.deviceId.trim() == local) {
            mirror = slot;
            break;
          }
        }
      }
    }
    return {
      'devices': devices,
      'deviceId': mirror?.deviceId ?? '',
      'deviceName': mirror?.deviceName ?? '',
      'platform': mirror?.platform ?? '',
      'loggedInAt': FieldValue.serverTimestamp(),
    };
  }

  Future<List<ActiveSessionSnapshot>> _readServerOccupied(String uid) async {
    final snap = await _sessionRef(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 10));
    return _occupiedFromDoc(snap);
  }

  List<ActiveSessionSnapshot> _occupiedFromDoc(
    DocumentSnapshot<Map<String, dynamic>> snap,
  ) {
    if (!snap.exists) return const [];
    final data = snap.data();
    if (data == null) return const [];
    return _occupiedFromFirestoreMap(data);
  }

  /// Converts Firestore timestamps then delegates to the pure policy parser.
  List<ActiveSessionSnapshot> _occupiedFromFirestoreMap(
    Map<String, dynamic> data,
  ) {
    Map<String, dynamic> normalize(Map<String, dynamic> raw) {
      final copy = Map<String, dynamic>.from(raw);
      final ts = copy['loggedInAt'];
      if (ts is Timestamp) {
        copy['loggedInAt'] = ts.toDate();
      }
      return copy;
    }

    final devices = data['devices'];
    if (devices is List) {
      final normalized = <Map<String, dynamic>>[];
      for (final item in devices) {
        if (item is Map<String, dynamic>) {
          normalized.add(normalize(item));
        } else if (item is Map) {
          normalized.add(normalize(Map<String, dynamic>.from(item)));
        }
      }
      return ActiveSessionPolicy.occupiedFromMap({
        ...normalize(data),
        'devices': normalized,
      });
    }
    return ActiveSessionPolicy.occupiedFromMap(normalize(data));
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
