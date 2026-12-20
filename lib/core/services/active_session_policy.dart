// Pure two-device session rules (no Flutter / Firebase).
// Check-at-login only: never remotely force-signout another device via a listener.

enum ActiveSessionDecision {
  /// Slot free, or same deviceId — may claim / refresh.
  allowClaim,

  /// Two other devices already hold slots — this login must choose one to replace.
  blockedOtherDevice,
}

class ActiveSessionSnapshot {
  final String deviceId;
  final String deviceName;
  final String platform;
  final DateTime? loggedInAt;

  const ActiveSessionSnapshot({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    this.loggedInAt,
  });

  bool get hasDeviceId => deviceId.trim().isNotEmpty;
}

abstract final class ActiveSessionPolicy {
  /// Same account may stay signed in on this many devices at once.
  static const int maxConcurrentDevices = 2;

  /// Occupied slots from a `users/{uid}/session/active` map.
  ///
  /// New docs store a `devices` list. Legacy single-session docs
  /// (`deviceId` at the top level) count as one occupied slot.
  static List<ActiveSessionSnapshot> occupiedFromMap(
    Map<String, dynamic>? data,
  ) {
    if (data == null) return const [];

    final parsed = <ActiveSessionSnapshot>[];
    final seen = <String>{};

    void add(ActiveSessionSnapshot? snap) {
      if (snap == null || !snap.hasDeviceId) return;
      final id = snap.deviceId.trim();
      if (seen.contains(id)) return;
      seen.add(id);
      parsed.add(
        ActiveSessionSnapshot(
          deviceId: id,
          deviceName: snap.deviceName,
          platform: snap.platform,
          loggedInAt: snap.loggedInAt,
        ),
      );
    }

    final rawDevices = data['devices'];
    if (rawDevices is List) {
      for (final item in rawDevices) {
        if (item is Map<String, dynamic>) {
          add(snapshotFromMap(item));
        } else if (item is Map) {
          add(snapshotFromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    if (parsed.isEmpty) {
      add(snapshotFromMap(data));
    }
    return parsed;
  }

  static ActiveSessionSnapshot? snapshotFromMap(Map<String, dynamic>? data) {
    if (data == null) return null;
    final deviceId = (data['deviceId'] as String?)?.trim() ?? '';
    if (deviceId.isEmpty) return null;
    DateTime? loggedInAt;
    final raw = data['loggedInAt'];
    if (raw is DateTime) {
      loggedInAt = raw;
    }
    return ActiveSessionSnapshot(
      deviceId: deviceId,
      deviceName: (data['deviceName'] as String?)?.trim() ?? '',
      platform: (data['platform'] as String?)?.trim() ?? '',
      loggedInAt: loggedInAt,
    );
  }

  static List<ActiveSessionSnapshot> othersExcept({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
  }) {
    final local = localDeviceId.trim();
    return occupied
        .where((s) => s.hasDeviceId && s.deviceId.trim() != local)
        .toList(growable: false);
  }

  static bool containsDevice({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
  }) {
    final local = localDeviceId.trim();
    if (local.isEmpty) return false;
    return occupied.any((s) => s.deviceId.trim() == local);
  }

  /// Decide whether [localDeviceId] may become (or stay) an active session.
  ///
  /// [existing] is kept for single-slot call sites; [occupied] is the 2-device
  /// list. When both are omitted the account has no session.
  static ActiveSessionDecision decide({
    required String localDeviceId,
    ActiveSessionSnapshot? existing,
    List<ActiveSessionSnapshot>? occupied,
  }) {
    final slots = occupied ??
        (existing != null && existing.hasDeviceId
            ? <ActiveSessionSnapshot>[existing]
            : const <ActiveSessionSnapshot>[]);
    return decideSlots(localDeviceId: localDeviceId, occupied: slots);
  }

  static ActiveSessionDecision decideSlots({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
  }) {
    final local = localDeviceId.trim();
    final slots = occupied.where((s) => s.hasDeviceId).toList(growable: false);
    if (local.isEmpty) {
      // Identity missing — treat as blocked to avoid stomping another device.
      if (slots.isNotEmpty) {
        return ActiveSessionDecision.blockedOtherDevice;
      }
      return ActiveSessionDecision.allowClaim;
    }
    if (containsDevice(localDeviceId: local, occupied: slots)) {
      return ActiveSessionDecision.allowClaim;
    }
    final others = othersExcept(localDeviceId: local, occupied: slots);
    if (others.length < maxConcurrentDevices) {
      return ActiveSessionDecision.allowClaim;
    }
    return ActiveSessionDecision.blockedOtherDevice;
  }

  /// Replace is allowed only when [replaceDeviceId] names an occupied other slot.
  static bool canReplaceDevice({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
    required String? replaceDeviceId,
  }) {
    final chosen = replaceDeviceId?.trim() ?? '';
    if (chosen.isEmpty) return false;
    final local = localDeviceId.trim();
    if (local.isNotEmpty && chosen == local) return false;
    return occupied.any((s) => s.hasDeviceId && s.deviceId.trim() == chosen);
  }

  /// Next occupied list after this device claims. `null` means the claim is blocked.
  static List<ActiveSessionSnapshot>? slotsAfterClaim({
    required ActiveSessionSnapshot local,
    required List<ActiveSessionSnapshot> occupied,
    String? replaceDeviceId,
  }) {
    final localId = local.deviceId.trim();
    final slots = occupied.where((s) => s.hasDeviceId).toList();
    final decision = decideSlots(localDeviceId: localId, occupied: slots);

    if (decision == ActiveSessionDecision.allowClaim) {
      if (localId.isEmpty) {
        return slots;
      }
      final next = slots.where((s) => s.deviceId.trim() != localId).toList();
      next.add(
        ActiveSessionSnapshot(
          deviceId: localId,
          deviceName: local.deviceName,
          platform: local.platform,
          loggedInAt: local.loggedInAt,
        ),
      );
      if (next.length > maxConcurrentDevices) {
        return null;
      }
      return next;
    }

    if (!canReplaceDevice(
      localDeviceId: localId,
      occupied: slots,
      replaceDeviceId: replaceDeviceId,
    )) {
      return null;
    }
    final chosen = replaceDeviceId!.trim();
    final next = slots.where((s) => s.deviceId.trim() != chosen).toList();
    if (localId.isNotEmpty) {
      next.removeWhere((s) => s.deviceId.trim() == localId);
      next.add(
        ActiveSessionSnapshot(
          deviceId: localId,
          deviceName: local.deviceName,
          platform: local.platform,
          loggedInAt: local.loggedInAt,
        ),
      );
    }
    if (next.length > maxConcurrentDevices) {
      return null;
    }
    return next;
  }

  /// Logout removes only this device's slot.
  static List<ActiveSessionSnapshot> slotsAfterLogout({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
  }) {
    final local = localDeviceId.trim();
    if (local.isEmpty) {
      return occupied.where((s) => s.hasDeviceId).toList(growable: false);
    }
    return occupied
        .where((s) => s.hasDeviceId && s.deviceId.trim() != local)
        .toList(growable: false);
  }

  /// Logout may clear this device's remote slot only when it still belongs to us.
  static bool shouldClearOnLogout({
    required String localDeviceId,
    ActiveSessionSnapshot? existing,
    List<ActiveSessionSnapshot>? occupied,
  }) {
    final local = localDeviceId.trim();
    if (local.isEmpty) return false;
    if (occupied != null) {
      return containsDevice(localDeviceId: local, occupied: occupied);
    }
    if (existing == null || !existing.hasDeviceId) return false;
    return existing.deviceId.trim() == local;
  }

  /// Previously claimed device is kicked when other slots remain and ours is gone.
  static bool isKickedFromSession({
    required String localDeviceId,
    required List<ActiveSessionSnapshot> occupied,
    required bool previouslyClaimedHere,
  }) {
    if (!previouslyClaimedHere) return false;
    if (occupied.isEmpty) return false;
    return !containsDevice(localDeviceId: localDeviceId, occupied: occupied);
  }

  /// Concrete timestamp for a `devices[]` slot.
  ///
  /// Firestore rejects FieldValue transforms such as `serverTimestamp()`
  /// inside arrays, so each slot must store a real time. The session doc's
  /// top-level `loggedInAt` can still use a server timestamp.
  static DateTime slotLoggedInAt({
    required bool refresh,
    DateTime? existing,
    DateTime? now,
  }) {
    if (refresh || existing == null) return now ?? DateTime.now();
    return existing;
  }

  /// Readable fallback when Firestore has no deviceName.
  static String displayDeviceName(ActiveSessionSnapshot? existing) {
    final name = existing?.deviceName.trim() ?? '';
    if (name.isNotEmpty) return name;
    final platform = existing?.platform.trim() ?? '';
    if (platform.isNotEmpty) return platform;
    return 'another device';
  }
}
