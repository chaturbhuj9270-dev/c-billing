import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../data/services/purchase_return_service.dart';
import '../../domain/entities/purchase_return.dart';
import 'package:c_billing/common_widgets/app_tab_bar.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/glass_icon_fab.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart';
import 'package:c_billing/features/purchase_return/presentation/pages/return_cart_session_page.dart';
import 'package:c_billing/features/purchase_return/presentation/widgets/purchase_return_table.dart';

// Lets the desktop shell header start a return.
class PurchaseReturnScreenActions {
  static VoidCallback? start;
}

/// Purchase Return: New Return (supplier pick → return cart) | Return History.
class PurchaseReturnScreen extends StatefulWidget {
  final bool isEmbedded;

  const PurchaseReturnScreen({super.key, this.isEmbedded = false});

  @override
  State<PurchaseReturnScreen> createState() => _PurchaseReturnScreenState();
}

class _PurchaseReturnScreenState extends State<PurchaseReturnScreen>
    with SingleTickerProviderStateMixin {
  late AppLocalizations _localizations;
  late TabController _tabController;
  final _service = PurchaseReturnService.instance;
  final _sessionManager = SessionManager();

  List<PurchaseReturn> _returnHistory = [];
  bool _isLoadingHistory = false;
  bool _historyLoadInFlight = false;
  bool _historyLoadedOnce = false;

  StreamSubscription<void>? _purchaseReturnRefreshSub;

  @override
  void initState() {
    super.initState();
    PurchaseReturnScreenActions.start = _startReturnCart;
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      // TabController fires twice (indexIsChanging + settled); only load when settled.
      if (_tabController.indexIsChanging) return;
      if (mounted) setState(() {}); // refresh FAB visibility per tab
      if (_tabController.index == 1 && !_historyLoadedOnce) {
        _loadReturnHistory();
      }
    });
    // Only purchase-return events — LiveSync product/purchase streams were
    // re-triggering a full-page loader in a continuous loop.
    _purchaseReturnRefreshSub = DashboardRefreshService
        .instance.onPurchaseReturnChanged
        .listen((_) {
      if (!mounted) return;
      _loadReturnHistory(silent: _historyLoadedOnce);
    });
  }

  Future<void> _startReturnCart() async {
    final supplier = await PurchaseSupplierPickSheet.show(context);
    if (supplier == null || !mounted) return;
    final ok = await showAppPage<bool>(
      context,
      ReturnCartSessionPage(supplier: supplier),
    );
    if (ok == true && mounted) {
      _loadReturnHistory(silent: _historyLoadedOnce);
      if (_tabController.index != 1) {
        _tabController.animateTo(1);
      }
    }
  }

  @override
  void dispose() {
    // A newer page may already have taken the button over.
    if (PurchaseReturnScreenActions.start == _startReturnCart) {
      PurchaseReturnScreenActions.start = null;
    }
    _purchaseReturnRefreshSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  /// [silent] skips the full-page loader so background refresh does not flash.
  Future<void> _loadReturnHistory({bool silent = false}) async {
    if (_historyLoadInFlight) return;
    _historyLoadInFlight = true;
    final showLoader = !silent || !_historyLoadedOnce;
    if (showLoader && mounted) {
      setState(() => _isLoadingHistory = true);
    }
    try {
      final history = await _service.getReturnHistory();
      if (mounted) {
        setState(() {
          _returnHistory = history;
          _isLoadingHistory = false;
          _historyLoadedOnce = true;
        });
      }
    } catch (e) {
      debugPrint('[PurchaseReturn] Load history error: $e');
      if (mounted) setState(() => _isLoadingHistory = false);
    } finally {
      _historyLoadInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    _sessionManager.resetSession();
    final showStartFab = _tabController.index == 0 &&
        !(widget.isEmbedded && DesktopCanvas.isDesktopPlatform);
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: showStartFab
          ? GlassIconFab(
              tooltip: _localizations.startPurchaseReturn,
              onPressed: _startReturnCart,
            )
          : null,
      body: Column(
        children: [
          if (!widget.isEmbedded)
            AppTopBar(
              title: _localizations.purchaseReturn,
              subtitle: _localizations.returnStockToSupplier,
            ),
          AppTabBar(
            controller: _tabController,
            tabs: [
              Tab(text: _localizations.newReturn),
              Tab(text: _localizations.returnHistory),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildNewReturnTab(), _buildHistoryTab()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewReturnTab() {
    final action = AppColors.action(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 88),
        child: RepaintBoundary(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: action.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.undo_rounded, size: 40, color: AppColors.actionBright(context)),
            ),
            const SizedBox(height: 20),
            Text(
              _localizations.startPurchaseReturn,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _localizations.selectSupplierToReturn,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                height: 1.35,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        )),
      ),
    );
  }

  Future<void> _refreshHistory() => PullToRefresh.syncAndReload(
    entities: const {'purchases', 'purchaseBatches', 'products'},
    reload: () => _loadReturnHistory(silent: true),
  );

  Widget _buildHistoryTab() {
    if (DesktopCanvas.wide(context)) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: PurchaseReturnTable(
          returns: _returnHistory,
          isLoading: _isLoadingHistory,
          localizations: _localizations,
          onRefresh: _refreshHistory,
        ),
      );
    }

    if (_isLoadingHistory) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.accent(context)),
      );
    }
    if (_returnHistory.isEmpty) {
      return PullToRefresh(
        onRefresh: _refreshHistory,
        child: PullToRefresh.scrollableEmpty(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    Icons.history,
                    size: 48,
                    color: AppColors.accentSoft(context, 0.3),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _localizations.noReturnsYet,
                  style: AppTextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Poppins',
                    color: AppColors.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _localizations.processFirstReturn,
                  style: AppTextStyle(
                    fontSize: 13,
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PullToRefresh(
      onRefresh: _refreshHistory,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.all(16),
        itemCount: _returnHistory.length,
        itemBuilder: (_, i) => _buildHistoryCard(_returnHistory[i]),
      ),
    );
  }

  Widget _buildHistoryCard(PurchaseReturn ret) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context, 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.keyboard_return_rounded,
                  color: AppColors.accent(context),
                  size: 18,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ret.supplierName,
                      style: AppTextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        fontFamily: 'Poppins',
                        color: AppColors.accent(context),
                      ),
                    ),
                    Text(
                      DateFormat('dd MMM yyyy').format(ret.returnDate),
                      style: AppTextStyle(
                        fontSize: 11,
                        color: AppColors.mutedText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    MoneyFormat.rupee(ret.totalAmount),
                    style: AppTextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      fontFamily: 'Poppins',
                      color: AppColors.accent(context),
                    ),
                  ),
                  _buildMiniTag(
                    '${ret.totalItems} items',
                    AppTheme.blue50,
                    AppTheme.blue700,
                  ),
                ],
              ),
            ],
          ),
          if (ret.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.scaffold(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.comment_outlined,
                    size: 14,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ret.reason,
                      style: AppTextStyle(
                        fontSize: 12,
                        fontFamily: 'Poppins',
                        color: AppColors.secondaryText(context),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (ret.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...ret.items
                .take(3)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Text(
                          '• ${item.productName}',
                          style: AppTextStyle(
                            fontSize: 12,
                            fontFamily: 'Poppins',
                            color: AppColors.secondaryText(context),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${item.quantity} × ${MoneyFormat.rupee(item.rate)}',
                          style: AppTextStyle(
                            fontSize: 11,
                            fontFamily: 'Poppins',
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (ret.items.length > 3)
              Text(
                '+${ret.items.length - 3} more items',
                style: AppTextStyle(
                  fontSize: 11,
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                  fontStyle: FontStyle.italic,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniTag(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: AppTextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
          color: fg,
        ),
      ),
    );
  }
}
