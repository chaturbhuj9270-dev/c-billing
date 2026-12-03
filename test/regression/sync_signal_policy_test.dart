// Regression guard: syncMeta clock pull policy. Feature: realtime-sync.
import 'package:c_billing/core/services/sync_signal_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SyncSignalPolicy.parseRevision', () {
    test('accepts int and num; clamps negatives; unknowns => 0', () {
      expect(SyncSignalPolicy.parseRevision(3), 3);
      expect(SyncSignalPolicy.parseRevision(4.0), 4);
      expect(SyncSignalPolicy.parseRevision(-1), 0);
      expect(SyncSignalPolicy.parseRevision(null), 0);
      expect(SyncSignalPolicy.parseRevision('x'), 0);
    });
  });

  group('SyncSignalPolicy.shouldPullCollections', () {
    test('same or older revision never pulls', () {
      expect(
        SyncSignalPolicy.shouldPullCollections(
          incomingRevision: 5,
          lastSeenRevision: 5,
          writerToken: 'other',
          localWriterToken: 'me',
        ),
        isFalse,
      );
      expect(
        SyncSignalPolicy.shouldPullCollections(
          incomingRevision: 4,
          lastSeenRevision: 5,
          writerToken: 'other',
          localWriterToken: 'me',
        ),
        isFalse,
      );
    });

    test('own writerToken skips pull even when revision advances', () {
      expect(
        SyncSignalPolicy.shouldPullCollections(
          incomingRevision: 6,
          lastSeenRevision: 5,
          writerToken: 'me',
          localWriterToken: 'me',
        ),
        isFalse,
      );
    });

    test('other device advance triggers pull', () {
      expect(
        SyncSignalPolicy.shouldPullCollections(
          incomingRevision: 6,
          lastSeenRevision: 5,
          writerToken: 'device-a',
          localWriterToken: 'device-b',
        ),
        isTrue,
      );
    });

    test('missing writerToken still pulls on advance (legacy bumps)', () {
      expect(
        SyncSignalPolicy.shouldPullCollections(
          incomingRevision: 2,
          lastSeenRevision: 1,
          writerToken: null,
          localWriterToken: 'me',
        ),
        isTrue,
      );
    });
  });

  group('SyncSignalPolicy.entitiesToRefresh', () {
    test('empty dirty => all watched', () {
      expect(
        SyncSignalPolicy.entitiesToRefresh(
          watched: {'bills', 'customers'},
          dirtyFromClock: const {},
        ),
        {'bills', 'customers'},
      );
    });

    test('intersects watched with dirty', () {
      expect(
        SyncSignalPolicy.entitiesToRefresh(
          watched: {'bills', 'customers', 'products'},
          dirtyFromClock: {'bills', 'expenses'},
        ),
        {'bills'},
      );
    });

    test('nothing watched => empty', () {
      expect(
        SyncSignalPolicy.entitiesToRefresh(
          watched: const {},
          dirtyFromClock: {'bills'},
        ),
        isEmpty,
      );
    });
  });

  test('parseDirtyEntities reads dirtyEntities list, dirty map, or legacy', () {
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'dirtyEntities': ['bills', 'products'],
      }),
      {'bills', 'products'},
    );
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'dirty': {'bills': true, 'products': true},
      }),
      {'bills', 'products'},
    );
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'entities': {'customers': '2024-01-01'},
      }),
      {'customers'},
    );
    // Matching list+map → prefer list (no accumulation).
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'dirtyEntities': ['bills'],
        'dirty': {'bills': true},
      }),
      {'bills'},
    );
    // Accumulated legacy dirty map keys MUST NOT expand the list — that was
    // the multi-collection pull storm that drove ~₹3/user-hour.
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'dirtyEntities': ['bills'],
        'dirty': {'bills': true, 'customers': true, 'products': true},
      }),
      {'bills'},
    );
    // Empty list present still wins over a fat legacy map.
    expect(
      SyncSignalPolicy.parseDirtyEntities({
        'dirtyEntities': <String>[],
        'dirty': {'bills': true, 'customers': true},
      }),
      isEmpty,
    );
    expect(SyncSignalPolicy.parseDirtyEntities(null), isEmpty);
  });

  test('clock path constants stay tiny (not a data collection)', () {
    expect(SyncSignalPolicy.metaCollection, 'syncMeta');
    expect(SyncSignalPolicy.clockDocId, 'clock');
    expect(SyncSignalPolicy.bumpDebounce.inMilliseconds, inInclusiveRange(300, 500));
  });
}
