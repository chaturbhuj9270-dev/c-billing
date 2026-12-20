import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/active_session_policy.dart';
import 'package:c_billing/core/services/device_identity_service.dart';

ActiveSessionSnapshot _snap(String id, {String name = 'Phone'}) {
  return ActiveSessionSnapshot(
    deviceId: id,
    deviceName: name,
    platform: 'android',
  );
}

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

    test('allows a second different deviceId', () {
      expect(
        ActiveSessionPolicy.decide(
          localDeviceId: 'device-b',
          existing: const ActiveSessionSnapshot(
            deviceId: 'device-a',
            deviceName: 'Mac',
            platform: 'macos',
          ),
        ),
        ActiveSessionDecision.allowClaim,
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

  group('ActiveSessionPolicy two-device slots', () {
    test('0 devices allow', () {
      expect(
        ActiveSessionPolicy.decideSlots(
          localDeviceId: 'device-a',
          occupied: const [],
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('1 device allows a second', () {
      expect(
        ActiveSessionPolicy.decideSlots(
          localDeviceId: 'device-b',
          occupied: [_snap('device-a')],
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('same device refresh is allowed even when two slots are full', () {
      expect(
        ActiveSessionPolicy.decideSlots(
          localDeviceId: 'device-a',
          occupied: [_snap('device-a'), _snap('device-b')],
        ),
        ActiveSessionDecision.allowClaim,
      );
    });

    test('2 other devices block a third', () {
      expect(
        ActiveSessionPolicy.decideSlots(
          localDeviceId: 'device-c',
          occupied: [_snap('device-a'), _snap('device-b')],
        ),
        ActiveSessionDecision.blockedOtherDevice,
      );
    });

    test('cannot replace without choosing a deviceId', () {
      expect(
        ActiveSessionPolicy.canReplaceDevice(
          localDeviceId: 'device-c',
          occupied: [_snap('device-a'), _snap('device-b')],
          replaceDeviceId: null,
        ),
        isFalse,
      );
      expect(
        ActiveSessionPolicy.slotsAfterClaim(
          local: _snap('device-c'),
          occupied: [_snap('device-a'), _snap('device-b')],
        ),
        isNull,
      );
    });

    test('2 other devices require a chosen deviceId to replace', () {
      final next = ActiveSessionPolicy.slotsAfterClaim(
        local: _snap('device-c', name: 'Pixel'),
        occupied: [_snap('device-a'), _snap('device-b')],
        replaceDeviceId: 'device-b',
      );
      expect(next, isNotNull);
      expect(next!.map((s) => s.deviceId).toSet(), {'device-a', 'device-c'});
    });

    test('claiming a free second slot keeps the first device', () {
      final next = ActiveSessionPolicy.slotsAfterClaim(
        local: _snap('device-b'),
        occupied: [_snap('device-a')],
      );
      expect(next, isNotNull);
      expect(next!.map((s) => s.deviceId).toList(), ['device-a', 'device-b']);
    });
  });

  group('ActiveSessionPolicy.occupiedFromMap', () {
    test('reads legacy single-session docs as 1 occupied slot', () {
      final slots = ActiveSessionPolicy.occupiedFromMap({
        'deviceId': 'device-a',
        'deviceName': 'OnePlus',
        'platform': 'android',
      });
      expect(slots, hasLength(1));
      expect(slots.first.deviceId, 'device-a');
      expect(slots.first.deviceName, 'OnePlus');
    });

    test('reads the devices list on new docs', () {
      final slots = ActiveSessionPolicy.occupiedFromMap({
        'deviceId': 'device-a',
        'devices': [
          {'deviceId': 'device-a', 'deviceName': 'A', 'platform': 'android'},
          {'deviceId': 'device-b', 'deviceName': 'B', 'platform': 'ios'},
        ],
      });
      expect(slots.map((s) => s.deviceId).toList(), ['device-a', 'device-b']);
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

    test('logout clears only this device slot', () {
      final remaining = ActiveSessionPolicy.slotsAfterLogout(
        localDeviceId: 'device-a',
        occupied: [_snap('device-a'), _snap('device-b')],
      );
      expect(remaining.map((s) => s.deviceId).toList(), ['device-b']);
      expect(
        ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: 'device-a',
          occupied: [_snap('device-a'), _snap('device-b')],
        ),
        isTrue,
      );
      expect(
        ActiveSessionPolicy.shouldClearOnLogout(
          localDeviceId: 'device-c',
          occupied: [_snap('device-a'), _snap('device-b')],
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

  group('ActiveSessionPolicy.isKickedFromSession', () {
    test('kicked when previously claimed here and slot is gone', () {
      expect(
        ActiveSessionPolicy.isKickedFromSession(
          localDeviceId: 'device-a',
          occupied: [_snap('device-b'), _snap('device-c')],
          previouslyClaimedHere: true,
        ),
        isTrue,
      );
    });

    test('fresh third device is not treated as kicked', () {
      expect(
        ActiveSessionPolicy.isKickedFromSession(
          localDeviceId: 'device-c',
          occupied: [_snap('device-a'), _snap('device-b')],
          previouslyClaimedHere: false,
        ),
        isFalse,
      );
    });
  });

  group('ActiveSessionPolicy.slotLoggedInAt', () {
    test('refreshes local or missing slot times', () {
      final now = DateTime.utc(2026, 12, 20, 6);
      expect(
        ActiveSessionPolicy.slotLoggedInAt(refresh: true, now: now),
        now,
      );
      expect(
        ActiveSessionPolicy.slotLoggedInAt(
          refresh: false,
          existing: null,
          now: now,
        ),
        now,
      );
    });

    test('keeps another device slot time', () {
      final existing = DateTime.utc(2026, 12, 19, 8);
      expect(
        ActiveSessionPolicy.slotLoggedInAt(
          refresh: false,
          existing: existing,
          now: DateTime.utc(2026, 12, 20, 6),
        ),
        existing,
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
