import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Stable local device id + human-readable name for the two-device login gate.
class DeviceIdentity {
  final String deviceId;
  final String deviceName;
  final String platform;

  const DeviceIdentity({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
  });
}

/// Pure helpers for building a readable device label (unit-testable).
abstract final class DeviceDisplayName {
  static String fromParts({
    required String platform,
    String? model,
    String? brand,
    String? name,
    String? computerName,
  }) {
    final cleanedModel = _clean(model);
    final cleanedBrand = _clean(brand);
    final cleanedName = _clean(name);
    final cleanedComputer = _clean(computerName);

    switch (platform) {
      case 'android':
        if (cleanedBrand != null &&
            cleanedModel != null &&
            !cleanedModel.toLowerCase().startsWith(cleanedBrand.toLowerCase())) {
          return '$cleanedBrand $cleanedModel';
        }
        return cleanedModel ?? cleanedBrand ?? 'Android device';
      case 'ios':
        return cleanedName ?? cleanedModel ?? 'iPhone / iPad';
      case 'macos':
        return cleanedComputer ?? cleanedName ?? cleanedModel ?? 'Mac';
      case 'windows':
        return cleanedComputer ?? cleanedName ?? 'Windows PC';
      case 'linux':
        return cleanedName ?? cleanedModel ?? 'Linux PC';
      case 'web':
        return cleanedName ?? 'Web browser';
      default:
        return cleanedModel ?? cleanedName ?? platform;
    }
  }

  static String? _clean(String? value) {
    final t = value?.trim() ?? '';
    if (t.isEmpty) return null;
    // Ignore generic placeholders from some emulators / stubs.
    final lower = t.toLowerCase();
    if (lower == 'unknown' || lower == 'null') return null;
    return t;
  }
}

class DeviceIdentityService {
  DeviceIdentityService._();
  static final DeviceIdentityService instance = DeviceIdentityService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    mOptions: MacOsOptions(
      accessibility: KeychainAccessibility.unlocked,
      useDataProtectionKeyChain: false,
    ),
    webOptions: WebOptions(
      dbName: 'c_billing_secure',
      publicKey: 'c_billing_device_identity',
    ),
  );

  static const String _deviceIdKey = 'active_session_device_id';

  DeviceIdentity? _cached;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  Future<DeviceIdentity> getIdentity() async {
    if (_cached != null) return _cached!;
    final id = await _ensureDeviceId();
    final platform = _platformLabel();
    final name = await _readableName(platform);
    _cached = DeviceIdentity(
      deviceId: id,
      deviceName: name,
      platform: platform,
    );
    return _cached!;
  }

  Future<String> _ensureDeviceId() async {
    try {
      final existing = await _storage.read(key: _deviceIdKey);
      if (existing != null && existing.trim().isNotEmpty) {
        return existing.trim();
      }
    } catch (e) {
      debugPrint('[DeviceIdentity] read failed: $e');
    }
    final created = const Uuid().v4();
    try {
      await _storage.write(key: _deviceIdKey, value: created);
    } catch (e) {
      debugPrint('[DeviceIdentity] write failed: $e');
    }
    return created;
  }

  static String _platformLabel() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.fuchsia:
        return 'fuchsia';
    }
  }

  Future<String> _readableName(String platform) async {
    try {
      if (kIsWeb) {
        final info = await _deviceInfo.webBrowserInfo;
        final browser = info.browserName.name;
        return DeviceDisplayName.fromParts(
          platform: 'web',
          name: browser == 'unknown' ? null : browser,
        );
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await _deviceInfo.androidInfo;
          return DeviceDisplayName.fromParts(
            platform: 'android',
            brand: info.brand,
            model: info.model,
          );
        case TargetPlatform.iOS:
          final info = await _deviceInfo.iosInfo;
          return DeviceDisplayName.fromParts(
            platform: 'ios',
            name: info.name,
            model: info.utsname.machine,
          );
        case TargetPlatform.macOS:
          final info = await _deviceInfo.macOsInfo;
          return DeviceDisplayName.fromParts(
            platform: 'macos',
            computerName: info.computerName,
            model: info.model,
          );
        case TargetPlatform.windows:
          final info = await _deviceInfo.windowsInfo;
          return DeviceDisplayName.fromParts(
            platform: 'windows',
            computerName: info.computerName,
          );
        case TargetPlatform.linux:
          final info = await _deviceInfo.linuxInfo;
          return DeviceDisplayName.fromParts(
            platform: 'linux',
            name: info.prettyName,
            model: info.name,
          );
        case TargetPlatform.fuchsia:
          return DeviceDisplayName.fromParts(platform: platform);
      }
    } catch (e) {
      debugPrint('[DeviceIdentity] device info failed: $e');
      return DeviceDisplayName.fromParts(platform: platform);
    }
  }
}
