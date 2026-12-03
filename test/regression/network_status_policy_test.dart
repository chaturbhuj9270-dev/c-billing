import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/network_status_policy.dart';

void main() {
  group('NetworkStatusPolicy.hasLink', () {
    test('none only is offline link', () {
      expect(
        NetworkStatusPolicy.hasLink(const [ConnectivityResult.none]),
        isFalse,
      );
    });

    test('wifi / mobile / other count as a link', () {
      expect(
        NetworkStatusPolicy.hasLink(const [ConnectivityResult.wifi]),
        isTrue,
      );
      expect(
        NetworkStatusPolicy.hasLink(const [ConnectivityResult.mobile]),
        isTrue,
      );
      expect(
        NetworkStatusPolicy.hasLink(const [
          ConnectivityResult.none,
          ConnectivityResult.wifi,
        ]),
        isTrue,
      );
    });
  });

  group('NetworkStatusPolicy.level', () {
    test('no link → offline (yellow)', () {
      expect(
        NetworkStatusPolicy.level(
          results: const [ConnectivityResult.none],
          reachable: true,
        ),
        NetworkIndicatorLevel.offline,
      );
      expect(
        NetworkStatusPolicy.showYellowDot(NetworkIndicatorLevel.offline),
        isTrue,
      );
    });

    test('link + unreachable → poor (yellow)', () {
      expect(
        NetworkStatusPolicy.level(
          results: const [ConnectivityResult.wifi],
          reachable: false,
        ),
        NetworkIndicatorLevel.poor,
      );
      expect(
        NetworkStatusPolicy.showYellowDot(NetworkIndicatorLevel.poor),
        isTrue,
      );
    });

    test('link + reachable → ok (no yellow)', () {
      expect(
        NetworkStatusPolicy.level(
          results: const [ConnectivityResult.wifi],
          reachable: true,
        ),
        NetworkIndicatorLevel.ok,
      );
      expect(
        NetworkStatusPolicy.showYellowDot(NetworkIndicatorLevel.ok),
        isFalse,
      );
    });

    test('link before first probe stays optimistic ok', () {
      expect(
        NetworkStatusPolicy.level(
          results: const [ConnectivityResult.mobile],
          reachable: null,
        ),
        NetworkIndicatorLevel.ok,
      );
    });
  });
}
