import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/dashboard_ui_refresh_policy.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository_interface.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import 'optimized_dashboard_state.dart';

// High-performance Dashboard Cubit with offline-first reactive strategy Key features: 1. Synchronously loads cached data before any async operations (instant UI) 2. Fetches fresh...
class OptimizedDashboardCubit extends Cubit<OptimizedDashboardState> {
  final DashboardRepositoryImpl _repository;
  StreamSubscription<DashboardSummary>? _realtimeSubscription;
  StreamSubscription<void>? _refreshServiceSubscription;

  // Track if initial load has completed
  bool _isInitialized = false;

  /// Whether [initialize] was called: the first figures are shown or loading.
  bool get isInitialized => _isInitialized;

  // Debounce timer for rapid successive updates
  Timer? _debounceTimer;

  /// Last time an automatic (non-forced) UI refresh was applied. Used so
  /// Drift / DashboardRefreshService noise cannot dim cards every few seconds.
  DateTime? _lastAutoUiRefreshAt;

  OptimizedDashboardCubit({DashboardRepositoryImpl? repository})
    : _repository = repository ?? DashboardRepositoryImpl(),
      super(const DashboardInitialState()) {
    // Immediately try to load cached data synchronously
    _loadCachedDataSync();
  }

  // Load cached data synchronously on cubit creation This ensures UI renders instantly with cached data
  void _loadCachedDataSync() {
    final cachedData = _repository.getCachedSummary(params: state.params);
    if (cachedData != null) {
      emit(
        DashboardReadyState(
          params: state.params,
          data: cachedData,
          isRefreshing: true, // Will fetch fresh data
          lastUpdated: cachedData.lastUpdated,
        ),
      );
    }
  }

  // Initialize the dashboard - call this after widget is built Fetches fresh data from the local database and starts reactive subscription
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    final stopwatch = Stopwatch()..start();

    try {
      // Initialize repository (loads cache from disk if not in memory)
      await _repository.init();

      // If we don't have data yet, try to get from cache
      if (!state.hasData) {
        final cached = _repository.getCachedSummary(params: state.params);
        if (cached != null) {
          emit(
            DashboardReadyState(
              params: state.params,
              data: cached,
              isRefreshing: true,
              lastUpdated: cached.lastUpdated,
            ),
          );
        }
      }

      // Watch before reading, so no change in between is missed.
      _subscribeToRealtimeUpdates();

      // Fetch fresh data from the local database (instant)
      await _refreshData(showRefreshIndicator: state.hasData);

      // Also subscribe to DashboardRefreshService for external refresh requests
      _subscribeToRefreshService();

      stopwatch.stop();
      debugPrint(
        '[DashboardCubit] Initialize completed in ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (e) {
      debugPrint('[DashboardCubit] Initialize error: $e');
      _handleError(e);
    }
  }

  // Load dashboard with current parameters
  Future<void> loadDashboard() async {
    // Keep cached/error data visible while refreshing. Never cast to
    // DashboardReadyState — after a failed refresh the state is
    // DashboardErrorState with hasData == true.
    if (state.hasData) {
      emit(
        DashboardReadyState(
          params: state.params,
          data: state.data!,
          isRefreshing: true,
          lastUpdated: state.lastUpdated,
        ),
      );
    }

    try {
      final data = await _repository.getDashboardSummary(
        params: state.params,
        forceRefresh: true,
      );

      emit(
        DashboardReadyState(
          params: state.params,
          data: data,
          isRefreshing: false,
          lastUpdated: DateTime.now(),
        ),
      );
      _lastAutoUiRefreshAt = DateTime.now();
    } catch (e) {
      _handleError(e);
    }
  }

  /// Force refresh from the local database.
  ///
  /// [force] true: pull-to-refresh, tab enter, Retry — always runs and may
  /// show the refreshing dim. false: background Drift / DashboardRefreshService
  /// — rate-limited so home does not flicker every few seconds.
  Completer<void>? _refreshCompleter;
  bool _pendingForce = false;

  Future<void> refresh({bool force = false}) async {
    if (force) _pendingForce = true;

    final allow = DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
      now: DateTime.now(),
      lastAppliedAt: _lastAutoUiRefreshAt,
      force: force || _pendingForce,
    );
    if (!allow) {
      return;
    }

    // Debounce rapid refresh calls (e.g., multiple data changes in quick succession)
    _debounceTimer?.cancel();

    // Reuse existing completer if a refresh is already pending
    _refreshCompleter ??= Completer<void>();
    final completer = _refreshCompleter!;
    final runForced = force || _pendingForce;

    _debounceTimer = Timer(const Duration(milliseconds: 200), () async {
      final forced = runForced || _pendingForce;
      _pendingForce = false;
      try {
        // Mark as refreshing but keep existing data visible. Do not cast to
        // DashboardReadyState — Retry / pull-to-refresh after a failed refresh
        // lands here while state is DashboardErrorState with cached data.
        // Only show the dimming indicator for user-driven (forced) refreshes.
        if (state.hasData && forced) {
          emit(
            DashboardReadyState(
              params: state.params,
              data: state.data!,
              isRefreshing: true,
              lastUpdated: state.lastUpdated,
            ),
          );
        }
        await _refreshData(showRefreshIndicator: forced);
        _lastAutoUiRefreshAt = DateTime.now();
      } catch (e) {
        _handleError(e);
      } finally {
        if (!completer.isCompleted) completer.complete();
        _refreshCompleter = null;
      }
    });

    return completer.future;
  }

  // Change filter and reload data
  Future<void> changeFilter(DashboardFilter filter) async {
    if (filter == state.params.filter && filter != DashboardFilter.custom) {
      return; // No change needed
    }

    final newParams = state.params.copyWith(filter: filter);

    // Try to get cached data for new filter first
    final cachedData = _repository.getCachedSummary(params: newParams);

    if (cachedData != null) {
      emit(
        DashboardReadyState(
          params: newParams,
          data: cachedData,
          isRefreshing: true,
          lastUpdated: cachedData.lastUpdated,
        ),
      );
    } else if (state.hasData) {
      emit(
        DashboardReadyState(
          params: newParams,
          data: state.data!,
          isRefreshing: true,
          lastUpdated: state.lastUpdated,
        ),
      );
    } else {
      emit(DashboardInitialState(params: newParams));
    }

    // Re-subscribe with new params
    _subscribeToRealtimeUpdates();

    // Fetch fresh data from the local database
    await _refreshData(showRefreshIndicator: true);
    _lastAutoUiRefreshAt = DateTime.now();
  }

  // Set custom date range
  Future<void> setCustomDateRange(DateTime start, DateTime end) async {
    final newParams = DashboardParams(
      filter: DashboardFilter.custom,
      startDate: DateTime(start.year, start.month, start.day),
      endDate: DateTime(end.year, end.month, end.day, 23, 59, 59),
    );

    // Always emit new params first so _refreshData uses the custom range
    // even when there is no cached/ready data yet.
    final cachedData = _repository.getCachedSummary(params: newParams);
    if (cachedData != null) {
      emit(
        DashboardReadyState(
          params: newParams,
          data: cachedData,
          isRefreshing: true,
          lastUpdated: cachedData.lastUpdated,
        ),
      );
    } else if (state.hasData) {
      emit(
        DashboardReadyState(
          params: newParams,
          data: state.data!,
          isRefreshing: true,
          lastUpdated: state.lastUpdated,
        ),
      );
    } else {
      emit(DashboardInitialState(params: newParams));
    }

    // Re-subscribe with new params
    _subscribeToRealtimeUpdates();

    await _refreshData(showRefreshIndicator: true);
    _lastAutoUiRefreshAt = DateTime.now();
  }

  // Internal method to refresh data from the local database
  Future<void> _refreshData({required bool showRefreshIndicator}) async {
    try {
      final data = await _repository.getDashboardSummary(
        params: state.params,
        forceRefresh: true,
      );

      emit(
        DashboardReadyState(
          params: state.params,
          data: data,
          isRefreshing: false,
          lastUpdated: DateTime.now(),
        ),
      );
    } catch (e) {
      _handleError(e);
    }
  }

  bool _mayAutoRefresh() => DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
    now: DateTime.now(),
    lastAppliedAt: _lastAutoUiRefreshAt,
    force: false,
  );

  // Subscribe to real-time local database updates table update watches fires whenever bills/purchases/batches change locally
  void _subscribeToRealtimeUpdates() {
    _realtimeSubscription?.cancel();
    _realtimeSubscription = _repository
        .watchDashboardSummary(
          params: state.params,
          wanted: _mayAutoRefresh,
        )
        .listen(
          (data) {
            if (!_mayAutoRefresh()) return;

            // Only emit if data actually changed (Equatable comparison)
            if (data != state.data) {
              _lastAutoUiRefreshAt = DateTime.now();
              emit(
                DashboardReadyState(
                  params: state.params,
                  data: data,
                  isRefreshing: false,
                  lastUpdated: DateTime.now(),
                ),
              );
            }
          },
          onError: (e) {
            debugPrint('[DashboardCubit] Realtime stream error: $e');
          },
        );
  }

  // Subscribe to DashboardRefreshService for external refresh requests This catches refreshes triggered from other parts of the app
  void _subscribeToRefreshService() {
    _refreshServiceSubscription?.cancel();
    _refreshServiceSubscription = DashboardRefreshService
        .instance
        .onRefreshNeeded
        .listen((_) {
          debugPrint(
            '[DashboardCubit] External refresh requested via DashboardRefreshService',
          );
          // Rate-limited: tab enter / pull-to-refresh use force:true.
          unawaited(refresh(force: false));
        });
  }

  // Handle errors gracefully
  void _handleError(Object error) {
    final message = error.toString();

    // If we have cached data, show error but keep data visible
    if (state.hasData) {
      emit(
        DashboardErrorState(
          params: state.params,
          errorMessage: message,
          data: state.data,
          canRetry: true,
        ),
      );
    } else {
      emit(
        DashboardErrorState(
          params: state.params,
          errorMessage: message,
          canRetry: true,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    _realtimeSubscription?.cancel();
    _refreshServiceSubscription?.cancel();
    _repository.dispose();
    return super.close();
  }
}
