import 'dart:async';

/// Waits for a server check at app start, but not longer than [budget].
///
/// When the server is slow, [known] gives the last confirmed answer so the app
/// can open. The check is not dropped: [onLate] gets the server's answer when
/// it arrives. Without a confirmed answer (null) the server is awaited.
/// Errors of the server are thrown only while it is still awaited.
Future<T> answerWithin<T extends Object>(
  Future<T> server, {
  required Duration budget,
  required Future<T?> Function() known,
  required void Function(T late) onLate,
  void Function(Object error)? onLateError,
}) async {
  // The error is handled below, whichever way this ends.
  server.ignore();
  final inTime = await Future.any<Object?>([
    server.then<Object?>((_) => true, onError: (_) => true),
    Future<Object?>.delayed(budget.isNegative ? Duration.zero : budget),
  ]);
  if (inTime != null) return server;
  final used = await known();
  if (used == null) return server;
  unawaited(server.then(onLate, onError: (Object e) => onLateError?.call(e)));
  return used;
}

/// Access decision for a device that already has a confirmed paid window.
///
/// Opens on the first of: [full] allows, the user document allows, or [budget]
/// is over and [lastKnown] allows. A denial by [full] always wins: before the
/// app is open it is the answer, afterwards it calls [onLateDeny].
Future<bool> warmAccessAnswer({
  required Future<bool> full,
  required Future<bool> documentAllows,
  required Duration budget,
  required Future<bool> Function() lastKnown,
  void Function()? onLateDeny,
}) async {
  final first = Completer<bool?>();
  var denied = false;
  var opened = false;
  void answer(bool? allowed) {
    if (!first.isCompleted) first.complete(allowed);
  }

  unawaited(
    full.then((allowed) {
      denied = !allowed;
      answer(allowed);
      if (denied && opened) onLateDeny?.call();
    }, onError: (Object _) => answer(null)),
  );
  unawaited(
    documentAllows.then((allowed) {
      if (allowed) answer(true);
    }, onError: (Object _) {}),
  );
  final timer = Timer(budget, () => answer(null));
  final allowed = await first.future ?? await lastKnown();
  timer.cancel();
  if (denied) return false;
  return opened = allowed;
}
