import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import 'network_status_policy.dart';
import 'network_status_stub.dart'
    if (dart.library.io) 'network_status_io.dart'
    as host_lookup;

/// App-wide network indicator state for the navbar yellow dot.
///
/// Listens to [Connectivity.onConnectivityChanged] and runs a short
/// reachability probe when a link is present (wifi/mobile "connected" but no
/// real internet → [NetworkIndicatorLevel.poor]). Does not touch sync or ledger.
class NetworkStatusService extends ChangeNotifier {
  NetworkStatusService._({
    Connectivity? connectivity,
    Future<bool> Function()? reachabilityProbe,
  }) : _connectivity = connectivity ?? Connectivity(),
       _reachabilityProbe =
           reachabilityProbe ?? NetworkStatusService._defaultReachabilityProbe;

  static final NetworkStatusService instance = NetworkStatusService._();

  @visibleForTesting
  factory NetworkStatusService.forTest({
    required Connectivity connectivity,
    required Future<bool> Function() reachabilityProbe,
  }) {
    return NetworkStatusService._(
      connectivity: connectivity,
      reachabilityProbe: reachabilityProbe,
    );
  }

  final Connectivity _connectivity;
  final Future<bool> Function() _reachabilityProbe;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _recoveryTimer;
  bool _started = false;
  bool _probing = false;

  /// Set when LiveSync / Firestore successfully receives data — overrides a
  /// flaky dns.google probe so the yellow dot does not stay on while sync works.
  bool _syncProvenReachable = false;
  int _probeFailStreak = 0;

  List<ConnectivityResult> _results = const [ConnectivityResult.none];
  bool? _reachable;
  NetworkIndicatorLevel? _lastNotifiedLevel;

  NetworkIndicatorLevel get level =>
      NetworkStatusPolicy.level(results: _results, reachable: _reachable);

  bool get showYellowDot => NetworkStatusPolicy.showYellowDot(level);

  /// Idempotent — safe to call from the navbar on every mount.
  void ensureStarted() {
    if (_started) return;
    _started = true;
    _sub = _connectivity.onConnectivityChanged.listen(_onConnectivity);
    unawaited(_bootstrap());
  }

  /// Call when Firestore/LiveSync proves the shop can reach the cloud.
  /// Clears a false "poor network" yellow when dns.google fails but sync works.
  void markReachableFromSync() {
    if (!NetworkStatusPolicy.hasLink(_results)) return;
    _syncProvenReachable = true;
    _probeFailStreak = 0;
    if (_reachable != true) {
      _reachable = true;
      _notifyIfLevelChanged();
    }
    _scheduleRecovery();
  }

  Future<void> _bootstrap() async {
    try {
      _results = await _connectivity.checkConnectivity();
    } catch (e) {
      debugPrint('[NetworkStatus] checkConnectivity failed: $e');
      _results = const [ConnectivityResult.none];
    }
    if (!NetworkStatusPolicy.hasLink(_results)) {
      _syncProvenReachable = false;
      _probeFailStreak = 0;
      _reachable = null;
    }
    _notifyIfLevelChanged();
    await _probeIfNeeded();
    _scheduleRecovery();
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    _results = results;
    if (!NetworkStatusPolicy.hasLink(results)) {
      _syncProvenReachable = false;
      _probeFailStreak = 0;
      _reachable = null;
      _notifyIfLevelChanged();
      _scheduleRecovery();
      return;
    }
    _notifyIfLevelChanged();
    unawaited(_probeIfNeeded());
    _scheduleRecovery();
  }

  Future<void> _probeIfNeeded() async {
    if (!NetworkStatusPolicy.hasLink(_results)) return;
    if (_probing) return;
    _probing = true;
    try {
      final ok = await _reachabilityProbe().timeout(
        NetworkStatusPolicy.probeTimeout,
        onTimeout: () => false,
      );
      if (ok) {
        _probeFailStreak = 0;
        _syncProvenReachable = true;
        if (_reachable != true) {
          _reachable = true;
          _notifyIfLevelChanged();
        } else {
          _reachable = true;
        }
      } else if (_syncProvenReachable) {
        // Sync already proved cloud reachability — ignore a single DNS miss
        // so the yellow "cloud" warning does not flap while LiveSync works.
        _probeFailStreak = 0;
        if (_reachable != true) {
          _reachable = true;
          _notifyIfLevelChanged();
        }
      } else {
        _probeFailStreak++;
        // Require two consecutive probe failures before showing poor, so a
        // single timeout does not flash the yellow indicator.
        if (_probeFailStreak >= 2 && _reachable != false) {
          _reachable = false;
          _notifyIfLevelChanged();
        }
      }
    } catch (e) {
      debugPrint('[NetworkStatus] probe failed: $e');
      if (_syncProvenReachable) {
        _probeFailStreak = 0;
        if (_reachable != true) {
          _reachable = true;
          _notifyIfLevelChanged();
        }
      } else {
        _probeFailStreak++;
        if (_probeFailStreak >= 2 && _reachable != false) {
          _reachable = false;
          _notifyIfLevelChanged();
        }
      }
    } finally {
      _probing = false;
      _scheduleRecovery();
    }
  }

  void _notifyIfLevelChanged() {
    final next = level;
    if (_lastNotifiedLevel == next) return;
    _lastNotifiedLevel = next;
    notifyListeners();
  }

  void _scheduleRecovery() {
    _recoveryTimer?.cancel();
    if (!showYellowDot) return;
    _recoveryTimer = Timer(NetworkStatusPolicy.recoveryProbeEvery, () {
      unawaited(_bootstrap());
    });
  }

  static Future<bool> _defaultReachabilityProbe() async {
    if (kIsWeb) return true;
    try {
      return await host_lookup.lookupHostHasAddress('dns.google');
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void debugSetForTest({
    required List<ConnectivityResult> results,
    bool? reachable,
    bool syncProvenReachable = false,
  }) {
    _results = results;
    _reachable = reachable;
    _syncProvenReachable = syncProvenReachable;
    _probeFailStreak = 0;
    _lastNotifiedLevel = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _recoveryTimer?.cancel();
    super.dispose();
  }
}
