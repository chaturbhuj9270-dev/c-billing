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
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/app_tab_bar.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart';
import 'package:c_billing/features/purchase_return/presentation/pages/return_cart_session_page.dart';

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

  final List<StreamSubscription<void>> _refreshSubscriptions = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 1 && _returnHistory.isEmpty) {
        _loadReturnHistory();
      }
    });
    _listenForInventoryChanges();
  }

  void _listenForInventoryChanges() {
    final refresh = DashboardRefreshService.instance;
    for (final stream in [
      refresh.onPurchaseReturnChanged,
      refresh.onPurchaseChanged,
      refresh.onProductChanged,
    ]) {
      _refreshSubscriptions.add(
        stream.listen((_) {
          if (!mounted) return;
          _loadReturnHistory();
        }),
      );
    }
  }

  Future<void> _startReturnCart() async {
    final supplier = await PurchaseSupplierPickSheet.show(context);
    if (supplier == null || !mounted) return;
    final ok = await showAppPage<bool>(
      context,
      ReturnCartSessionPage(supplier: supplier),
    );
    if (ok == true && mounted) {
      _loadReturnHistory();
    }
  }

  @override
  void dispose() {
    for (final subscription in _refreshSubscriptions) {
      subscription.cancel();
    }
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadReturnHistory() async {
    setState(() => _isLoadingHistory = true);
    try {
      final history = await _service.getReturnHistory();
      if (mounted) {
        setState(() {
          _returnHistory = history;
          _isLoadingHistory = false;
        });
      }
    } catch (e) {
      debugPrint('[PurchaseReturn] Load history error: $e');
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    _sessionManager.resetSession();
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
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
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: action.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.undo_rounded, size: 40, color: action),
            ),
            const SizedBox(height: 20),
            Text(
              _localizations.startPurchaseReturn,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _localizations.selectSupplierToReturn,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 13,
                height: 1.35,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 24),
            AppPillButton(
              label: _localizations.startPurchaseReturn,
              icon: Icons.play_arrow_rounded,
              expanded: true,
              onPressed: _startReturnCart,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_isLoadingHistory) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.accent(context)),
      );
    }
    if (_returnHistory.isEmpty) {
      return PullToRefresh(
        onRefresh: () => PullToRefresh.syncAndReload(
          entities: const {'purchases', 'purchaseBatches', 'products'},
          reload: _loadReturnHistory,
        ),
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Literata',
                    color: AppTheme.grey700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _localizations.processFirstReturn,
                  style: TextStyle(
                    fontSize: 13,
                    fontFamily: 'Literata',
                    color: AppTheme.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PullToRefresh(
      onRefresh: () => PullToRefresh.syncAndReload(
        entities: const {'purchases', 'purchaseBatches', 'products'},
        reload: _loadReturnHistory,
      ),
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
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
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
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        fontFamily: 'Literata',
                        color: AppColors.accent(context),
                      ),
                    ),
                    Text(
                      DateFormat('dd MMM yyyy').format(ret.returnDate),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.grey600,
                        fontFamily: 'Literata',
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
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      fontFamily: 'Literata',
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
                    color: AppTheme.grey,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ret.reason,
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'Literata',
                        color: AppTheme.grey700,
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
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: 'Literata',
                            color: AppTheme.grey700,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${item.quantity} × ${MoneyFormat.rupee(item.rate)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'Literata',
                            color: AppTheme.grey600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (ret.items.length > 3)
              Text(
                '+${ret.items.length - 3} more items',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'Literata',
                  color: AppTheme.grey,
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
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFamily: 'Literata',
          color: fg,
        ),
      ),
    );
  }
}
