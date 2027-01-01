import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_signal_policy.dart';

/// Skips a collection download when the shop's sync clock proves that nothing
/// changed since this device last downloaded it.
///
/// Every query costs at least one billed read, also when it finds nothing, and
/// opening the app or a screen asks for all collections again. The clock
/// document is already listened to, so the answer is free.
///
/// It only skips when it is sure. Without a server-confirmed clock, a finished
/// earlier download, or after [safetyInterval], the download runs as always.
/// The start of the last real download is kept here, because the sync services
/// move their own cursor forward on every sync, also on a skipped one.
class SyncPullGate {
  SyncPullGate({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final SyncPullGate instance = SyncPullGate();

  /// A download runs at least this often when asked for. It finds records of
  /// a writer that could not update the clock (app closed during an upload).
  static const Duration safetyInterval = Duration(hours: 1);

  /// After its own uploads a device reads its own records back at most this
  /// often. Changes of other devices never wait.
  static const Duration ownChangesGap = Duration(minutes: 5);

  /// Wait for the first answer of the clock before downloading without it.
  static const Duration clockTimeout = Duration(seconds: 3);

  final DateTime Function() _now;

  String? _ownerId;
  bool _confirmed = false;
  Completer<void>? _firstClock;
  Future<void>? _loaded;

  /// Changes per collection, as counted by the clock. Null before its answer.
  Map<String, int>? _revisions;

  /// Clock bumps of older app versions, which do not count per collection.
  int _uncounted = 0;

  final Map<String, _Download> _done = {};
  final Map<String, _Download> _running = {};
  final Map<String, int> _generation = {};
  final Set<String> _onlyOwnChanges = {};
  final Map<String, DateTime> _skippedAt = {};

  // Same prefix as SyncCursorStore, so both are always cleared together.
  static String _key(String ownerId) => 'sync_cursor_v1_${ownerId}_gate';

  void attach(String ownerId) {
    detach();
    _ownerId = ownerId;
    _firstClock = Completer<void>();
    _loaded = _load(ownerId);
  }

  void detach() {
    _finishWaiting();
    _ownerId = null;
    _confirmed = false;
    _firstClock = null;
    _revisions = null;
    _uncounted = 0;
    clear();
  }

  /// The local data or the cursors were cleared.
  void clear() {
    _done.clear();
    _running.clear();
    _onlyOwnChanges.clear();
    _skippedAt.clear();
  }

  /// Only a stored copy of the clock is known (offline, or the server did not
  /// answer yet).
  void onStoredClock() {
    if (!_confirmed) return;
    _confirmed = false;
    _firstClock = Completer<void>();
  }

  /// The clock cannot be read: download as always.
  void onClockLost() {
    _confirmed = false;
    _finishWaiting();
  }

  /// The clock as confirmed by the server. Returns the collections that
  /// another device changed since the previous answer.
  Set<String> onServerClock(Map<String, dynamic>? data, {required bool mine}) {
    if (_ownerId == null) return const {};
    final next = SyncSignalPolicy.parseEntityRevisions(data);
    final previous = _revisions;
    final others = <String>{};
    if (previous != null) {
      for (final name in {...previous.keys, ...next.keys}) {
        final before = previous[name] ?? 0;
        final after = next[name] ?? 0;
        if (before == after) continue;
        // One step further and written by this device: nobody else's change.
        final own =
            mine &&
            after == before + 1 &&
            (_done[name]?.revision == before || _onlyOwnChanges.contains(name));
        if (own) {
          _onlyOwnChanges.add(name);
        } else {
          _onlyOwnChanges.remove(name);
          others.add(name);
        }
      }
    }
    _revisions = next;
    _uncounted = SyncSignalPolicy.uncountedRevisions(data);
    _confirmed = true;
    _finishWaiting();
    return others;
  }

  /// True when a download of [name] was skipped a moment ago, maybe just
  /// before the clock arrived.
  bool skippedRecently(String name) {
    final at = _skippedAt[name];
    return at != null && _now().difference(at) < const Duration(minutes: 1);
  }

  /// Call before a download. [since] is null for a complete one, which is
  /// never skipped. Otherwise download from the returned time.
  Future<({bool skip, DateTime? since})> begin(
    String ownerId,
    String name,
    DateTime? since,
  ) async {
    if (ownerId != _ownerId) return (skip: false, since: since);
    await _loaded;
    if (!_confirmed) {
      await _firstClock?.future.timeout(
        clockTimeout,
        onTimeout: _finishWaiting,
      );
    }
    if (ownerId != _ownerId) return (skip: false, since: since);

    if (since != null && _isCurrent(name)) {
      _skippedAt[name] = _now();
      return (skip: true, since: since);
    }
    // Two downloads at once, or one that failed: keep the older, which only
    // leads to reading more.
    _running.putIfAbsent(
      name,
      () => _Download(
        at: _now(),
        revision: _confirmed ? _revisions![name] ?? 0 : _unknown,
        uncounted: _uncounted,
        generation: _generation[name] ?? 0,
      ),
    );
    final last = _done[name]?.at;
    return (
      skip: false,
      since: since != null && last != null && last.isBefore(since)
          ? last
          : since,
    );
  }

  /// Call after the downloaded records are saved on this device. Without it
  /// the download does not count and runs again.
  void commit(String name) {
    final run = _running.remove(name);
    if (run == null) return;
    _done[name] = run.generation == (_generation[name] ?? 0)
        ? run
        : run.withUnknownRevision();
    unawaited(_save());
  }

  /// The next download of [names] runs for real: the user asked for it, or
  /// this device changed records on the server that it must read back.
  void forget(Iterable<String> names) {
    for (final name in names) {
      _generation[name] = (_generation[name] ?? 0) + 1;
      final last = _done[name];
      if (last != null) _done[name] = last.withUnknownRevision();
    }
    unawaited(_save());
  }

  static const int _unknown = -1;

  bool _isCurrent(String name) {
    final last = _done[name];
    if (!_confirmed || last == null || last.revision == _unknown) return false;
    if (last.uncounted != _uncounted) return false;
    final age = _now().difference(last.at);
    if (age.isNegative || age >= safetyInterval) return false;
    if (last.revision == (_revisions![name] ?? 0)) return true;
    return _onlyOwnChanges.contains(name) && age < ownChangesGap;
  }

  void _finishWaiting() {
    final waiting = _firstClock;
    if (waiting != null && !waiting.isCompleted) waiting.complete();
  }

  Future<void> _load(String ownerId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(ownerId));
      if (raw == null || ownerId != _ownerId) return;
      (jsonDecode(raw) as Map<String, dynamic>).forEach((name, value) {
        _done.putIfAbsent(name, () => _Download.fromJson(value as List));
      });
    } catch (e) {
      debugPrint('[SyncPullGate] load failed: $e');
    }
  }

  Future<void> _save() async {
    final ownerId = _ownerId;
    if (ownerId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (ownerId != _ownerId) return;
      await prefs.setString(
        _key(ownerId),
        jsonEncode({for (final e in _done.entries) e.key: e.value.toJson()}),
      );
    } catch (e) {
      debugPrint('[SyncPullGate] save failed: $e');
    }
  }
}

/// A download: when it started and what the clock said at that moment.
class _Download {
  const _Download({
    required this.at,
    required this.revision,
    required this.uncounted,
    this.generation = 0,
  });

  _Download.fromJson(List<dynamic> json)
    : at = DateTime.fromMillisecondsSinceEpoch(json[0] as int),
      revision = json[1] as int,
      uncounted = json[2] as int,
      generation = 0;

  final DateTime at;
  final int revision;
  final int uncounted;
  final int generation;

  _Download withUnknownRevision() =>
      _Download(at: at, revision: SyncPullGate._unknown, uncounted: uncounted);

  List<int> toJson() => [at.millisecondsSinceEpoch, revision, uncounted];
}
