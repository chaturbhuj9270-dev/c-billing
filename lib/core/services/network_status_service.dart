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

  List<ConnectivityResult> _results = const [ConnectivityResult.none];
  bool? _reachable;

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

  Future<void> _bootstrap() async {
    try {
      _results = await _connectivity.checkConnectivity();
    } catch (e) {
      debugPrint('[NetworkStatus] checkConnectivity failed: $e');
      _results = const [ConnectivityResult.none];
    }
    notifyListeners();
    await _probeIfNeeded();
    _scheduleRecovery();
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    _results = results;
    if (!NetworkStatusPolicy.hasLink(results)) {
      _reachable = null;
      notifyListeners();
      _scheduleRecovery();
      return;
    }
    notifyListeners();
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
      if (_reachable != ok) {
        _reachable = ok;
        notifyListeners();
      } else {
        _reachable = ok;
      }
    } catch (e) {
      debugPrint('[NetworkStatus] probe failed: $e');
      if (_reachable != false) {
        _reachable = false;
        notifyListeners();
      }
    } finally {
      _probing = false;
      _scheduleRecovery();
    }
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
  }) {
    _results = results;
    _reachable = reachable;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _recoveryTimer?.cancel();
    super.dispose();
  }
}
