import 'package:flutter/widgets.dart';

import 'live_sync_service.dart';

/// Keeps a screen's data fresh while it is open.
///
/// While the screen is mounted, the entities returned by [liveRefreshEntities]
/// are registered with [LiveSyncService.watchScreen]. Collection pulls run
/// when the shop `syncMeta/clock` advances (another device wrote), plus one
/// light pull when the screen opens. The screen keeps reading from the local
/// database, so it updates through its existing streams. Nothing runs when
/// the screen is closed. There is no blind multi-collection timer.
///
/// Entity names: customers, customer_transactions, suppliers,
/// supplier_transactions, companies, products, purchases, purchaseBatches,
/// bills, eventOrders, expenses.
///
/// Usage:
/// ```dart
/// class _MyPageState extends State<MyPage> with LiveRefreshMixin<MyPage> {
///   @override
///   Set<String> get liveRefreshEntities => const {'customers'};
/// }
/// ```
mixin LiveRefreshMixin<T extends StatefulWidget> on State<T> {
  Set<String> get liveRefreshEntities;

  VoidCallback? _releaseLiveRefresh;

  @override
  void initState() {
    super.initState();
    _releaseLiveRefresh = LiveSyncService.instance.watchScreen(
      liveRefreshEntities,
    );
  }

  @override
  void dispose() {
    _releaseLiveRefresh?.call();
    _releaseLiveRefresh = null;
    super.dispose();
  }
}
