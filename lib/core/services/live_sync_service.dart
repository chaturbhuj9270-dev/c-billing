import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' show TableInfo, TableUpdateQuery, UpdateKind, Variable;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../../features/billing/data/services/bill_sync_service.dart';
import '../../features/company/data/services/company_sync_service.dart';
import '../../features/customer/data/services/customer_sync_service.dart';
import '../../features/customer/data/services/customer_transaction_sync_service.dart';
import '../../features/event_order/data/services/event_order_sync_service.dart';
import '../../features/employee/data/services/salary_slip_sync_service.dart';
import '../../features/employee/offline/controllers/salary_slip_offline_controller.dart';
import '../../features/expense/data/services/expense_sync_service.dart';
import '../../features/expense/offline/controllers/expense_offline_controller.dart';
import '../../features/inventory_management/data/services/purchase_batch_sync_service.dart';
import '../../features/inventory_management/data/services/purchase_sync_service.dart';
import '../../features/product/data/services/product_sync_service.dart';
import '../../features/supplier/data/services/supplier_sync_service.dart';
import '../../features/supplier/data/services/supplier_transaction_sync_service.dart';
import '../access/tenant_context.dart';
import '../database/app_database.dart';
import 'dashboard_refresh_service.dart';
import 'live_sync_policy.dart';
import 'local_database.dart';
import 'network_status_service.dart';
import 'sync_bootstrap.dart';
import 'sync_cost_gate.dart';
import 'sync_cost_policy.dart';
import 'sync_query_helper.dart';
import 'sync_signal_policy.dart';
import 'sync_signal_service.dart';

/// Keeps every device (and the web app) in step with Firestore without any
/// paid service and without blind multi-collection polling.
///
///  * PUSH: any local write (Drift table update) triggers that entity's
///    `syncNow()` after a short debounce, so edits reach Firestore (and so the
///    web) within about a second. Failed pushes are retried with back-off and
///    then every [_slowRetry] while anything is still pending. Successful
///    pushes bump `users/{ownerId}/syncMeta/clock` (debounced).
///  * PULL (screens): a screen that shows synced data registers the entities it
///    needs with [watchScreen] (see LiveRefreshMixin). Collection deltas run
///    when the syncMeta clock revision advances (another device wrote) — not
///    on a blind timer. Screen open / tab switch / resume may still force a
///    light refresh for UX. The only Firestore listener is the single clock
///    doc (never on bills/customers/products/…).
///  * DELETES: a rate-limited `count()` check detects documents removed on
///    another device and removes the orphaned, already-synced local rows.
///  * RESUME / RECONNECT: when the app returns to an interactive state or the
///    network comes back, currently watched entities are soft-refreshed
///    (debounced) — not a forced full multi-collection storm.
///
/// Pulls/pushes still go through the existing, tested sync services; this class
/// only decides *when* to run them.
class LiveSyncService with WidgetsBindingObserver {
  LiveSyncService._();
  static final LiveSyncService instance = LiveSyncService._();

  static const Duration _slowRetry = Duration(seconds: 30);
  static const List<Duration> _retryBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
  ];

  final List<_LiveEntity> _entities = [];
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _clockSub;
  Timer? _startRetryTimer;
  bool _interactive = true;
  bool _wasOffline = false;
  DateTime? _lastScreenRefresh;
  final Map<String, int> _watched = {};
  String? _uid;
  bool _observing = false;
  /// Shared gate for lifecycle resume + connectivity restore so flapping
  /// cannot stack two soft-refresh waves inside [LiveSyncPolicy.resumeDebounce].
  DateTime? _lastSoftWave;
  Timer? _sessionReconcileTimer;
  int _startAttempts = 0;
  int _lastSeenRevision = 0;
  bool _clockSeeded = false;

  bool get isRunning => _uid != null && _entities.isNotEmpty;

  /// True while this service owns resume/reconnect pulls (per-service
  /// connectivity handlers must not also fire syncNow waves).
  bool get ownsReconnect => isRunning;

  /// Safe to call repeatedly (login, splash, hot restart). Restarts only when
  /// the signed-in user changes.
  void start() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (_uid == user.uid && _entities.isNotEmpty) return;

    if (!LocalDatabase.instance.isInitialized) {
      // Local DB is created during splash; try again shortly.
      if (_startAttempts++ < 20) {
        _startRetryTimer?.cancel();
        _startRetryTimer = Timer(const Duration(seconds: 1), start);
      }
      return;
    }
    _startAttempts = 0;

    stop();
    _uid = user.uid;
    SyncCostGate.liveSyncOwnsReconnect = true;
    SyncQueryHelper.beginSession(user.uid);
    // Ensure a writer token exists for this session before listening.
    SyncSignalService.instance.writerToken;

    _entities.addAll(_buildEntities());
    for (final entity in _entities) {
      _attachLocalWatcher(entity);
      _attachServiceListener(entity);
    }

    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u == null) {
        stop();
        SyncSignalService.instance.resetSession();
      }
    });
    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onConnectivityChanged.listen(_onConnectivity);
    unawaited(_seedConnectivityState());
    _attachClockListener();
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    if (_watched.isNotEmpty) {
      // watchScreen may have registered before start() (dashboard mounts while
      // syncAfterLogin is still wiring). Kick an immediate pull so a cold /
      // empty device does not wait for the first remote clock bump.
      unawaited(_refreshWatched());
    }

    // Watched-only count reconcile after initial syncs — never all 10
    // collections on every login (masters heal on tab enter / clock dirty).
    _sessionReconcileTimer?.cancel();
    _sessionReconcileTimer = Timer(
      LiveSyncPolicy.sessionReconcileDelay,
      () => unawaited(_reconcileWatched()),
    );
    debugPrint(
      '[LiveSync] Started for ${user.uid} '
      'owner=${TenantContext.dataOwnerIdOrNull} '
      '(${_entities.length} entities, syncMeta clock)',
    );
  }

  Future<void> _seedConnectivityState() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _wasOffline = !results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      // Keep prior flag; reconnect handler is best-effort.
    }
  }

  void stop() {
    _startRetryTimer?.cancel();
    _sessionReconcileTimer?.cancel();
    _sessionReconcileTimer = null;
    _clockSub?.cancel();
    _clockSub = null;
    _connectivitySub?.cancel();
    _connectivitySub = null;
    for (final entity in _entities) {
      entity.dispose();
    }
    _entities.clear();
    _uid = null;
    _lastSeenRevision = 0;
    _clockSeeded = false;
    SyncCostGate.liveSyncOwnsReconnect = false;
    // Keep SyncSignalService.writerToken across start()/stop() rewires so a
    // bump from sync-service initialize() is still recognized as ours.
  }

  // ───────────────────────── lifecycle ─────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final allowPulls = LiveSyncPolicy.allowsPulls(state);
    // Persist pull cursors when leaving the interactive state so the next
    // cold start can incremental-sync instead of re-downloading everything.
    if (!allowPulls && _interactive) {
      unawaited(SyncBootstrap.persistCursorsFromServices());
    }
    final becameInteractive = allowPulls && !_interactive;
    _interactive = allowPulls;
    if (!becameInteractive || _uid == null) return;
    final now = DateTime.now();
    if (!SyncCostPolicy.allowResumeOrReconnectWave(
      lastWaveAt: _lastSoftWave,
      now: now,
      minGap: LiveSyncPolicy.resumeDebounce,
    )) {
      return;
    }
    _lastSoftWave = now;
    unawaited(_softRefreshWave(reason: 'lifecycle'));
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (!online) {
      _wasOffline = true;
      return;
    }
    if (!_wasOffline || _uid == null) return;
    _wasOffline = false;
    final now = DateTime.now();
    if (!SyncCostPolicy.allowResumeOrReconnectWave(
      lastWaveAt: _lastSoftWave,
      now: now,
      minGap: LiveSyncPolicy.resumeDebounce,
    )) {
      debugPrint('[LiveSync] Network restored - reconnect wave skipped (gap)');
      return;
    }
    _lastSoftWave = now;
    debugPrint('[LiveSync] Network restored - soft refreshing watched entities');
    unawaited(_softRefreshWave(reason: 'reconnect'));
  }

  /// Resume / reconnect: pull watched entities with per-entity gaps.
  /// No count reconcile here — that runs on remote clock dirty targets and the
  /// rare session watched-only pass (avoids multi-collection count storms).
  Future<void> _softRefreshWave({required String reason}) async {
    if (_uid == null) return;
    debugPrint('[LiveSync] Soft refresh ($reason)');
    if (_watched.isNotEmpty) {
      await _refreshWatched(
        minGap: LiveSyncPolicy.resumePullMinGap,
        scheduleReconcile: false,
      );
    } else {
      // Shell not mounted yet — skip a 10-collection storm; start() and
      // watchScreen will pull once entities are registered.
      debugPrint('[LiveSync] Soft refresh skipped (nothing watched yet)');
    }
  }

  // ───────────────────────── remote → local (screens) ─────────────────────────

  /// Registers the entities (e.g. `customers`, `bills`) that the calling screen
  /// shows. While registered, a remote `syncMeta/clock` bump refreshes the
  /// intersection of watched + dirty entities. Opening a screen still forces
  /// one light pull (rate limited). Returns the unregister callback.
  VoidCallback watchScreen(Set<String> entityNames) {
    for (final name in entityNames) {
      _watched[name] = (_watched[name] ?? 0) + 1;
    }
    // Opening a screen shows fresh data right away (rate limited).
    unawaited(
      _refreshWatched(
        minGap: LiveSyncPolicy.screenOpenMinGap,
        scheduleReconcile: false,
      ),
    );

    var released = false;
    return () {
      if (released) return;
      released = true;
      for (final name in entityNames) {
        final left = (_watched[name] ?? 1) - 1;
        if (left <= 0) {
          _watched.remove(name);
        } else {
          _watched[name] = left;
        }
      }
    };
  }

  /// Single-doc listener on `users/{ownerId}/syncMeta/clock` — never on data
  /// collections. Cheaper than polling every watched collection every 30s.
  void _attachClockListener() {
    _clockSub?.cancel();
    _clockSub = null;
    _clockSeeded = false;
    _lastSeenRevision = 0;
    final stream = SyncSignalService.instance.clockSnapshots();
    if (stream == null) {
      debugPrint('[LiveSync] No owner id yet — syncMeta clock not attached');
      return;
    }
    _clockSub = stream.listen(
      _onClockSnapshot,
      onError: (Object e) {
        debugPrint('[LiveSync] syncMeta clock listener error: $e');
      },
    );
  }

  void _onClockSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (_uid == null || !_interactive) return;
    // Firestore delivered a clock snapshot → cloud is reachable. Clear a
    // false "poor network" yellow when dns.google fails but sync works.
    NetworkStatusService.instance.markReachableFromSync();
    final data = snap.data();
    final rev = SyncSignalPolicy.parseRevision(data?['revision']);
    if (!_clockSeeded) {
      // First event is the current clock — remember it; do not thrash pulls
      // (screen-open / start already kicked a refresh when watched).
      _clockSeeded = true;
      _lastSeenRevision = rev;
      return;
    }

    final writer = data?['writerToken']?.toString();
    final shouldPull = SyncSignalPolicy.shouldPullCollections(
      incomingRevision: rev,
      lastSeenRevision: _lastSeenRevision,
      writerToken: writer,
      localWriterToken: SyncSignalService.instance.writerToken,
    );
    _lastSeenRevision = rev > _lastSeenRevision ? rev : _lastSeenRevision;
    if (!shouldPull) return;

    final dirty = SyncSignalPolicy.parseDirtyEntities(data);
    final targets = SyncSignalPolicy.entitiesToRefresh(
      watched: _watched.keys.toSet(),
      dirtyFromClock: dirty,
    );
    if (targets.isEmpty) {
      // Nothing registered yet (e.g. splash) — still remember revision.
      return;
    }
    debugPrint(
      '[LiveSync] Remote clock rev=$rev dirty=$dirty → refresh $targets',
    );
    unawaited(_refreshEntitiesByName(targets, scheduleReconcile: true));
  }

  /// Pulls [entityNames] right away, e.g. when the user switches tab. Each
  /// entity is skipped if it was refreshed less than [minGap] ago, so quick tab
  /// changes do not repeat the same queries.
  Future<void> refreshNow(
    Set<String> entityNames, {
    Duration minGap = LiveSyncPolicy.tabSwitchMinGap,
  }) async {
    if (_uid == null || !_interactive || entityNames.isEmpty) return;
    final now = DateTime.now();
    final targets = [
      for (final entity in _entities)
        if (entityNames.contains(entity.name) &&
            (entity.lastRefresh == null ||
                now.difference(entity.lastRefresh!) >= minGap))
          entity,
    ];
    await _refreshEntities(targets, scheduleReconcile: false);
  }

  Future<void> _refreshWatched({
    Duration? minGap,
    bool scheduleReconcile = false,
  }) async {
    if (_uid == null || !_interactive || _watched.isEmpty) return;
    final now = DateTime.now();
    if (minGap != null &&
        _lastScreenRefresh != null &&
        now.difference(_lastScreenRefresh!) < minGap) {
      return;
    }
    _lastScreenRefresh = now;

    final gap = minGap ?? LiveSyncPolicy.screenOpenMinGap;
    await _refreshEntities(
      [
        for (final entity in _entities)
          if (_watched.containsKey(entity.name) &&
              (entity.lastRefresh == null ||
                  now.difference(entity.lastRefresh!) >= gap))
            entity,
      ],
      scheduleReconcile: scheduleReconcile,
    );
  }

  Future<void> _refreshEntitiesByName(
    Set<String> names, {
    bool scheduleReconcile = false,
  }) async {
    if (names.isEmpty) return;
    await _refreshEntities(
      [
        for (final entity in _entities)
          if (names.contains(entity.name)) entity,
      ],
      scheduleReconcile: scheduleReconcile,
    );
  }

  Future<void> _refreshEntities(
    List<_LiveEntity> targets, {
    bool scheduleReconcile = false,
  }) async {
    if (targets.isEmpty) return;
    final stamp = DateTime.now();
    for (final entity in targets) {
      entity.lastRefresh = stamp;
      unawaited(_runSync(entity));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    // count() reconcile only after remote clock bumps (not every tab/screen).
    if (!scheduleReconcile) return;
    Timer(const Duration(seconds: 5), () {
      for (final entity in targets) {
        if (_uid == null) return;
        unawaited(_reconcile(entity));
      }
    });
  }

  // ───────────────────────── local → remote ─────────────────────────

  void _attachLocalWatcher(_LiveEntity entity) {
    final db = LocalDatabase.instance.db;
    entity.tableSub = db
        .tableUpdates(TableUpdateQuery.onTable(entity.tableOf(db)))
        .listen((_) => _onLocalWrite(entity));
  }

  void _onLocalWrite(_LiveEntity entity) {
    // Writes made by the sync itself (marking synced / importing) must not
    // re-trigger a sync. User writes during a sync are queued via [rerun] and
    // also re-checked for pending rows in _afterSync.
    if (entity.isSyncing()) {
      entity.rerun = true;
      return;
    }
    entity.retries = 0;
    entity.localTimer?.cancel();
    entity.localTimer = Timer(
      LiveSyncPolicy.localPushDebounce,
      () => unawaited(_pushIfPending(entity)),
    );
  }

  Future<void> _pushIfPending(_LiveEntity entity) async {
    if (_uid == null) return;
    if (entity.isSyncing()) {
      // Debounced push fired while a sync was still running — do not drop it.
      entity.rerun = true;
      return;
    }
    try {
      if (await entity.pending() <= 0) return;
    } catch (_) {
      return;
    }
    await _runSync(entity);
  }

  // ───────────────────────── sync plumbing ─────────────────────────

  Future<void> _runSync(_LiveEntity entity) async {
    if (_uid == null) return;
    if (entity.isSyncing()) {
      // Something changed while a sync was running: run once more afterwards.
      entity.rerun = true;
      return;
    }
    try {
      await entity.sync();
    } catch (e) {
      debugPrint('[LiveSync] ${entity.name} sync error: $e');
    }
  }

  void _attachServiceListener(_LiveEntity entity) {
    void onNotify() {
      final syncing = entity.isSyncing();
      if (syncing) {
        entity.wasSyncing = true;
      } else if (entity.wasSyncing) {
        entity.wasSyncing = false;
        unawaited(_afterSync(entity));
      }
    }

    entity.serviceListenable.addListener(onNotify);
    entity.detachService = () => entity.serviceListenable.removeListener(onNotify);
  }

  Future<void> _afterSync(_LiveEntity entity) async {
    if (_uid == null) return;
    if (entity.rerun) {
      entity.rerun = false;
      entity.retryTimer?.cancel();
      entity.retryTimer = Timer(
        const Duration(milliseconds: 300),
        () => unawaited(_runSync(entity)),
      );
      return;
    }
    int pending;
    try {
      pending = await entity.pending();
    } catch (_) {
      return;
    }
    if (pending <= 0) {
      entity.retries = 0;
      return;
    }
    // Local changes are still unsynced (offline, error, or edited mid-sync).
    final delay = entity.retries < _retryBackoff.length
        ? _retryBackoff[entity.retries++]
        : _slowRetry;
    entity.retryTimer?.cancel();
    entity.retryTimer = Timer(delay, () => unawaited(_pushIfPending(entity)));
  }

  // ───────────────────────── deletes made elsewhere ─────────────────────────

  /// Count-reconcile only collections currently registered by open screens /
  /// the home shell. Masters heal when their tab opens or clock marks them dirty.
  Future<void> _reconcileWatched({bool force = false}) async {
    if (_uid == null || _watched.isEmpty) return;
    final names = _watched.keys.toSet();
    for (final entity in List<_LiveEntity>.of(_entities)) {
      if (_uid == null) return;
      if (!names.contains(entity.name)) continue;
      await _reconcile(entity, force: force);
    }
  }

  /// Cheap check: compares the server document count with the local number of
  /// server-linked rows. Only when the server has FEWER documents (something
  /// was deleted on another device) do we list ids and remove local orphans.
  Future<void> _reconcile(_LiveEntity entity, {bool force = false}) async {
    final uid = _uid;
    if (uid == null || entity.reconciling) return;
    final now = DateTime.now();
    final minGap = force
        ? LiveSyncPolicy.resumePullMinGap
        : LiveSyncPolicy.reconcileMinGap;
    if (entity.lastCountCheck != null &&
        now.difference(entity.lastCountCheck!) < minGap) {
      return;
    }
    entity.reconciling = true;
    entity.lastCountCheck = now;
    try {
      // Employees sync the owner's data (same path as the sync API services);
      // counting their own empty folder would delete local rows.
      final ownerId = TenantContext.dataOwnerIdOrNull ?? uid;
      final col = FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .collection(entity.collection);
      final aggregate = await col.count().get();
      final serverCount = aggregate.count;
      if (serverCount == null) return;

      final db = LocalDatabase.instance.db;
      final countRow = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM ${entity.table} WHERE ${entity.liveWhere}',
          )
          .getSingle();
      final localCount = countRow.read<int>('c');

      if (serverCount == localCount) {
        entity.idFetchBackoff = 1;
        return;
      }
      if (serverCount > localCount) {
        // Missing locally: try incremental first. Only wipe the cursor when
        // the gap looks stale (empty-device / ISO vs Timestamp miss) — and
        // rate-limit full-collection invalidation to stop cost storms.
        final wipeCursor = SyncCostPolicy.shouldInvalidateCursorForCountGap(
          lastCursorInvalidateAt: entity.lastCursorInvalidate,
          now: now,
          minGap: LiveSyncPolicy.cursorInvalidateMinGap,
        );
        if (wipeCursor) {
          entity.lastCursorInvalidate = now;
          entity.invalidateCursor?.call();
        }
        unawaited(_runSync(entity));
        return;
      }

      // Server has fewer documents than we hold => deleted on another device.
      final minGap = Duration(minutes: 5 * entity.idFetchBackoff);
      if (!force &&
          entity.lastIdFetch != null &&
          now.difference(entity.lastIdFetch!) < minGap) {
        return;
      }
      entity.lastIdFetch = now;

      final snapshot = await col.get(const GetOptions(source: Source.server));
      if (snapshot.docs.length != serverCount) return; // changed meanwhile
      final serverIds = snapshot.docs.map((d) => d.id).toSet();

      final localRows = await db
          .customSelect(
            'SELECT id, server_id FROM ${entity.table} '
            'WHERE ${entity.syncedWhere}',
          )
          .get();
      final orphanIds = <int>[
        for (final row in localRows)
          if (!serverIds.contains(row.read<String>('server_id')))
            row.read<int>('id'),
      ];

      if (orphanIds.isEmpty) {
        // Mismatch is benign (e.g. duplicates); back off so we do not re-list
        // the whole collection on every check.
        entity.idFetchBackoff = (entity.idFetchBackoff * 2).clamp(1, 72).toInt();
        return;
      }
      final limit = localRows.length ~/ 2 > 20 ? localRows.length ~/ 2 : 20;
      if (orphanIds.length > limit) {
        debugPrint(
          '[LiveSync] ${entity.name}: refusing to remove ${orphanIds.length} '
          'of ${localRows.length} rows (safety limit)',
        );
        entity.idFetchBackoff = (entity.idFetchBackoff * 2).clamp(1, 72).toInt();
        return;
      }

      const chunkSize = 400;
      for (var i = 0; i < orphanIds.length; i += chunkSize) {
        final chunk = orphanIds.sublist(
          i,
          i + chunkSize > orphanIds.length ? orphanIds.length : i + chunkSize,
        );
        final placeholders = List.filled(chunk.length, '?').join(',');
        await db.customUpdate(
          'DELETE FROM ${entity.table} WHERE id IN ($placeholders)',
          variables: [for (final id in chunk) Variable.withInt(id)],
          updates: {entity.tableOf(db)},
          updateKind: UpdateKind.delete,
        );
      }
      entity.idFetchBackoff = 1;
      debugPrint(
        '[LiveSync] ${entity.name}: removed ${orphanIds.length} record(s) '
        'deleted on another device',
      );
      DashboardRefreshService.instance.notifyDataChanged(entity.changeType);
    } catch (e) {
      debugPrint('[LiveSync] ${entity.name} reconcile skipped: $e');
    } finally {
      entity.reconciling = false;
    }
  }

  // ───────────────────────── registry ─────────────────────────

  static const String _liveByStatus = 'server_id IS NOT NULL AND sync_status != 2';
  static const String _syncedByStatus = 'server_id IS NOT NULL AND sync_status = 3';

  List<_LiveEntity> _buildEntities() {
    return [
      _LiveEntity(
        name: 'customers',
        collection: 'customers',
        table: 'customers',
        liveWhere: 'server_id IS NOT NULL AND is_deleted = 0',
        syncedWhere:
            'server_id IS NOT NULL AND is_synced = 1 AND is_deleted = 0',
        tableOf: (db) => db.customerRecords,
        serviceListenable: CustomerSyncService.instance,
        isSyncing: () => CustomerSyncService.instance.isSyncing,
        sync: () => CustomerSyncService.instance.syncNow(),
        pending: () => CustomerSyncService.instance.getPendingSyncCount(),
        invalidateCursor: CustomerSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.customer,
      ),
      _LiveEntity(
        name: 'customer_transactions',
        collection: 'customer_transactions',
        table: 'customer_transactions',
        cursorField: 'createdAt',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.customerTransactionRecords,
        serviceListenable: CustomerTransactionSyncService.instance,
        isSyncing: () => CustomerTransactionSyncService.instance.isSyncing,
        sync: () => CustomerTransactionSyncService.instance.syncNow(),
        pending: () =>
            CustomerTransactionSyncService.instance.getPendingSyncCount(),
        invalidateCursor:
            CustomerTransactionSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.customer,
      ),
      _LiveEntity(
        name: 'suppliers',
        collection: 'suppliers',
        table: 'suppliers',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.supplierRecords,
        serviceListenable: SupplierSyncService.instance,
        isSyncing: () => SupplierSyncService.instance.isSyncing,
        sync: () => SupplierSyncService.instance.syncNow(),
        pending: () => SupplierSyncService.instance.getPendingSyncCount(),
        invalidateCursor: SupplierSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.supplier,
      ),
      _LiveEntity(
        name: 'supplier_transactions',
        collection: 'supplier_transactions',
        table: 'supplier_transactions',
        cursorField: 'createdAt',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.supplierTransactionRecords,
        serviceListenable: SupplierTransactionSyncService.instance,
        isSyncing: () => SupplierTransactionSyncService.instance.isSyncing,
        sync: () => SupplierTransactionSyncService.instance.syncNow(),
        pending: () =>
            SupplierTransactionSyncService.instance.getPendingSyncCount(),
        invalidateCursor:
            SupplierTransactionSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.supplier,
      ),
      _LiveEntity(
        name: 'companies',
        collection: 'companies',
        table: 'companies',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.companyRecords,
        serviceListenable: CompanySyncService.instance,
        isSyncing: () => CompanySyncService.instance.isSyncing,
        sync: () => CompanySyncService.instance.syncNow(),
        pending: () => CompanySyncService.instance.getPendingSyncCount(),
        invalidateCursor: CompanySyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.company,
      ),
      _LiveEntity(
        name: 'products',
        collection: 'products',
        table: 'products',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.productRecords,
        serviceListenable: ProductSyncService.instance,
        isSyncing: () => ProductSyncService.instance.isSyncing,
        sync: () => ProductSyncService.instance.syncNow(),
        pending: () => ProductSyncService.instance.getPendingSyncCount(),
        invalidateCursor: ProductSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.product,
      ),
      _LiveEntity(
        name: 'purchases',
        collection: 'purchases',
        table: 'purchases',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.purchaseRecords,
        serviceListenable: PurchaseSyncService.instance,
        isSyncing: () => PurchaseSyncService.instance.isSyncing,
        sync: () => PurchaseSyncService.instance.syncNow(),
        pending: () => PurchaseSyncService.instance.getPendingSyncCount(),
        invalidateCursor: PurchaseSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.purchase,
      ),
      _LiveEntity(
        name: 'purchaseBatches',
        collection: 'purchaseBatches',
        table: 'purchase_batches',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.purchaseBatchRecords,
        serviceListenable: PurchaseBatchSyncService.instance,
        isSyncing: () => PurchaseBatchSyncService.instance.isSyncing,
        sync: () => PurchaseBatchSyncService.instance.syncNow(),
        pending: () => PurchaseBatchSyncService.instance.getPendingSyncCount(),
        invalidateCursor:
            PurchaseBatchSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.purchase,
      ),
      _LiveEntity(
        name: 'bills',
        collection: 'bills',
        table: 'bills',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.billRecords,
        serviceListenable: BillSyncService.instance,
        isSyncing: () => BillSyncService.instance.isSyncing,
        sync: () => BillSyncService.instance.syncNow(),
        pending: () => BillSyncService.instance.getPendingSyncCount(),
        invalidateCursor: BillSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.bill,
      ),
      _LiveEntity(
        name: 'eventOrders',
        collection: 'eventOrders',
        table: 'event_orders',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.eventOrderRecords,
        serviceListenable: EventOrderSyncService.instance,
        isSyncing: () => EventOrderSyncService.instance.isSyncing,
        sync: () => EventOrderSyncService.instance.syncNow(),
        pending: () => EventOrderSyncService.instance.getPendingSyncCount(),
        invalidateCursor: EventOrderSyncService.instance.invalidatePullCursor,
        changeType: DataChangeType.eventOrder,
      ),
      _LiveEntity(
        name: 'expenses',
        collection: 'expenses',
        table: 'expenses',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.expenseRecords,
        serviceListenable: ExpenseSyncService.instance,
        isSyncing: () => ExpenseSyncService.instance.isSyncing,
        sync: () => ExpenseSyncService.instance.syncNow(),
        pending: () async =>
            (await ExpenseOfflineController.instance.getPendingSyncExpenses())
                .length,
        invalidateCursor: ExpenseSyncService.instance.invalidatePullCursor,
        changeType: null,
      ),
      _LiveEntity(
        name: 'salary_slips',
        collection: 'salary_slips',
        table: 'salary_slips',
        liveWhere: _liveByStatus,
        syncedWhere: _syncedByStatus,
        tableOf: (db) => db.salarySlipRecords,
        serviceListenable: SalarySlipSyncService.instance,
        isSyncing: () => SalarySlipSyncService.instance.isSyncing,
        sync: () => SalarySlipSyncService.instance.syncNow(),
        pending: () async =>
            (await SalarySlipOfflineController.instance.getPendingSync()).length,
        invalidateCursor: SalarySlipSyncService.instance.invalidatePullCursor,
        changeType: null,
      ),
    ];
  }
}

class _LiveEntity {
  _LiveEntity({
    required this.name,
    required this.collection,
    required this.table,
    required this.liveWhere,
    required this.syncedWhere,
    required this.tableOf,
    required this.serviceListenable,
    required this.isSyncing,
    required Future<Object?> Function() sync,
    required this.pending,
    required this.changeType,
    this.invalidateCursor,
    this.cursorField = 'updatedAt',
  }) : _sync = sync;

  final String name;
  final String collection;
  final String table;

  /// Firestore field used as the change cursor.
  final String cursorField;

  /// SQL predicate: rows linked to a server document and not pending delete.
  final String liveWhere;

  /// SQL predicate: rows linked to a server document with nothing to push.
  final String syncedWhere;

  final TableInfo Function(AppDatabase db) tableOf;
  final Listenable serviceListenable;
  final bool Function() isSyncing;
  final Future<Object?> Function() _sync;
  final Future<int> Function() pending;
  final VoidCallback? invalidateCursor;
  final DataChangeType? changeType;

  Future<void> sync() async {
    await _sync();
  }

  // Mutable runtime state.
  StreamSubscription<dynamic>? tableSub;
  VoidCallback? detachService;
  Timer? localTimer;
  Timer? retryTimer;
  int retries = 0;
  bool wasSyncing = false;
  bool rerun = false;
  bool reconciling = false;
  DateTime? lastCountCheck;
  DateTime? lastRefresh;
  DateTime? lastIdFetch;
  DateTime? lastCursorInvalidate;
  int idFetchBackoff = 1;

  void dispose() {
    tableSub?.cancel();
    tableSub = null;
    detachService?.call();
    detachService = null;
    localTimer?.cancel();
    retryTimer?.cancel();
  }
}
