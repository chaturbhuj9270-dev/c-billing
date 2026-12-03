import 'package:connectivity_plus/connectivity_plus.dart';

/// Link + reachability → UI network state for the navbar yellow dot.
///
/// Pure (no Flutter/Firebase) so regression tests can lock behaviour.
enum NetworkIndicatorLevel {
  /// Internet usable — hide the yellow dot.
  ok,

  /// Interface up but reachability failed / slow — show yellow dot ("poor").
  poor,

  /// No interface (none) — show yellow dot ("no network" / "lost").
  offline,
}

abstract final class NetworkStatusPolicy {
  /// Any non-[ConnectivityResult.none] means the OS reports a link.
  static bool hasLink(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  /// Combine OS link with an optional reachability probe.
  ///
  /// [reachable] null = probe not run yet → treat linked as [ok] (optimistic)
  /// so we don't flash yellow before the first probe; once probed, use result.
  static NetworkIndicatorLevel level({
    required List<ConnectivityResult> results,
    bool? reachable,
  }) {
    if (!hasLink(results)) return NetworkIndicatorLevel.offline;
    if (reachable == false) return NetworkIndicatorLevel.poor;
    return NetworkIndicatorLevel.ok;
  }

  /// Yellow dot is shown for anything other than [ok].
  static bool showYellowDot(NetworkIndicatorLevel level) =>
      level != NetworkIndicatorLevel.ok;

  /// Soft timeout for a reachability probe (poor if slower / fails).
  static const Duration probeTimeout = Duration(seconds: 2);

  /// How often to re-probe while the indicator is already yellow (recovery).
  static const Duration recoveryProbeEvery = Duration(seconds: 45);
}
