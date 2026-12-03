import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/active_session_policy.dart';
import 'package:c_billing/core/services/device_identity_service.dart';

void main() {
  group('ActiveSessionPolicy.decide', () {
    test('allows when no existing session', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: 'device-a',
          existing: null,
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('allows when existing session has empty deviceId', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: 'device-a',
          existing: const ActiveSessionSnapshot(
            deviceId: '  ',
            deviceName: 'Old',
            platform: 'android',
          ),
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('allows same deviceId (refresh / reinstall-safe id)', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: 'device-a',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'Android device',
            platform: 'android',
          ),
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('blocks a different deviceId', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: 'device-b',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'Mac',
            platform: 'macos',
          ),
        ),
        ActiveSessionDecision.blockedOtherDevice,
      );
    });

    test('blocks when local deviceId is empty but another session exists', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: '',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'iPhone / iPad',
            platform: 'ios',
          ),
        ),
        ActiveSessionDecision.blockedOtherDevice,
      );
    });
  });

  group('ActiveSessionPolicy.shouldClearOnLogout', () {
    test('clears only when deviceIds match', () {
      expect(
        ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: 'device-a',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'Android device',
            platform: 'android',
          ),
        ),
        isTrue,
      );
      expect(
        ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: 'device-b',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'Android device',
            platform: 'android',
          ),
        ),
        isFalse,
      );
    });

    test('does not clear when no session', () {
      expect(
        ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: 'device-a',
          existing: null,
        ),
        isFalse,
      );
    });
  });

  group('ActiveSessionPolicy.displayDeviceName', () {
    test('prefers deviceName then platform then fallback', () {
      expect(
        ActiveSessionPolicy.displayDeviceName(
          const ActiveSessionSnapshot(
            deviceId: 'x',
            deviceName: 'Mac',
            platform: 'macos',
          ),
        ),
        'Mac',
      );
      expect(
        ActiveSessionPolicy.displayDeviceName(
          const ActiveSessionSnapshot(
            deviceId: 'x',
            deviceName: '',
            platform: 'windows',
          ),
        ),
        'windows',
      );
      expect(
        ActiveSessionPolicy.displayDeviceName(null),
        'another device',
      );
    });
  });

  group('DeviceDisplayName.fromParts', () {
    test('builds Android brand + model', () {
      expect(
        DeviceDisplayName.fromParts(
          platform: 'android',
          brand: 'samsung',
          model: 'SM-A525F',
        ),
        'samsung SM-A525F',
      );
    });

    test('avoids duplicating brand in model', () {
      expect(
        DeviceDisplayName.fromParts(
          platform: 'android',
          brand: 'Xiaomi',
          model: 'Xiaomi 2201117TG',
        ),
        'Xiaomi 2201117TG',
      );
    });

    test('uses iOS device name when present', () {
      expect(
        DeviceDisplayName.fromParts(
          platform: 'ios',
          name: "Rahul's iPhone",
          model: 'iPhone15,2',
        ),
        "Rahul's iPhone",
      );
    });

    test('falls back to generic labels', () {
      expect(
        DeviceDisplayName.fromParts(platform: 'android'),
        'Android device',
      );
      expect(
        DeviceDisplayName.fromParts(platform: 'web'),
        'Web browser',
      );
    });
  });
}
