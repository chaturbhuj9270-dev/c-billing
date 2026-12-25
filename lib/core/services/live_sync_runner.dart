import 'dart:async';

import 'package:flutter/foundation.dart';

import 'live_sync_policy.dart';

/// Decides when one synced collection runs its `syncNow()`.
///
/// Every sync reads Firestore (billed), so a sync may only follow a real
/// reason: a row that waits to be pushed, or a caller that asks for a pull.
/// The rows a sync writes itself (imported or marked as synced) are never a
/// reason. They used to be, and because each pull reads the last five minutes
/// again, one saved record kept its collection syncing non-stop for minutes.
class LiveSyncRunner {
  LiveSyncRunner({
    required this.name,
    required this.sync,
    required this.isSyncing,
    required this.waiting,
    this.onSynced,
  });

  final String name;
  final Future<void> Function() sync;
  final bool Function() isSyncing;

  /// The rows that still have to be pushed, each with its content. A new or
  /// edited row is recognised by it, even among rows that failed before.
  final Future<Set<String>> Function() waiting;

  /// Called after each sync, e.g. to send rows that needed this collection.
  final void Function()? onSynced;

  Timer? _localTimer;
  Timer? _retryTimer;
  Timer? _settleTimer;
  int _retries = 0;
  Set<String> _lastWaiting = const {};
  bool _wasSyncing = false;
  bool _wroteDuringSync = false;
  bool _pullAgain = false;
  bool _disposed = false;

  /// The local table changed (user edit, or the sync's own writes).
  void onLocalWrite() {
    if (_disposed) return;
    if (isSyncing()) {
      // Checked for waiting rows when this sync ends.
      _wroteDuringSync = true;
      return;
    }
    // Table events of a sync can arrive just after it ended.
    final maybeOwnWrite = _settleTimer?.isActive ?? false;
    _localTimer?.cancel();
    _localTimer = Timer(
      LiveSyncPolicy.localPushDebounce,
      () => unawaited(pushIfPending(onlyNewRows: maybeOwnWrite)),
    );
    if (!maybeOwnWrite) _retries = 0;
  }

  /// Push now if rows are waiting. Costs nothing when there are none.
  Future<void> pushIfPending({bool onlyNewRows = false}) async {
    if (_disposed) return;
    if (isSyncing()) {
      _wroteDuringSync = true;
      return;
    }
    final Set<String> rows;
    try {
      rows = await waiting();
    } catch (_) {
      return;
    }
    if (rows.isEmpty) return;
    // Same rows as before: their retry is already planned.
    if (onlyNewRows && _lastWaiting.containsAll(rows)) return;
    await requestSync();
  }

  /// Run a sync. While one is running, [repeatIfBusy] asks for one more after
  /// it (another device wrote, and the running pull may have missed that).
  Future<void> requestSync({bool repeatIfBusy = false}) async {
    if (_disposed) return;
    if (isSyncing()) {
      if (repeatIfBusy) _pullAgain = true;
      return;
    }
    try {
      await sync();
    } catch (e) {
      debugPrint('[LiveSync] $name sync error: $e');
    }
  }

  /// The network or the app came back: waiting rows go out without a delay.
  void retryNow() {
    _retries = 0;
    unawaited(pushIfPending());
  }

  /// The sync service changed its state.
  void onServiceNotify() {
    if (isSyncing()) {
      _wasSyncing = true;
    } else if (_wasSyncing) {
      _wasSyncing = false;
      unawaited(_afterSync());
    }
  }

  Future<void> _afterSync() async {
    if (_disposed) return;
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(seconds: 1), () {});
    onSynced?.call();

    final wrote = _wroteDuringSync;
    _wroteDuringSync = false;
    if (_pullAgain) {
      _pullAgain = false;
      _planRetry(LiveSyncPolicy.repeatDelay, requestSync);
      return;
    }

    final Set<String> rows;
    try {
      rows = await waiting();
    } catch (_) {
      return;
    }
    if (_disposed) return;
    final isNew = !_lastWaiting.containsAll(rows);
    _lastWaiting = rows;
    if (rows.isEmpty) {
      _retries = 0;
      return;
    }
    if (isNew) _retries = 0;
    if (isNew && wrote) {
      // Edited while the sync was running: send it right away.
      _planRetry(LiveSyncPolicy.repeatDelay, pushIfPending);
      return;
    }
    // Offline, refused by the server, or waiting for another record.
    _planRetry(LiveSyncPolicy.pushRetryDelay(_retries++), pushIfPending);
  }

  void _planRetry(Duration delay, Future<void> Function() action) {
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () => unawaited(action()));
  }

  void dispose() {
    _disposed = true;
    _localTimer?.cancel();
    _retryTimer?.cancel();
    _settleTimer?.cancel();
  }
}
