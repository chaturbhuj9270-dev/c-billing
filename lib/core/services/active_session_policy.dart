// Pure single-device session rules (no Flutter / Firebase).
// Check-at-login only: never remotely force-signout another device.

enum ActiveSessionDecision {
  /// No session, or same deviceId — may claim / refresh.
  allowClaim,

  /// Another device holds the active session — block this login.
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
  /// Decide whether [localDeviceId] may become (or stay) the active session.
  static ActiveSessionDecision decide({
    required String localDeviceId,
    ActiveSessionSnapshot? existing,
  }) {
    final local = localDeviceId.trim();
    if (local.isEmpty) {
      // Identity missing — treat as blocked to avoid stomping another device.
      if (existing != null && existing.hasDeviceId) {
        return ActiveSessionDecision.blockedOtherDevice;
      }
      return ActiveSessionDecision.allowClaim;
    }
    if (existing == null || !existing.hasDeviceId) {
      return ActiveSessionDecision.allowClaim;
    }
    if (existing.deviceId.trim() == local) {
      return ActiveSessionDecision.allowClaim;
    }
    return ActiveSessionDecision.blockedOtherDevice;
  }

  /// Logout may clear the remote session only when it still belongs to us.
  static bool shouldClearOnLogout({
    required String localDeviceId,
    ActiveSessionSnapshot? existing,
  }) {
    if (existing == null || !existing.hasDeviceId) return false;
    final local = localDeviceId.trim();
    if (local.isEmpty) return false;
    return existing.deviceId.trim() == local;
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
