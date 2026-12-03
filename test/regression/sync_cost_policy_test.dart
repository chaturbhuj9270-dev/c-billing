// Regression guard: Firestore cost gates. Feature: realtime-sync.
import 'package:c_billing/core/services/sync_cost_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SyncCostPolicy.allowPerServiceConnectivitySync', () {
    test('silent when LiveSync owns reconnect', () {
      expect(
        SyncCostPolicy.allowPerServiceConnectivitySync(
          liveSyncOwnsReconnect: true,
        ),
        isFalse,
      );
    });

    test('allows fallback when LiveSync is not running', () {
      expect(
        SyncCostPolicy.allowPerServiceConnectivitySync(
          liveSyncOwnsReconnect: false,
        ),
        isTrue,
      );
    });
  });

  group('SyncCostPolicy.dirtyEntitiesForWrite', () {
    test('sorts and drops blanks for stable list payload', () {
      expect(
        SyncCostPolicy.dirtyEntitiesForWrite({'products', 'bills', ''}),
        ['bills', 'products'],
      );
    });
  });

  group('SyncCostPolicy.allowResumeOrReconnectWave', () {
    final now = DateTime(2026, 3, 20, 12, 0, 0);

    test('first wave always allowed', () {
      expect(
        SyncCostPolicy.allowResumeOrReconnectWave(
          lastWaveAt: null,
          now: now,
          minGap: const Duration(seconds: 120),
        ),
        isTrue,
      );
    });

    test('blocks waves inside min gap (shared lifecycle+reconnect gate)', () {
      expect(
        SyncCostPolicy.allowResumeOrReconnectWave(
          lastWaveAt: now.subtract(const Duration(seconds: 30)),
          now: now,
          minGap: const Duration(seconds: 120),
        ),
        isFalse,
      );
    });

    test('allows after min gap', () {
      expect(
        SyncCostPolicy.allowResumeOrReconnectWave(
          lastWaveAt: now.subtract(const Duration(seconds: 121)),
          now: now,
          minGap: const Duration(seconds: 120),
        ),
        isTrue,
      );
    });
  });

  group('SyncCostPolicy.shouldInvalidateCursorForCountGap', () {
    final now = DateTime(2026, 3, 20, 12, 0, 0);

    test('first gap may invalidate', () {
      expect(
        SyncCostPolicy.shouldInvalidateCursorForCountGap(
          lastCursorInvalidateAt: null,
          now: now,
          minGap: const Duration(minutes: 5),
        ),
        isTrue,
      );
    });

    test('rate-limits repeated full-pull invalidations', () {
      expect(
        SyncCostPolicy.shouldInvalidateCursorForCountGap(
          lastCursorInvalidateAt: now.subtract(const Duration(minutes: 2)),
          now: now,
          minGap: const Duration(minutes: 5),
        ),
        isFalse,
      );
    });
  });
}
