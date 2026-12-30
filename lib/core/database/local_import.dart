import 'dart:async';

import 'app_database.dart';

/// Writes downloaded rows without stopping the shop.
///
/// The database runs on the UI isolate. One transaction over a whole download
/// froze the screen and made a bill wait until every row was saved, which is
/// why the first bill after a new sign-in did not come out. Rows are now saved
/// in short steps: the screen gets a turn every few milliseconds, only one
/// import writes at a time, and a waiting bill goes [first].
/// Feature: sync-bootstrap.
abstract final class LocalImport {
  /// Longest work before the screen may draw again.
  static const Duration _frame = Duration(milliseconds: 8);

  /// Longest work in one transaction. Every commit makes open lists reload, so
  /// this is not smaller.
  static const Duration _step = Duration(milliseconds: 300);

  /// A bill never waits longer than this for the step that is running.
  static const Duration _maxWait = Duration(seconds: 5);

  static Future<void>? _running;
  static int _waiting = 0;
  static Completer<void>? _resume;
  static int _shop = 0;

  /// Pauses imports, for saving a bill. Call the returned function when done
  /// (again is harmless). Never keep the pause while waiting for the user.
  static Future<void Function()> pause() async {
    _waiting++;
    var paused = true;
    await _running?.timeout(_maxWait, onTimeout: () {});
    return () {
      if (!paused) return;
      paused = false;
      if (--_waiting == 0) {
        _resume?.complete();
        _resume = null;
      }
    };
  }

  /// Runs [action] while imports are paused.
  static Future<T> first<T>(Future<T> Function() action) async {
    final resume = await pause();
    try {
      return await action();
    } finally {
      resume();
    }
  }

  /// Empties the database for another account. Imports of the old shop stop
  /// here and can never write into the new one.
  static Future<void> clear(Future<void> Function() wipe) {
    _shop++;
    return first(wipe);
  }

  /// Runs [work] alone: no other import step and no [first] action beside it.
  static Future<void> step(Future<void> Function() work) async {
    while (_waiting > 0 || _running != null) {
      await (_running ?? (_resume ??= Completer<void>()).future);
    }
    final done = Completer<void>();
    _running = done.future;
    try {
      await work();
    } finally {
      _running = null;
      done.complete();
    }
  }

  /// Calls [save] for each of [rows], in order. With a [db] every step is one
  /// transaction, and [prepare] runs inside the first one.
  ///
  /// `later` is true after the first step: the shop may have changed a row
  /// since [prepare] read it, so read it again before replacing it.
  static Future<void> rows<T>(
    Iterable<T> rows,
    Future<void> Function(T row, bool later) save, {
    AppDatabase? db,
    Future<void> Function()? prepare,
  }) async {
    final shop = _shop;
    final iterator = rows.iterator;
    var later = false;
    var more = true;
    while (more) {
      Future<void> work() async {
        final step = Stopwatch()..start();
        final frame = Stopwatch()..start();
        void sameShop() {
          if (shop != _shop) throw StateError('Import stopped: shop changed');
        }

        sameShop();
        if (!later) await prepare?.call();
        while (step.elapsed < _step) {
          sameShop();
          more = iterator.moveNext();
          if (!more) return;
          await save(iterator.current, later);
          if (frame.elapsed >= _frame) {
            await _letScreenDraw();
            frame.reset();
          }
        }
      }

      await step(() => db == null ? work() : db.transaction(work));
      later = true;
      if (more) await _letScreenDraw();
    }
  }

  // A timer, not a microtask: only then do touches and frames get their turn.
  static Future<void> _letScreenDraw() => Future<void>.delayed(Duration.zero);
}
