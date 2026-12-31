import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/dashboard_ui_refresh_policy.dart';
import '../../../../core/services/live_refresh_mixin.dart';
import '../../../../core/services/live_sync_policy.dart';
import '../../../../core/services/live_sync_service.dart';
import 'package:intl/intl.dart';
import '../../../customer/presentation/pages/enhanced_customer_page.dart';
import '../../../customer/presentation/widgets/customer_filter_widget.dart';
import '../../../inventory_management/presentation/pages/enhanced_purchase_screen.dart';
import '../../../inventory_management/presentation/pages/product_settings_page.dart';
import '../../../inventory_management/presentation/pages/purchase_settings_page.dart';
import '../../../inventory_management/presentation/pages/purchase_report_settings_page.dart';
import '../../../inventory_management/presentation/pages/stock_report_settings_page.dart';
import '../../../billing/presentation/pages/billing_page.dart';
import '../../../billing/presentation/pages/bills_list_page.dart';
import '../../../company/presentation/pages/enhanced_company_page.dart';
import '../../../event_order/presentation/pages/event_order_list_page.dart';
import '../../../inventory_management/presentation/pages/barcode_generator_page.dart';
import '../../../gst/presentation/pages/gst_module_page.dart';
import '../../../inventory_management/presentation/pages/enhanced_product_page.dart';
import '../../../purchase_return/presentation/pages/purchase_return_screen.dart';
import '../../../quotation/presentation/pages/quotation_list_page.dart';
import '../../../supplier/presentation/pages/enhanced_supplier_page.dart';
import '../../../billing/presentation/pages/bill_settings_page.dart';
import '../../../billing/presentation/pages/bill_report_settings_page.dart';
import '../../../availability/presentation/pages/availability_page.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/repositories/dashboard_repository_interface.dart';
import '../../data/repositories/dashboard_offline_repository.dart';
import '../cubit/optimized_dashboard_cubit.dart';
import '../cubit/optimized_dashboard_state.dart';
import '../widgets/sales_analysis_chart.dart';
import '../widgets/shimmer_widgets.dart';
import '../widgets/web_side_menu.dart';
import 'package:c_billing/core/ui/owner_settings_gate.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'flyout_menu.dart';
import 'profile_page.dart';
import 'web_shell.dart';
import '../../../authentication/presentation/pages/change_password_page.dart';
import '../../../expense/domain/expense_math.dart';
import '../../../expense/presentation/pages/expenses_page.dart';
import '../../../shop/presentation/pages/shop_details_page.dart';
import '../../../../common_widgets/action_menu.dart';
import '../../../../common_widgets/app_top_bar.dart';
import '../../../../common_widgets/web_page_heading.dart';
import '../../../../common_widgets/glassy_bottom_nav_bar.dart';
import '../../../../common_widgets/glass_bevel_frame.dart';
import '../../../../common_widgets/network_status_dot.dart';
import '../../../../common_widgets/range_calendar_sheet.dart';
import '../../../../common_widgets/quick_actions_overlay.dart';
import '../../../../core/services/network_status_policy.dart';
import '../../../../core/services/network_status_service.dart';
import '../../../../core/services/theme_service.dart';
import '../../../../core/access/access_control_service.dart';
import '../../../../core/notifications/app_notifications.dart';
import '../../../../core/notifications/notification_gateway.dart';
import '../../../../core/notifications/notification_settings_page.dart';
import '../../../app_tour/app_tour.dart';
import '../../../app_tour/tour_catalog.dart';
import '../../../employee/presentation/pages/employees_page.dart';
import '../../../reports/presentation/pages/unified_reports_page.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/shell_backdrop.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/app_motion.dart';

// High-performance dashboard page with cache-first loading Renders instantly with cached data, updates smoothly when fresh data arrives
class OptimizedDashboardPage extends StatelessWidget {
  const OptimizedDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        // Cache paints immediately. Fresh totals and table watches start when
        // Home is shown, so the default Billing tab is not blocked by them.
        return OptimizedDashboardCubit();
      },
      child: const _OptimizedDashboardView(),
    );
  }
}

class _OptimizedDashboardView extends StatefulWidget {
  const _OptimizedDashboardView();

  @override
  State<_OptimizedDashboardView> createState() =>
      _OptimizedDashboardViewState();
}

/// Keeps a form at a readable width on a wide desktop window.
class _WebFormWidth extends StatelessWidget {
  const _WebFormWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: child,
    ),
  );
}

class _InsightTone {
  final Color accent;
  final List<Color> fill;
  final List<Color> tileFill;
  final Color title;
  final Color muted;
  final Color surface;
  final Color line;

  const _InsightTone({
    required this.accent,
    required this.fill,
    required this.tileFill,
    required this.title,
    required this.muted,
    required this.surface,
    required this.line,
  });
}

class _OptimizedDashboardViewState extends State<_OptimizedDashboardView>
    with TickerProviderStateMixin, LiveRefreshMixin<_OptimizedDashboardView> {
  /// Home does not continuously register [LiveSyncPolicy.shellWatchEntities]
  /// for clock-driven pulls — that rebuilt cards every few seconds. Pull-to-
  /// refresh and tab enter pull that set (and [_tabEntities]) instead.
  @override
  Set<String> get liveRefreshEntities => const <String>{};

  int _selectedIndex = AccessControlService.instance.canAccessShellIndex(2)
      ? 2
      : AccessControlService.instance.firstAllowedShellIndex();
  /// Manual left nav collapse for web/desktop (false = follow width auto-expand).
  bool _sideNavUserCollapsed = false;

  /// Collapsible right insights panel on the desktop dashboard.
  bool _insightsPanelCollapsed = false;
  late SessionManager _sessionManager;
  late AppLocalizations _localizations;

  // Animation controllers
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  final ScrollController _dashboardScrollController = ScrollController(
    keepScrollOffset: false,
  );

  // Real data for quick insights (using offline repository for consistency)
  final DashboardOfflineRepository _repository =
      DashboardOfflineRepository.instance;
  List<Map<String, dynamic>> _topProducts = [];
  List<Map<String, dynamic>> _pendingPayments = [];
  List<Map<String, dynamic>> _lowStockItems = [];
  List<Map<String, dynamic>> _upcomingEvents = [];
  int _topProductsTotal = 0;
  int _pendingPaymentsTotal = 0;
  int _lowStockTotal = 0;
  int _upcomingEventsTotal = 0;
  bool _expandableReloadQueued = false;
  bool _expandableReloadForce = false;
  Future<void>? _expandableLoadFuture;
  DateTime? _lastExpandableReloadAt;
  static const int _insightPreviewLimit = 5;
  static const int _insightFetchCap = 10000;

  /// Bumped when insight/sales data is reloaded so the chart refreshes.
  int _salesChartReloadToken = 0;

  // Dashboard refresh subscription
  StreamSubscription<void>? _refreshSubscription;
  Timer? _notificationTimer;
  Timer? _welcomeTimer;

  /// Open section without the menu; the app tour looks for its buttons here.
  final GlobalKey _sectionKey = GlobalKey();
  late final TourHost _tourHost = TourHost(
    screen: () => context,
    section: () => _sectionKey.currentContext,
    select: (index) {
      if (!DesktopCanvas.isDesktopPlatform && index > WebShell.purchase) {
        return false;
      }
      _navigateToPage(index);
      return true;
    },
    page: _tourPage,
    openMenu: _openFlyoutMenu,
  );

  @override
  void initState() {
    super.initState();
    _sessionManager = SessionManager();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );

    // Listen for language changes
    LanguageService.instance.addListener(_onLanguageChanged);

    // Listen for dashboard refresh events (when data changes in other pages)
    _refreshSubscription = DashboardRefreshService.instance.onRefreshNeeded
        .listen((_) {
          _onDataChanged();
        });

    // Fade animation for content
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    if (DesktopCanvas.isDesktopPlatform) {
      WebShell.register((index) {
        if (!mounted) return;
        if (!AccessControlService.instance.canAccessShellIndex(index)) {
          GlassyToast.show(context, 'Access not allowed for this module', kind: GlassyToastKind.warning);
          return;
        }
        setState(() => _selectedIndex = index);
        _refreshTabData(index);
        unawaited(AppTour.instance.visited(index));
      });
    }
    AppTour.instance.attach(_tourHost);
    _welcomeTimer = Timer(
      const Duration(milliseconds: 900),
      AppTour.instance.welcome,
    );

    if (_selectedIndex == WebShell.dashboard) {
      _ensureDashboardReady(forceInsights: false);
    }

    if (AppNotifications.isSupported) {
      _notificationTimer = Timer(const Duration(seconds: 2), _startNotifications);
    }
  }

  // After the first screen is up, so opening the app stays fast.
  Future<void> _startNotifications() async {
    await AppNotifications.instance.start(_openFromNotification);
    try {
      if (!await AppNotifications.instance.shouldAsk()) return;
    } catch (e) {
      debugPrint('[OptimizedDashboardPage] Notification check failed: $e');
      return;
    }
    // Never on top of a page or sheet that is in use; asked next time instead.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    await showNotificationPrompt(context);
  }

  // Opens on top, so an unfinished bill below stays as it is.
  void _openFromNotification(String payload) {
    if (!mounted) return;
    showAppPage(
      context,
      OwnerSettingsGate(
        child: payload == stockPayload
            ? const AvailabilityPage()
            : TourPage.wrap(WebShell.events, const EventOrderListPage()),
      ),
    );
  }

  /// Same pages as the quick actions and the account menu open on a phone.
  Widget? _tourPage(int index) {
    final Widget? page = switch (index) {
      WebShell.invoices => const BillsListPage(),
      WebShell.products => const EnhancedProductPage(),
      WebShell.suppliers => const EnhancedSupplierPage(),
      WebShell.companies => const EnhancedCompanyPage(),
      WebShell.purchaseReturn => const PurchaseReturnScreen(),
      WebShell.events => const EventOrderListPage(),
      WebShell.quotations => const QuotationListPage(),
      WebShell.barcode => const BarcodeGeneratorPage(),
      WebShell.expenses => const ExpensesPage(),
      WebShell.shop => const ShopDetailsPage(),
      WebShell.employees => const EmployeesPage(),
      WebShell.reports => const UnifiedReportsPage(),
      WebShell.gst => const GstModulePage(),
      _ => null,
    };
    return page == null ? null : OwnerSettingsGate(child: page);
  }

  void _ensureDashboardReady({required bool forceInsights}) {
    unawaited(context.read<OptimizedDashboardCubit>().initialize());
    unawaited(_loadExpandableSectionData(force: forceInsights));
  }

  // Called when data changes in other pages (customers, suppliers, etc.)
  void _onDataChanged() {
    if (!mounted || _selectedIndex != WebShell.dashboard) return;
    // Cubit handles its own refresh via DashboardRefreshService subscription.
    // Quick insights: rate-limited so home does not rebuild every few seconds.
    _loadExpandableSectionData(force: false);
  }

  void _onLanguageChanged() {
    if (mounted) {
      setState(() {
        _localizations = AppLocalizations.of(
          LanguageService.instance.currentLanguage,
        );
      });
    }
  }

  // Load data for all expandable sections in parallel.
  // Callers (pull-to-refresh / tab enter) pass force:true. Background
  // DashboardRefreshService noise is rate-limited.
  Future<void> _loadExpandableSectionData({bool force = false}) {
    if (force) _expandableReloadForce = true;

    final allow = DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
      now: DateTime.now(),
      lastAppliedAt: _lastExpandableReloadAt,
      force: force || _expandableReloadForce,
    );
    if (!allow) {
      return Future<void>.value();
    }

    if (_expandableLoadFuture != null) {
      _expandableReloadQueued = true;
      if (force) _expandableReloadForce = true;
      return _expandableLoadFuture!;
    }

    late final Future<void> future;
    future = () async {
      if (!mounted) return;
      final runForced = _expandableReloadForce;
      _expandableReloadForce = false;

      try {
        // High fetch cap so badge totals match the same source as the list.
        // Detail sheet still shows a short preview.
        final results = await Future.wait([
          _repository.getTopSellingProducts(limit: _insightFetchCap),
          _repository.getCustomersWithPendingBalance(limit: _insightFetchCap),
          _repository.getLowStockProducts(limit: _insightFetchCap),
          _repository.getUpcomingEvents(limit: _insightFetchCap),
        ]);

        if (!mounted) return;
        setState(() {
          _topProductsTotal = results[0].length;
          _pendingPaymentsTotal = results[1].length;
          _lowStockTotal = results[2].length;
          _upcomingEventsTotal = results[3].length;
          _topProducts = results[0].take(_insightPreviewLimit).toList();
          _pendingPayments = results[1].take(_insightPreviewLimit).toList();
          _lowStockItems = results[2].take(_insightPreviewLimit).toList();
          _upcomingEvents = results[3].take(_insightPreviewLimit).toList();
          _salesChartReloadToken++;
        });
        _lastExpandableReloadAt = DateTime.now();
      } catch (e, stackTrace) {
        debugPrint(
          '[OptimizedDashboardPage] Error loading expandable data: $e',
        );
        debugPrint('[OptimizedDashboardPage] Stack trace: $stackTrace');
      } finally {
        if (identical(_expandableLoadFuture, future)) {
          _expandableLoadFuture = null;
        }
        if (_expandableReloadQueued && mounted) {
          _expandableReloadQueued = false;
          await _loadExpandableSectionData(force: runForced);
        }
      }
    }();

    _expandableLoadFuture = future;
    return future;
  }

  @override
  void dispose() {
    if (DesktopCanvas.isDesktopPlatform) WebShell.register(null);
    _refreshSubscription?.cancel();
    _notificationTimer?.cancel();
    _welcomeTimer?.cancel();
    AppTour.instance.detach(_tourHost);
    AppNotifications.instance.detach(_openFromNotification);
    LanguageService.instance.removeListener(_onLanguageChanged);
    _fadeController.dispose();
    _dashboardScrollController.dispose();
    super.dispose();
  }

  void _resetSessionTimer() {
    _sessionManager.resetSession();
  }

  String _getPageTitle() {
    switch (_selectedIndex) {
      case 0:
        return _localizations.dashboard;
      case 1:
        return _localizations.customers;
      case 2:
        return _localizations.billing;
      case 3:
        return _localizations.availability;
      case 4:
        return _localizations.purchase;
      default:
        return _localizations.appName;
    }
  }

  String _getPageSubtitle() {
    switch (_selectedIndex) {
      case 0:
        return _localizations.businessOverview;
      case 1:
        return _localizations.manageCustomers;
      case 2:
        return _localizations.generateInvoice;
      case 3:
        return _localizations.stockAvailability;
      case 4:
        return _localizations.trackPurchases;
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    _resetSessionTimer();
    if (DesktopCanvas.isDesktopPlatform) return _buildWebShell();
    final isWide = MediaQuery.of(context).size.width >= 800;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showExitConfirmationDialog(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold(context),
        body: Stack(
          children: [
            Column(
              key: _sectionKey,
              children: [
                // Common header for all tabs
                _buildCommonHeader(),
                // Tab content with optional side nav
                Expanded(
                  child: isWide
                      ? Row(
                          children: [
                            _buildDesktopSideNav(),
                            Expanded(child: _buildTabContent()),
                          ],
                        )
                      : _buildTabContent(),
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: isWide ? null : _buildBottomNavBar(),
      ),
    );
  }

  Widget _buildWebShell() {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _showExitConfirmationDialog(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold(context),
        body: ShellBackdrop(
          child: Row(
            children: [
              _buildWebSideMenu(),
              Expanded(
                child: KeyedSubtree(
                  key: _sectionKey,
                  child: _buildWebContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  final List<Widget?> _webPanes = List<Widget?>.filled(WebShell.count, null);
  /// Mobile/tablet bottom-nav panes (indices 0..4). Lazy like [_webPanes] so a
  /// layout error on Stock cannot freeze every other tab via IndexedStack.
  final List<Widget?> _mobilePanes = List<Widget?>.filled(5, null);

  int _lastMobilePane = 0;

  bool _webChildOpen = false;
  late final WebShellRouteObserver _webRouteObserver = WebShellRouteObserver(
    _onWebRouteChanged,
  );

  void _onWebRouteChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final open = WebShell.navigatorKey.currentState?.canPop() ?? false;
      if (open != _webChildOpen) setState(() => _webChildOpen = open);
    });
  }

  Widget _buildWebContent() {
    // Rebuild the dashboard pane every time so language / theme listeners
    // update labels. Other panes stay cached for snappy tab switches.
    if (_selectedIndex == WebShell.dashboard) {
      _webPanes[WebShell.dashboard] = _dashboardPane();
    } else {
      _webPanes[_selectedIndex] ??= _gatedPane(_selectedIndex);
    }
    // Only the selected page is laid out. IndexedStack still lays out every visited page, so one page's layout error freezes every other screen on its last frame (the loading shimmer).
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < WebShell.count; i++)
          Offstage(
            offstage: i != _selectedIndex,
            child: PaneEntrance(
              active: i == _selectedIndex,
              from: const Offset(0, 0.02),
              child: TickerMode(
                enabled: i == _selectedIndex,
                child: _webPanes[i] ?? const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A wide bill draws its own heading beside the bill summary.
        if (!_webChildOpen &&
            !(_selectedIndex == WebShell.billing && DesktopCanvas.wide(context)))
          _buildWebScreenTitle(),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShellPageArea(child: stack),
              // Pushed pages sit above the section. The root route stays transparent so the section underneath remains visible.
              Offstage(
                offstage: !_webChildOpen,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    pageTransitionsTheme: const PageTransitionsTheme(
                      builders: {
                        TargetPlatform.android: InstantPageTransitionsBuilder(),
                        TargetPlatform.iOS: InstantPageTransitionsBuilder(),
                        TargetPlatform.macOS: InstantPageTransitionsBuilder(),
                        TargetPlatform.linux: InstantPageTransitionsBuilder(),
                        TargetPlatform.windows: InstantPageTransitionsBuilder(),
                        TargetPlatform.fuchsia: InstantPageTransitionsBuilder(),
                      },
                    ),
                  ),
                  child: Navigator(
                    key: WebShell.navigatorKey,
                    observers: [_webRouteObserver],
                    onGenerateRoute: (settings) {
                      return PageRouteBuilder<void>(
                        settings: settings,
                        opaque: false,
                        pageBuilder: (_, _, _) => const SizedBox.shrink(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWebScreenTitle() {
    final headerAction = _webHeaderAction();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
      child: WebPageHeading(
        title: _webScreenTitle(),
        subtitle: _webScreenSubtitle(),
        actions: [
          ..._webPageTools(_selectedIndex),
          if (headerAction != null) ...[
            const SizedBox(width: 12),
            headerAction,
          ],
        ],
      ),
    );
  }

  Widget? _webHeaderAction() {
    switch (_selectedIndex) {
      case WebShell.customers:
        return AppPillButton(
          label: _localizations.addCustomer,
          icon: Icons.add,
          onPressed: () => CustomerScreenActions.add?.call(),
        );
      case WebShell.purchase:
        return AppPillButton(
          label: _localizations.addPurchase,
          icon: Icons.add,
          onPressed: () => PurchaseScreenActions.add?.call(),
        );
      case WebShell.products:
        return AppPillButton(
          label: _localizations.addProduct,
          icon: Icons.add,
          onPressed: () => ProductScreenActions.add?.call(),
        );
      case WebShell.suppliers:
        return AppPillButton(
          label: _localizations.addSupplier,
          icon: Icons.add,
          onPressed: () => SupplierScreenActions.add?.call(),
        );
      case WebShell.companies:
        return AppPillButton(
          label: _localizations.addCompany,
          icon: Icons.add,
          onPressed: () => CompanyScreenActions.add?.call(),
        );
      case WebShell.purchaseReturn:
        return AppPillButton(
          label: _localizations.startPurchaseReturn,
          icon: Icons.add,
          onPressed: () => PurchaseReturnScreenActions.start?.call(),
        );
      case WebShell.events:
        return AppPillButton(
          label: _localizations.newOrder,
          icon: Icons.add,
          onPressed: () => EventOrderScreenActions.add?.call(),
        );
      case WebShell.quotations:
        return AppPillButton(
          label: _localizations.newQuotation,
          icon: Icons.add,
          onPressed: () => QuotationScreenActions.add?.call(),
        );
      case WebShell.expenses:
        return AppPillButton(
          label: _localizations.addExpense,
          icon: Icons.add,
          onPressed: () => ExpenseScreenActions.add?.call(),
        );
      case WebShell.employees:
        return AppPillButton(
          label: _localizations.addEmployee,
          icon: Icons.person_add_alt_1_rounded,
          onPressed: () => EmployeeScreenActions.add?.call(),
        );
      default:
        return null;
    }
  }

  String _webScreenTitle() {
    switch (_selectedIndex) {
      case WebShell.dashboard:
        return _localizations.dashboard;
      case WebShell.customers:
        return _localizations.customers;
      case WebShell.billing:
        return _localizations.billing;
      case WebShell.availability:
        return _localizations.availability;
      case WebShell.purchase:
        return _localizations.purchase;
      case WebShell.invoices:
        return _localizations.invoices;
      case WebShell.products:
        return _localizations.products;
      case WebShell.suppliers:
        return _localizations.suppliers;
      case WebShell.companies:
        return _localizations.companies;
      case WebShell.purchaseReturn:
        return _localizations.purchaseReturn;
      case WebShell.events:
        return _localizations.orders;
      case WebShell.quotations:
        return _localizations.quotations;
      case WebShell.barcode:
        return _localizations.barcode;
      case WebShell.expenses:
        return _localizations.dashExpenses;
      case WebShell.shop:
        return _localizations.shopDetails;
      case WebShell.profile:
        return _localizations.myProfile;
      case WebShell.password:
        return _localizations.changePasswordTitle;
      case WebShell.employees:
        return _localizations.employees;
      case WebShell.reports:
        return _localizations.businessReports;
      case WebShell.gst:
        return _localizations.gstModuleTitle;
      default:
        return 'Billing';
    }
  }

  String _webScreenSubtitle() {
    switch (_selectedIndex) {
      case WebShell.dashboard:
        return _localizations.businessOverview;
      case WebShell.customers:
        return _localizations.manageCustomers;
      case WebShell.billing:
        return _localizations.generateInvoice;
      case WebShell.availability:
        return _localizations.stockAvailability;
      case WebShell.purchase:
        return _localizations.trackPurchases;
      case WebShell.events:
        return _localizations.manageYourEventsAndOrders;
      case WebShell.employees:
        return _localizations.manageStaffAccess;
      case WebShell.reports:
        return _localizations.reportsForEveryModule;
      case WebShell.gst:
        return _localizations.gstModuleSubtitle;
      default:
        return '';
    }
  }

  /// Billing is the first screen after sign-in. It loads its own GST setting
  /// and uses no units or product columns, so it does not wait.
  Widget _gatedPane(int index) => index == WebShell.billing
      ? _createWebPane(index)
      : OwnerSettingsGate(child: _createWebPane(index));

  Widget _createWebPane(int index) {
    switch (index) {
      case WebShell.dashboard:
        return _dashboardPane();
      case WebShell.customers:
        return const EnhancedCustomerPage(isEmbedded: true);
      case WebShell.billing:
        return BillingPage(
          isEmbedded: true,
          headingTools: () => _webPageTools(WebShell.billing),
        );
      case WebShell.availability:
        return AvailabilityPage(isEmbedded: true);
      case WebShell.purchase:
        return EnhancedPurchaseScreen(isEmbedded: true);
      case WebShell.invoices:
        return const BillsListPage(isEmbedded: true);
      case WebShell.products:
        return const EnhancedProductPage(isEmbedded: true);
      case WebShell.suppliers:
        return const EnhancedSupplierPage(isEmbedded: true);
      case WebShell.companies:
        return const EnhancedCompanyPage(isEmbedded: true);
      case WebShell.purchaseReturn:
        return const PurchaseReturnScreen(isEmbedded: true);
      case WebShell.events:
        return const EventOrderListPage(isEmbedded: true);
      case WebShell.quotations:
        return const QuotationListPage(isEmbedded: true);
      case WebShell.barcode:
        return const BarcodeGeneratorPage(isEmbedded: true);
      case WebShell.expenses:
        return const ExpensesPage(isEmbedded: true);
      case WebShell.shop:
        return const ShopDetailsPage(isEmbedded: true);
      case WebShell.profile:
        return const _WebFormWidth(child: ProfilePage(isEmbedded: true));
      case WebShell.password:
        return const _WebFormWidth(child: ChangePasswordPage(isEmbedded: true));
      case WebShell.employees:
        return const EmployeesPage(isEmbedded: true);
      case WebShell.reports:
        return const UnifiedReportsPage(isEmbedded: true);
      case WebShell.gst:
        return const GstModulePage(isEmbedded: true);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _dashboardPane() {
    return BlocBuilder<OptimizedDashboardCubit, OptimizedDashboardState>(
      builder: (context, state) {
        return FadeTransition(
          opacity: _fadeAnimation,
          child: RefreshIndicator(
            onRefresh: () async {
              // Light one-shot sync for home entities, then re-read local cards.
              final cubit = context.read<OptimizedDashboardCubit>();
              await LiveSyncService.instance.refreshNow(
                LiveSyncPolicy.shellWatchEntities,
                minGap: Duration.zero,
              );
              if (!mounted) return;
              await cubit.initialize();
              await cubit.refresh(force: true);
              await _loadExpandableSectionData(force: true);
            },
            color: AppColors.accent(context),
            child: _buildContent(state),
          ),
        );
      },
    );
  }

  Widget _buildTabContent() {
    // Same pattern as [_buildWebContent]: only create visited panes, and do not
    // use IndexedStack (it layouts every child every frame — a Stock ExpansionTile
    // FlutterError then freezes all tabs on their last frame).
    final index = _selectedIndex.clamp(0, 4);
    // A tab further right comes in from the right, and the other way round.
    final from = Offset(index < _lastMobilePane ? -0.06 : 0.06, 0);
    _lastMobilePane = index;
    if (index == WebShell.dashboard) {
      _mobilePanes[WebShell.dashboard] = _dashboardPane();
    } else {
      _mobilePanes[index] ??= _gatedPane(index);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < 5; i++)
          Offstage(
            offstage: i != index,
            child: PaneEntrance(
              active: i == index,
              from: from,
              child: TickerMode(
                enabled: i == index,
                child: _mobilePanes[i] ?? const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }

  // Tablet side navigation rail
  Widget _buildDesktopSideNav() {
    final wideEnough = MediaQuery.of(context).size.width >= 900;
    // Auto-expand on wide screens unless the user collapsed the rail.
    final isExpanded = wideEnough && !_sideNavUserCollapsed;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: isExpanded ? 220 : 72,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final (index, icon, label) in [
                  (0, Icons.dashboard_rounded, _localizations.dashboard),
                  (1, Icons.people_rounded, _localizations.customers),
                  (2, Icons.receipt_long_rounded, _localizations.billing),
                  (3, Icons.event_available_rounded, _localizations.availability),
                  (4, Icons.shopping_cart_rounded, _localizations.purchase),
                ])
                  if (AccessControlService.instance.canAccessShellIndex(index))
                    _buildSideNavItem(index, icon, label, isExpanded),
              ],
            ),
          ),
          if (wideEnough)
            _buildSideNavItem(
              -2,
              isExpanded
                  ? Icons.keyboard_double_arrow_left_rounded
                  : Icons.keyboard_double_arrow_right_rounded,
              isExpanded ? 'Collapse' : 'Expand',
              isExpanded,
              onTap: () => setState(
                () => _sideNavUserCollapsed = !_sideNavUserCollapsed,
              ),
            ),
          _buildSideNavItem(
            -1,
            Icons.menu_rounded,
            'Menu',
            isExpanded,
            onTap: _openFlyoutMenu,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  /// Menu of the web and desktop app, grouped by what the shop is doing.
  Widget _buildWebSideMenu() {
    final access = AccessControlService.instance;
    List<WebMenuItem> allowed(List<WebMenuItem> items) => [
      for (final item in items)
        if (item.index == WebShell.employees
            ? access.isOwner
            : access.canAccessShellIndex(item.index))
          item,
    ];
    final t = _localizations;
    // The bill needs the room, so a smaller window shows icons only.
    final canExpand = MediaQuery.sizeOf(context).width >= 1100;
    final expanded = canExpand && !_sideNavUserCollapsed;
    final name = access.accountName;
    return WebSideMenu(
      appName: t.appName,
      expanded: expanded,
      onToggle: canExpand
          ? () => setState(() => _sideNavUserCollapsed = !_sideNavUserCollapsed)
          : null,
      toggleTooltip: expanded ? t.collapseMenu : t.expandMenu,
      accountName: name.isNotEmpty ? name : t.profile,
      accountTooltip: t.accountMenu,
      onAccount: _openFlyoutMenu,
      selectedIndex: _selectedIndex,
      onSelect: _navigateToPage,
      sections: [
        WebMenuSection(
          '',
          allowed([
            WebMenuItem(
              WebShell.dashboard,
              Icons.dashboard_outlined,
              t.dashboard,
            ),
          ]),
        ),
        WebMenuSection(
          t.sales,
          allowed([
            WebMenuItem(
              WebShell.billing,
              Icons.receipt_outlined,
              t.billing,
            ),
            WebMenuItem(
              WebShell.invoices,
              Icons.description_outlined,
              t.invoices,
            ),
            WebMenuItem(
              WebShell.quotations,
              Icons.chat_outlined,
              t.quotations,
            ),
            WebMenuItem(
              WebShell.events,
              Icons.assignment_turned_in_outlined,
              t.orders,
            ),
            WebMenuItem(
              WebShell.customers,
              Icons.people_outline_rounded,
              t.customers,
            ),
          ]),
        ),
        WebMenuSection(
          t.inventory,
          allowed([
            WebMenuItem(
              WebShell.products,
              Icons.inventory_2_outlined,
              t.products,
            ),
            WebMenuItem(
              WebShell.availability,
              CupertinoIcons.cube_box,
              t.availability,
            ),
            WebMenuItem(WebShell.barcode, CupertinoIcons.barcode, t.barcode),
          ]),
        ),
        WebMenuSection(
          t.navPurchasing,
          allowed([
            WebMenuItem(
              WebShell.purchase,
              Icons.shopping_cart_outlined,
              t.purchase,
            ),
            WebMenuItem(
              WebShell.purchaseReturn,
              Icons.undo_rounded,
              t.purchaseReturn,
            ),
            WebMenuItem(
              WebShell.suppliers,
              Icons.local_shipping_outlined,
              t.suppliers,
            ),
            WebMenuItem(
              WebShell.companies,
              Icons.business_outlined,
              t.companies,
            ),
          ]),
        ),
        WebMenuSection(
          t.navBusiness,
          allowed([
            WebMenuItem(
              WebShell.expenses,
              Icons.account_balance_wallet_outlined,
              t.dashExpenses,
            ),
            WebMenuItem(
              WebShell.reports,
              Icons.bar_chart_rounded,
              t.businessReports,
            ),
            WebMenuItem(
              WebShell.gst,
              Icons.account_balance_outlined,
              t.gstModuleTitle,
            ),
            WebMenuItem(
              WebShell.employees,
              Icons.badge_outlined,
              t.employees,
            ),
          ]),
        ),
      ],
    );
  }

  Widget _buildSideNavItem(
    int index,
    IconData icon,
    String label,
    bool isExpanded, {
    VoidCallback? onTap,
  }) {
    final isSelected = index >= 0 && _selectedIndex == index;
    final color = isSelected
        ? AppTheme.white
        : AppColors.secondaryText(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          onTap: onTap ?? () => _navigateToPage(index),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(
              horizontal: isExpanded ? 16 : 0,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              gradient: isSelected
                  ? LinearGradient(
                      colors: AppColors.headerGradient(context),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: isSelected ? null : AppTheme.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: AppColors.accentSoft(context, 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: isExpanded
                ? Row(
                    children: [
                      Icon(icon, color: color, size: 22),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle(
                            color: color,
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Tooltip(
                      message: label,
                      child: Icon(icon, color: color, size: 24),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _showExitConfirmationDialog(BuildContext context) async {
    final shouldExit = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.exit_to_app,
                color: AppColors.accent(context),
                size: 24,
              ),
            ),
            SizedBox(width: 12),
            Text(
              _localizations.exitApp,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.accent(context),
              ),
            ),
          ],
        ),
        content: Text(
          _localizations.exitAppConfirm,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.primaryText(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              _localizations.cancel,
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                color: AppTheme.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.action(context),
              foregroundColor: AppTheme.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              _localizations.exit,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (shouldExit == true && context.mounted) {
      // Clear session and exit the app properly
      SessionManager().endSession();
      SystemNavigator.pop();
    }
  }

  /// Download and settings of the open section, shown in its heading.
  List<Widget> _webPageTools(int section) {
    final tools = <Widget>[];

    void add(IconData icon, String label, VoidCallback onTap) {
      tools.add(
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: label,
            child: AppTopBar.action(icon: icon, onTap: onTap),
          ),
        ),
      );
    }

    if (section == WebShell.billing ||
        section == WebShell.availability ||
        section == WebShell.purchase) {
      add(Icons.file_download_outlined, _localizations.downloadAction, () {
        if (section == WebShell.billing) {
          _navigateToPage(WebShell.invoices);
        } else if (section == WebShell.availability) {
          AvailabilityScreenActions.download();
        } else {
          PurchaseScreenActions.download();
        }
      });
    }
    if (section == WebShell.billing ||
        section == WebShell.purchase) {
      add(Icons.tune_rounded, _localizations.settings, () async {
        if (section == WebShell.billing) {
          final result = await WebShell.push<bool>(
            const OwnerSettingsGate(child: BillSettingsPage()),
          );
          if (result == true && mounted) setState(() {});
        } else {
          await WebShell.push(
            const OwnerSettingsGate(child: PurchaseSettingsPage()),
          );
          if (mounted) setState(() {});
        }
      });
    }
    if (section == WebShell.billing ||
        section == WebShell.availability ||
        section == WebShell.purchase) {
      add(Icons.view_column_outlined, _localizations.reportSettings, () async {
        if (section == WebShell.billing) {
          await WebShell.push(const BillReportSettingsPage());
        } else if (section == WebShell.availability) {
          await WebShell.push(const StockReportSettingsPage());
        } else {
          await WebShell.push(const PurchaseReportSettingsPage());
        }
      });
    }
    if (section == WebShell.invoices) {
      add(
        Icons.description_outlined,
        _localizations.billReportAction,
        () => BillsScreenActions.report?.call(),
      );
      add(
        Icons.view_column_outlined,
        _localizations.reportSettings,
        () => WebShell.push(const BillReportSettingsPage()),
      );
    }
    if (section == WebShell.products) {
      add(
        CupertinoIcons.barcode,
        _localizations.barcode,
        () => WebShell.push(BarcodeGeneratorPage()),
      );
      add(
        Icons.tune_rounded,
        _localizations.settings,
        () => WebShell.push(const ProductSettingsPage()),
      );
    }
    final help = TourHelpButton.ofSection(section);
    if (help != null) {
      tools.add(Padding(padding: const EdgeInsets.only(left: 8), child: help));
    }
    return tools;
  }

  Widget _buildCommonHeader() {
    return AppTopBar(
      title: _getPageTitle(),
      subtitle: _getPageSubtitle(),
      showBack: false,
      onTitleTap: _openFlyoutMenu,
      leading: GestureDetector(
        onTap: _openFlyoutMenu,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.white.withValues(alpha: 0.2),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/app_logo.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(
                Icons.business,
                color: AppTheme.white,
                size: 20,
              ),
            ),
          ),
        ),
      ),
      actions: [
        // Wide / desktop has no bottom nav — same yellow network warning here.
        _buildNetworkStatusAction(),
        AppTopBar.action(
          icon: Icons.apps_rounded,
          onTap: () => showQuickActionsSheet(context),
        ),
        _buildHeaderMenu(),
      ],
    );
  }

  Widget _buildNetworkStatusAction() {
    NetworkStatusService.instance.ensureStarted();
    return ListenableBuilder(
      listenable: NetworkStatusService.instance,
      builder: (context, _) {
        final level = NetworkStatusService.instance.level;
        if (!NetworkStatusPolicy.showYellowDot(level)) {
          return const SizedBox.shrink();
        }
        final tip = level == NetworkIndicatorLevel.offline
            ? _localizations.networkLost
            : _localizations.poorNetwork;
        return Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Center(
            child: NetworkStatusDot(
              size: 10,
              tooltip: tip,
              semanticsLabel: tip,
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderMenu() {
    final tour = TourCatalog.byShellIndex(_selectedIndex);
    return ActionMenu(
      onExpandTap: (_selectedIndex == 2 ||
              _selectedIndex == 3 ||
              _selectedIndex == 4)
          ? () {
              final Widget page = _selectedIndex == 2
                  ? const BillingPage()
                  : _selectedIndex == 3
                  ? const AvailabilityPage()
                  : const EnhancedPurchaseScreen();
              showAppPage(context, OwnerSettingsGate(child: page));
            }
          : null,
      onDownloadTap: (_selectedIndex == 2 ||
              _selectedIndex == 3 ||
              _selectedIndex == 4)
          ? () {
              if (_selectedIndex == 2) {
                showAppPage(context, const BillsListPage());
              } else if (_selectedIndex == 3) {
                AvailabilityScreenActions.download();
              } else {
                PurchaseScreenActions.download();
              }
            }
          : null,
      onSettingsTap: (_selectedIndex == 2 || _selectedIndex == 4)
          ? () async {
              if (_selectedIndex == 2) {
                final result = await showAppPage(
                  context,
                  const BillSettingsPage(),
                );
                if (result == true && mounted) setState(() {});
              } else {
                await showAppPage(
                  context,
                  const PurchaseSettingsPage(),
                );
                if (mounted) setState(() {});
              }
            }
          : null,
      onReportSettingsTap:
          (_selectedIndex == 2 || _selectedIndex == 3 || _selectedIndex == 4)
          ? () async {
              if (_selectedIndex == 2) {
                await showAppPage(
                  context,
                  const BillReportSettingsPage(),
                );
              } else if (_selectedIndex == 3) {
                await showAppPage(
                  context,
                  const StockReportSettingsPage(),
                );
              } else {
                await showAppPage(
                  context,
                  const PurchaseReportSettingsPage(),
                );
              }
            }
          : null,
      onLanguageTap: _showLanguageDialog,
      onHelpTap: tour == null ? null : () => AppTour.instance.start(tour.id),
    );
  }

  void _showLanguageDialog() {
    final currentLanguage = LanguageService.instance.currentLanguage;
    showAppDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.amber900.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.language_rounded,
                color: AppTheme.amber900,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _localizations.selectLanguage,
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption('English', '🇺🇸', 'English', currentLanguage),
            const SizedBox(height: 8),
            _buildLanguageOption('Hindi', '🇮🇳', 'हिंदी', currentLanguage),
            const SizedBox(height: 8),
            _buildLanguageOption('Marathi', '🇮🇳', 'मराठी', currentLanguage),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(
    String language,
    String flag,
    String nativeName,
    String currentLanguage,
  ) {
    final isSelected = language == currentLanguage;
    return InkWell(
      onTap: () async {
        Navigator.of(context).pop();
        await LanguageService.instance.setLanguage(language);
        if (mounted) {
          GlassyToast.show(
            context,
            '${_localizations.languageChangedTo} $language',
          );
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.amber900.withValues(alpha: 0.1)
              : AppTheme.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppTheme.amber900
                : AppTheme.grey.withValues(alpha: 0.2),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    language,
                    style: AppTextStyle(
                      fontSize: 16,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      fontFamily: 'Poppins',
                      color: isSelected
                          ? AppTheme.amber900
                          : AppColors.primaryText(context),
                    ),
                  ),
                  Text(
                    nativeName,
                    style: AppTextStyle(
                      fontSize: 13,
                      color: AppColors.secondaryText(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppTheme.amber900,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: AppTheme.white, size: 16),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(OptimizedDashboardState state) {
    if (DesktopCanvas.isDesktopPlatform) return _buildWebDashboard(state);

    // Show shimmer only when we have absolutely no data
    if (!state.hasData && state is DashboardInitialState) {
      return const DashboardShimmerLoading();
    }

    // Get data (from ready state, error state with cache, or empty)
    final data = state.data ?? DashboardSummary.empty;
    final isRefreshing = state.isRefreshing;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: SingleChildScrollView(
      controller: _dashboardScrollController,
      primary: false,
      physics: const DashboardScrollPhysics(),
      padding: const EdgeInsets.all(20.0),
      // Scrolling only moves this layer; without it every card, shadow and
      // chart is painted again on each scroll frame.
      child: RepaintBoundary(
        child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width >= 800
                ? 1000
                : double.infinity,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFilterSection(state),
              const SizedBox(height: 28),
              _buildSectionHeader(
                title: _localizations.salesProfitAnalysis,
                subtitle: _getFilterLabel(state.params),
                icon: Icons.analytics_outlined,
              ),
              const SizedBox(height: 20),
              _buildMetricsRow(data, isRefreshing),
              const SizedBox(height: 16),
              SalesAnalysisChart(
                reloadToken: _salesChartReloadToken,
                compact: MediaQuery.of(context).size.width < 800,
              ),
              const SizedBox(height: 16),
              // Profit + Margin: side by side on desktop, stacked on mobile
              if (MediaQuery.of(context).size.width >= 800) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildProfitCard(data, isRefreshing)),
                    const SizedBox(width: 16),
                    Expanded(child: _buildMarginCard(data, isRefreshing)),
                  ],
                ),
              ] else ...[
                _buildProfitCard(data, isRefreshing),
                const SizedBox(height: 12),
                _buildMarginCard(data, isRefreshing),
              ],
              const SizedBox(height: 28),
              _buildSectionHeader(
                title: _localizations.inventoryPayments,
                subtitle: _localizations.liveStatus,
                icon: Icons.inventory_2_outlined,
              ),
              const SizedBox(height: 20),
              _buildInventoryCard(data, isRefreshing),
              const SizedBox(height: 28),
              // Quick Insights Section - Glassy Stats
              _buildSectionHeader(
                title: _localizations.quickInsights,
                subtitle: _localizations.atAGlance,
                icon: Icons.insights_outlined,
              ),
              const SizedBox(height: 16),
              // Quick Insights: 2x2 grid on desktop, stacked on mobile
              if (MediaQuery.of(context).size.width >= 800) ...[
                Row(
                  children: [
                    Expanded(
                      child: _buildGlassyStatRow(
                        title: _localizations.topProducts,
                        subtitle: _localizations.bestSellers,
                        count: _topProductsTotal,
                        icon: Icons.star_rounded,
                        gradientColors: const [
                          AppTheme.orange300,
                          AppTheme.orange,
                        ],
                        onTap: () => _showQuickInsightDetail(
                          _localizations.topProducts,
                          _topProducts,
                          'products',
                          totalCount: _topProductsTotal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildGlassyStatRow(
                        title: _localizations.pendingPayments,
                        subtitle: _localizations.awaitingPayment,
                        count: _pendingPaymentsTotal,
                        icon: Icons.pending_actions_rounded,
                        gradientColors: const [
                          AppTheme.error,
                          AppTheme.red600,
                        ],
                        onTap: () => _showQuickInsightDetail(
                          _localizations.pendingPayments,
                          _pendingPayments,
                          'pending',
                          totalCount: _pendingPaymentsTotal,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildGlassyStatRow(
                        title: _localizations.lowStockItems,
                        subtitle: _localizations.belowReorderLevel,
                        count: _lowStockTotal,
                        icon: Icons.shopping_cart_rounded,
                        gradientColors: const [
                          AppTheme.teal400,
                          AppTheme.teal600,
                        ],
                        onTap: () => _showQuickInsightDetail(
                          _localizations.lowStockItems,
                          _lowStockItems,
                          'lowstock',
                          totalCount: _lowStockTotal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildGlassyStatRow(
                        title: _localizations.upcomingEvents,
                        subtitle: _localizations.comingUp,
                        count: _upcomingEventsTotal,
                        icon: Icons.event_rounded,
                        gradientColors: const [
                          AppTheme.cyan,
                          AppTheme.cyan700,
                        ],
                        onTap: () => _showQuickInsightDetail(
                          _localizations.upcomingEvents,
                          _upcomingEvents,
                          'events',
                          totalCount: _upcomingEventsTotal,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                _buildGlassyStatRow(
                  title: _localizations.topProducts,
                  subtitle: _localizations.bestSellers,
                  count: _topProductsTotal,
                  icon: Icons.star_rounded,
                  gradientColors: const [AppTheme.orange300, AppTheme.orange],
                  onTap: () => _showQuickInsightDetail(
                    _localizations.topProducts,
                    _topProducts,
                    'products',
                    totalCount: _topProductsTotal,
                  ),
                ),
                const SizedBox(height: 10),
                _buildGlassyStatRow(
                  title: _localizations.pendingPayments,
                  subtitle: _localizations.awaitingPayment,
                  count: _pendingPaymentsTotal,
                  icon: Icons.pending_actions_rounded,
                  gradientColors: const [AppTheme.error, AppTheme.red600],
                  onTap: () => _showQuickInsightDetail(
                    _localizations.pendingPayments,
                    _pendingPayments,
                    'pending',
                    totalCount: _pendingPaymentsTotal,
                  ),
                ),
                const SizedBox(height: 10),
                _buildGlassyStatRow(
                  title: _localizations.lowStockItems,
                  subtitle: _localizations.belowReorderLevel,
                  count: _lowStockTotal,
                  icon: Icons.shopping_cart_rounded,
                  gradientColors: const [AppTheme.teal400, AppTheme.teal600],
                  onTap: () => _showQuickInsightDetail(
                    _localizations.lowStockItems,
                    _lowStockItems,
                    'lowstock',
                    totalCount: _lowStockTotal,
                  ),
                ),
                const SizedBox(height: 10),
                _buildGlassyStatRow(
                  title: _localizations.upcomingEvents,
                  subtitle: _localizations.comingUp,
                  count: _upcomingEventsTotal,
                  icon: Icons.event_rounded,
                  gradientColors: const [AppTheme.cyan, AppTheme.cyan700],
                  onTap: () => _showQuickInsightDetail(
                    _localizations.upcomingEvents,
                    _upcomingEvents,
                    'events',
                    totalCount: _upcomingEventsTotal,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              if (state is DashboardErrorState) _buildErrorBanner(state),
            ],
          ),
        ),
      ),
      ),
      ),
    );
  }

  Widget _buildWebDashboard(OptimizedDashboardState state) {
    if (!state.hasData && state is DashboardInitialState) {
      return const DashboardShimmerLoading();
    }

    final data = state.data ?? DashboardSummary.empty;
    final isRefreshing = state.isRefreshing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1100;
        final showInsights = wide && !_insightsPanelCollapsed;

        final mainColumn = SingleChildScrollView(
          controller: _dashboardScrollController,
          primary: false,
          physics: const DashboardScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            showInsights ? 16 : 24,
            28,
          ),
          child: RepaintBoundary(
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildWebFilterRow(state, showInsightsToggle: wide),
              const SizedBox(height: 22),
              Text(
                _localizations.salesProfitAnalysis,
                style: AppTextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Poppins',
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 16),
              _buildWebMetrics(data, isRefreshing, wide || constraints.maxWidth >= 760),
              const SizedBox(height: 16),
              SalesAnalysisChart(
                reloadToken: _salesChartReloadToken,
                compact: constraints.maxWidth < 760,
              ),
              const SizedBox(height: 16),
              if (wide || constraints.maxWidth >= 760)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _buildWebProfitCard(data),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: _buildWebStockCard(data),
                    ),
                  ],
                )
              else ...[
                _buildWebProfitCard(data),
                const SizedBox(height: 16),
                _buildWebStockCard(data),
              ],
              if (!wide) ...[
                const SizedBox(height: 22),
                Text(
                  _localizations.quickInsights,
                  style: AppTextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 12),
                _buildWebInsightsInline(),
              ],
              if (state is DashboardErrorState) ...[
                const SizedBox(height: 16),
                _buildErrorBanner(state),
              ],
            ],
          ),
          ),
        );

        if (!wide) return mainColumn;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: mainColumn),
            if (showInsights)
              _buildWebInsightsSidebar(data)
            else
              _buildInsightsCollapsedHandle(),
          ],
        );
      },
    );
  }

  Widget _buildInsightsCollapsedHandle() {
    return Padding(
      padding: const EdgeInsets.only(right: 10, top: 20, bottom: 20),
      child: Tooltip(
        message: 'Show insights',
        child: Material(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => setState(() => _insightsPanelCollapsed = false),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border(context)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.insights_outlined,
                    size: 18,
                    color: AppColors.actionBright(context),
                  ),
                  const SizedBox(height: 8),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: AppColors.mutedText(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWebInsightsSidebar(DashboardSummary data) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: 300,
      margin: const EdgeInsets.fromLTRB(0, 16, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
            child: Row(
              children: [
                Icon(
                  Icons.insights_outlined,
                  size: 18,
                  color: AppColors.actionBright(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _localizations.quickInsights,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Collapse insights',
                  child: IconButton(
                    onPressed: () =>
                        setState(() => _insightsPanelCollapsed = true),
                    icon: Icon(
                      Icons.keyboard_double_arrow_right_rounded,
                      size: 20,
                      color: AppColors.secondaryText(context),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(context)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              children: [
                _buildWebInsightTile(
                  title: _localizations.topProducts,
                  count: _topProductsTotal,
                  icon: Icons.star_rounded,
                  color: AppTheme.orange,
                  onTap: () => _showQuickInsightDetail(
                    _localizations.topProducts,
                    _topProducts,
                    'products',
                    totalCount: _topProductsTotal,
                  ),
                ),
                const SizedBox(height: 10),
                _buildWebInsightTile(
                  title: _localizations.pendingPayments,
                  count: _pendingPaymentsTotal,
                  icon: Icons.pending_actions_rounded,
                  color: AppTheme.toneRose,
                  onTap: () => _showQuickInsightDetail(
                    _localizations.pendingPayments,
                    _pendingPayments,
                    'pending',
                    totalCount: _pendingPaymentsTotal,
                  ),
                ),
                const SizedBox(height: 10),
                _buildWebInsightTile(
                  title: _localizations.lowStockItems,
                  count: _lowStockTotal > 0
                      ? _lowStockTotal
                      : data.lowStockCount,
                  icon: Icons.inventory_2_outlined,
                  color: AppTheme.teal600,
                  onTap: () => _showQuickInsightDetail(
                    _localizations.lowStockItems,
                    _lowStockItems,
                    'lowstock',
                    totalCount: _lowStockTotal > 0
                        ? _lowStockTotal
                        : data.lowStockCount,
                  ),
                ),
                const SizedBox(height: 10),
                _buildWebInsightTile(
                  title: _localizations.upcomingEvents,
                  count: _upcomingEvents.length,
                  icon: Icons.event_rounded,
                  color: AppTheme.blue600,
                  onTap: () => _showQuickInsightDetail(
                    _localizations.upcomingEvents,
                    _upcomingEvents,
                    'events',
                    totalCount: _upcomingEvents.length,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebInsightTile({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.chipFill(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.mutedText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWebInsightsInline() {
    return Column(
      children: [
        _buildGlassyStatRow(
          title: _localizations.topProducts,
          subtitle: _localizations.bestSellers,
          count: _topProductsTotal,
          icon: Icons.star_rounded,
          gradientColors: const [AppTheme.orange300, AppTheme.orange],
          onTap: () => _showQuickInsightDetail(
            _localizations.topProducts,
            _topProducts,
            'products',
            totalCount: _topProductsTotal,
          ),
        ),
        const SizedBox(height: 10),
        _buildGlassyStatRow(
          title: _localizations.pendingPayments,
          subtitle: _localizations.awaitingPayment,
          count: _pendingPaymentsTotal,
          icon: Icons.pending_actions_rounded,
          gradientColors: const [AppTheme.error, AppTheme.red600],
          onTap: () => _showQuickInsightDetail(
            _localizations.pendingPayments,
            _pendingPayments,
            'pending',
            totalCount: _pendingPaymentsTotal,
          ),
        ),
        const SizedBox(height: 10),
        _buildGlassyStatRow(
          title: _localizations.lowStockItems,
          subtitle: _localizations.belowReorderLevel,
          count: _lowStockTotal,
          icon: Icons.shopping_cart_rounded,
          gradientColors: const [AppTheme.teal400, AppTheme.teal600],
          onTap: () => _showQuickInsightDetail(
            _localizations.lowStockItems,
            _lowStockItems,
            'lowstock',
            totalCount: _lowStockTotal,
          ),
        ),
      ],
    );
  }

  Widget _buildWebFilterRow(
    OptimizedDashboardState state, {
    bool showInsightsToggle = false,
  }) {
    final filters = <(DashboardFilter, String)>[
      (DashboardFilter.today, _localizations.today),
      (DashboardFilter.thisWeek, _localizations.thisWeek),
      (DashboardFilter.thisMonth, _localizations.thisMonth),
      (DashboardFilter.thisYear, _localizations.thisYear),
      (DashboardFilter.custom, _localizations.custom),
      (DashboardFilter.all, _localizations.allTime),
    ];

    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AppHorizontalChipStrip(
              framed: false,
              physics: AppScrollPhysics.platform(),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.card(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Row(
                  children: [
                    for (final filter in filters)
                      _buildWebFilterChip(filter.$1, filter.$2, state),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          _getFilterLabel(state.params),
          textAlign: TextAlign.end,
          style: AppTextStyle(
            color: AppColors.mutedText(context),
            fontSize: 14,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
          ),
        ),
        if (showInsightsToggle) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: _insightsPanelCollapsed
                ? 'Show insights'
                : 'Hide insights',
            child: Material(
              color: _insightsPanelCollapsed
                  ? AppColors.action(context).withValues(alpha: 0.12)
                  : AppColors.chipFill(context),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => setState(
                  () => _insightsPanelCollapsed = !_insightsPanelCollapsed,
                ),
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.insights_outlined,
                    size: 20,
                    color: _insightsPanelCollapsed
                        ? AppColors.actionBright(context)
                        : AppColors.secondaryText(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWebFilterChip(
    DashboardFilter filter,
    String label,
    OptimizedDashboardState state,
  ) {
    final isSelected = state.params.filter == filter;
    return GestureDetector(
      onTap: () async {
        if (filter == DashboardFilter.custom) {
          await _showCustomDateRangePicker();
        } else {
          context.read<OptimizedDashboardCubit>().changeFilter(filter);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.action(context) : AppTheme.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: AppTextStyle(
            color: isSelected
                ? AppTheme.white
                : AppColors.secondaryText(context),
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }

  String _formatWebAmount(double amount) {
    final formatted = NumberFormat.decimalPattern(
      'en_IN',
    ).format(amount.round());
    return amount < 0 ? '-₹${formatted.replaceFirst('-', '')}' : '₹$formatted';
  }

  Widget _buildWebMetrics(
    DashboardSummary data,
    bool isRefreshing,
    bool wide,
  ) {
    final cards = [
      _buildWebMetricCard(
        title: _localizations.totalSales,
        // Sales after returns (a return never changes the invoice itself).
        amount: _formatWebAmount(data.netSales),
        subtitle:
            '${data.totalBillsCount} ${_localizations.bills.toLowerCase()} · ${data.totalItemsSold} ${_localizations.items.toLowerCase()}',
        icon: Icons.show_chart_rounded,
        iconColor: AppTheme.blue600,
        iconFill: AppTheme.blue50,
        isRefreshing: isRefreshing,
      ),
      _buildWebMetricCard(
        title: _localizations.totalPurchase,
        amount: _formatWebAmount(
          data.totalPurchases - data.totalPurchaseReturns,
        ),
        subtitle:
            '${data.purchaseOrders} ${_localizations.orders.toLowerCase()} · ${data.purchaseQty} ${_localizations.qty.toLowerCase()}',
        icon: Icons.shopping_bag_outlined,
        iconColor: AppTheme.orange700,
        iconFill: AppTheme.orange50,
        isRefreshing: isRefreshing,
      ),
      _buildWebMetricCard(
        title: _localizations.returns,
        amount: _formatWebAmount(data.totalReturns + data.totalPurchaseReturns),
        subtitle:
            '${data.totalReturnedItems} ${_localizations.itemsReturned}',
        icon: Icons.undo_rounded,
        iconColor: AppTheme.toneRose,
        iconFill: AppTheme.red100,
        isRefreshing: isRefreshing,
      ),
      _buildWebMetricCard(
        title: _localizations.netSales,
        amount: _formatWebAmount(data.netSales),
        subtitle: _localizations.afterReturnsDeducted,
        icon: Icons.account_balance_wallet_outlined,
        iconColor: AppTheme.green700,
        iconFill: AppTheme.green50,
        isRefreshing: isRefreshing,
      ),
    ];
    // Events & sales orders booked in the selected period (cancelled and
    // converted orders excluded).
    final eventsCard = _buildWebMetricCard(
      title: _localizations.orders,
      amount: _formatWebAmount(data.eventOrdersAmount),
      subtitle:
          '${data.totalEventOrders} ${_localizations.dashEventsBookings} · ${_localizations.dashEventsAdvance} ${_formatWebAmount(data.eventOrdersAdvance)} · ${_localizations.dashEventsDue} ${_formatWebAmount(data.eventOrdersPending)}',
      icon: Icons.event_available_outlined,
      iconColor: AppTheme.purple700,
      iconFill: AppTheme.purple50,
      isRefreshing: isRefreshing,
    );

    final webProfitAfterExpenses = ExpenseMath.profitAfterExpenses(
      data.profit,
      data.totalExpenses,
    );
    final expenseCards = Row(
      children: [
        Expanded(
          child: _buildWebMetricCard(
            title: _localizations.dashExpenses,
            amount: _formatWebAmount(data.totalExpenses),
            subtitle:
                '${data.expenseCount} ${_localizations.dashExpenseEntries}',
            icon: Icons.receipt_long_outlined,
            iconColor: AppTheme.orange700,
            iconFill: AppTheme.orange50,
            isRefreshing: isRefreshing,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _buildWebMetricCard(
            title: _localizations.dashProfitAfterExpenses,
            amount: _formatWebAmount(webProfitAfterExpenses),
            subtitle:
                '${_formatWebAmount(data.profit)} − ${_formatWebAmount(data.totalExpenses)}',
            icon: Icons.savings_outlined,
            iconColor: webProfitAfterExpenses >= 0
                ? AppTheme.green700
                : AppTheme.toneRose,
            iconFill: webProfitAfterExpenses >= 0
                ? AppTheme.green50
                : AppTheme.red100,
            isRefreshing: isRefreshing,
          ),
        ),
      ],
    );

    if (wide) {
      return Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: cards[i]),
              ],
            ],
          ),
          const SizedBox(height: 14),
          eventsCard,
          const SizedBox(height: 14),
          expenseCards,
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 14),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 14),
            Expanded(child: cards[3]),
          ],
        ),
        const SizedBox(height: 14),
        eventsCard,
        const SizedBox(height: 14),
        expenseCards,
      ],
    );
  }

  Widget _buildWebMetricCard({
    required String title,
    required String amount,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconFill,
    required bool isRefreshing,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    fontFamily: 'Poppins',
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isRefreshing ? 0.55 : 1,
            child: Text(
              amount,
              style: AppTextStyle(
                color: AppColors.primaryText(context),
                fontSize: 22,
                fontWeight: FontWeight.w800,
                fontFamily: 'Poppins',
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle(
              color: AppColors.mutedText(context),
              fontSize: 12,
              fontFamily: 'Poppins',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebProfitCard(DashboardSummary data) {
    final percent = data.profitPercentage.clamp(0, 100).toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.action(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        data.profit >= 0
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        color: AppTheme.white,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        data.profit >= 0
                            ? _localizations.netProfit
                            : _localizations.loss,
                        style: const AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _formatWebAmount(data.profit.abs()),
                  style: const AppTextStyle(
                    color: AppTheme.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Poppins',
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${data.profitPercentage.toStringAsFixed(1)}% ${_localizations.profitMargin.toLowerCase()}',
                  style: AppTextStyle(
                    color: AppTheme.white.withValues(alpha: 0.78),
                    fontSize: 13,
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: percent / 100,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    backgroundColor: AppTheme.white.withValues(alpha: 0.2),
                    color: AppTheme.paletteFFD7F6E8,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${data.profitPercentage.toStringAsFixed(1)}%',
                      style: const AppTextStyle(
                        color: AppTheme.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    Text(
                      _localizations.margin,
                      style: AppTextStyle(
                        color: AppTheme.white.withValues(alpha: 0.8),
                        fontSize: 10,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebStockCard(DashboardSummary data) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _localizations.stockAndPayments,
                  style: AppTextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
              ),
              if (data.lowStockCount > 0)
                GestureDetector(
                  onTap: () => _showQuickInsightDetail(
                    _localizations.lowStockItems,
                    _lowStockItems,
                    'lowstock',
                    totalCount: _lowStockTotal > 0
                        ? _lowStockTotal
                        : data.lowStockCount,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.orange50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.orange700,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${data.lowStockCount} ${_localizations.lowStock.toLowerCase()}',
                          style: const AppTextStyle(
                            color: AppTheme.orange700,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.orange700,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildWebStockStat(
                  _localizations.stockValue,
                  _formatWebAmount(data.stockValue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildWebStockStat(
                  _localizations.totalCollected,
                  _formatWebAmount(data.totalCollectedAmount),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildWebStockStat(
                  _localizations.pendingAmount,
                  _formatWebAmount(data.periodPendingAmount),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildPendingUpcomingTile(
            amountLabel: _formatWebAmount(data.totalPendingAmount),
            compact: false,
          ),
        ],
      ),
    );
  }

  Widget _buildWebStockStat(String label, String amount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.isDark(context)
            ? AppColors.scaffold(context)
            : AppTheme.paletteFFF4F7F4,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyle(
              color: AppColors.mutedText(context),
              fontSize: 12,
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            amount,
            style: AppTextStyle(
              color: AppColors.primaryText(context),
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFamily: 'Poppins',
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingUpcomingTile({
    required String amountLabel,
    required bool compact,
  }) {
    return Material(
      color: AppColors.isDark(context)
          ? AppTheme.orange.withValues(alpha: 0.12)
          : AppTheme.orange50,
      borderRadius: BorderRadius.circular(compact ? 12 : 14),
      child: InkWell(
        onTap: _openCustomersWithPendingFilter,
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 12 : 14,
          ),
          child: Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: compact ? 18 : 20,
                color: AppTheme.orange700,
              ),
              SizedBox(width: compact ? 8 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _localizations.pendingUpcoming,
                      style: AppTextStyle(
                        color: AppTheme.orange700,
                        fontSize: compact ? 11 : 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _localizations.pendingUpcomingHint,
                      style: AppTextStyle(
                        color: AppColors.mutedText(context),
                        fontSize: compact ? 10 : 11,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                amountLabel,
                style: AppTextStyle(
                  color: AppTheme.orange700,
                  fontSize: compact ? 16 : 18,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Poppins',
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.orange700,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCustomersWithPendingFilter() {
    if (!AccessControlService.instance.canAccessShellIndex(WebShell.customers)) {
      GlassyToast.show(context, 'Access not allowed for this module', kind: GlassyToastKind.warning);
      return;
    }
    if (DesktopCanvas.isDesktopPlatform) {
      _webPanes[WebShell.customers] = EnhancedCustomerPage(
        isEmbedded: true,
        initialSortField: CustomerSortField.pendingAmount,
        initialSortAscending: false,
      );
      WebShell.popToRoot();
      setState(() => _selectedIndex = WebShell.customers);
      return;
    }
    setState(() => _selectedIndex = WebShell.customers);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CustomerScreenActions.openPendingAmountSort();
    });
  }

  Widget _buildErrorBanner(DashboardErrorState state) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_rounded, color: AppTheme.red, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _localizations.unableToRefresh,
              style: AppTextStyle(
                color: AppTheme.red800,
                fontSize: 12,
                fontFamily: 'Poppins',
              ),
            ),
          ),
          if (state.canRetry)
            TextButton(
              onPressed: () => context
                  .read<OptimizedDashboardCubit>()
                  .refresh(force: true),
              child: Text(_localizations.retry),
            ),
        ],
      ),
    );
  }

  String _getFilterLabel(DashboardParams params) {
    switch (params.filter) {
      case DashboardFilter.today:
        return _localizations.today;
      case DashboardFilter.thisWeek:
        return _localizations.thisWeek;
      case DashboardFilter.thisMonth:
        return DateFormat('MMMM yyyy').format(DateTime.now());
      case DashboardFilter.thisYear:
        return '${_localizations.year} ${DateTime.now().year}';
      case DashboardFilter.custom:
        if (params.startDate != null && params.endDate != null) {
          return '${DateFormat('dd MMM').format(params.startDate!)} - ${DateFormat('dd MMM').format(params.endDate!)}';
        }
        return _localizations.customRange;
      case DashboardFilter.all:
        return _localizations.allTime;
    }
  }

  String _formatAmount(double amount) {
    return MoneyFormat.rupee(amount);
  }

  String _formatCompactAmount(double amount) {
    final formatted = MoneyFormat.amount(amount.abs());
    return amount < 0 ? '-₹$formatted' : '₹$formatted';
  }

  Future<void> _openFlyoutMenu() {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      // Softer scrim so the glassy flyout reads as translucent.
      barrierColor: AppTheme.black.withValues(alpha: 0.42),
      barrierLabel: 'Flyout Menu',
      transitionDuration: const Duration(milliseconds: 340),
      pageBuilder: (_, _, _) => ListenableBuilder(
        listenable: ThemeService.instance,
        builder: (context, _) {
          return Theme(
            data: ThemeService.instance.isDark
                ? AppTheme.dark
                : AppTheme.lightFor(ThemeService.instance.accentColors),
            child: const SizedBox.expand(child: FlyoutMenu()),
          );
        },
      ),
      transitionBuilder: (context, animation, _, child) {
        final screenW = MediaQuery.of(context).size.width;
        final panelW = DesktopCanvas.isDesktopPlatform
            ? (screenW * 0.32).clamp(320.0, 360.0)
            : screenW * 0.86;
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(width: panelW, child: child),
          ),
        );
      },
    );
  }

  Widget _buildFilterSection(OptimizedDashboardState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.filter_list_rounded,
              color: AppColors.accent(context),
              size: 18,
            ),
            SizedBox(width: 8),
            Text(
              _localizations.filterByPeriod,
              style: AppTextStyle(
                color: AppColors.accent(context),
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppHorizontalChipStrip(
          physics: AppScrollPhysics.platform(),
          child: Row(
            children: [
              _buildFilterChip(
                DashboardFilter.today,
                _localizations.today,
                Icons.today_rounded,
                state,
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                DashboardFilter.thisWeek,
                _localizations.thisWeek,
                Icons.date_range_rounded,
                state,
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                DashboardFilter.thisMonth,
                _localizations.thisMonth,
                Icons.calendar_month_rounded,
                state,
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                DashboardFilter.thisYear,
                _localizations.thisYear,
                Icons.calendar_today_rounded,
                state,
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                DashboardFilter.custom,
                _localizations.custom,
                Icons.edit_calendar_rounded,
                state,
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                DashboardFilter.all,
                _localizations.allTime,
                Icons.all_inclusive_rounded,
                state,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(
    DashboardFilter filter,
    String label,
    IconData icon,
    OptimizedDashboardState state,
  ) {
    final isSelected = state.params.filter == filter;
    final unselectedFg = AppColors.accent(context);
    final selectedFill = Theme.of(context).primaryColor;
    return GestureDetector(
      onTap: () async {
        if (filter == DashboardFilter.custom) {
          await _showCustomDateRangePicker();
        } else {
          context.read<OptimizedDashboardCubit>().changeFilter(filter);
        }
      },
      child: _raisedGlass(
        radius: 14,
        color: isSelected ? selectedFill : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? AppTheme.white : unselectedFg,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyle(
                color: isSelected ? AppTheme.white : unselectedFg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
          ),
        ),
    );
  }

  Future<void> _showCustomDateRangePicker() async {
    final now = DateTime.now();
    final state = context.read<OptimizedDashboardCubit>().state;
    final initialDateRange = DateTimeRange(
      start: state.params.startDate ?? now.subtract(const Duration(days: 30)),
      end: state.params.endDate ?? now,
    );

    final picked = await showAppRangeCalendar(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: initialDateRange,
    );

    if (picked != null && mounted) {
      context.read<OptimizedDashboardCubit>().setCustomDateRange(
        picked.start,
        picked.end,
      );
    }
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      children: [
        _raisedGlass(
          radius: 14,
          fill: LinearGradient(colors: AppColors.headerGradient(context)),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              color: AppTheme.white,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTextStyle(
                color: AppColors.primaryText(context),
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              subtitle,
              style: AppTextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 13,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricsRow(DashboardSummary data, bool isLoading) {
    final isWide = MediaQuery.of(context).size.width >= 800;
    final isDark = AppColors.isDark(context);

    LinearGradient metricGradient(int index, List<Color> lightColors) {
      final colors = isDark ? AppColors.darkMetricGradient(index) : lightColors;
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      );
    }

    final salesCard = _buildGradientMetricCard(
      title: _localizations.totalSales,
      // Sales after returns (a return never changes the invoice itself).
      amount: _formatAmount(data.netSales),
      subtitle:
          '${_localizations.bills}: ${data.totalBillsCount} • ${_localizations.items}: ${data.totalItemsSold}',
      gradient: metricGradient(0, const [AppTheme.paletteFF667EEA, AppTheme.paletteFF764BA2]),
      icon: Icons.trending_up_rounded,
      isLoading: isLoading,
    );
    final purchaseCard = _buildGradientMetricCard(
      title: _localizations.totalPurchase,
      amount: _formatAmount(data.totalPurchases - data.totalPurchaseReturns),
      subtitle: data.totalPurchaseReturns > 0
          ? '${_localizations.purchaseReturnShort}: ${_formatAmount(data.totalPurchaseReturns)} • ${_localizations.qty}: ${data.purchaseQty}'
          : '${_localizations.orders}: ${data.purchaseOrders} • ${_localizations.qty}: ${data.purchaseQty}',
      gradient: metricGradient(1, const [AppTheme.grey600, AppTheme.grey800]),
      icon: Icons.shopping_bag_rounded,
      isLoading: isLoading,
    );
    final totalAllReturns = data.totalReturns + data.totalPurchaseReturns;
    final returnsCard = _buildGradientMetricCard(
      title: _localizations.returns,
      amount: _formatAmount(totalAllReturns),
      subtitle: data.totalPurchaseReturns > 0
          ? '${_localizations.sales}: ${_formatAmount(data.totalReturns)} • ${_localizations.purchaseReturn}: ${_formatAmount(data.totalPurchaseReturns)}'
          : '${data.totalReturnedItems} ${_localizations.itemsReturned}',
      gradient: metricGradient(2, const [AppTheme.error, AppTheme.red800]),
      icon: Icons.assignment_return_rounded,
      isLoading: isLoading,
    );
    final netSalesCard = _buildGradientMetricCard(
      title: _localizations.netSales,
      amount: _formatAmount(data.netSales),
      subtitle: _localizations.afterReturnsDeducted,
      gradient: metricGradient(3, const [AppTheme.green800, AppTheme.green900]),
      icon: Icons.account_balance_wallet_rounded,
      isLoading: isLoading,
    );
    // Events & sales orders booked in the selected period (cancelled and
    // converted orders excluded). Same style as the sales cards.
    final eventsCard = _buildGradientMetricCard(
      title: _localizations.orders,
      amount: _formatAmount(data.eventOrdersAmount),
      subtitle:
          '${data.totalEventOrders} ${_localizations.dashEventsBookings} • ${_localizations.dashEventsAdvance}: ${_formatAmount(data.eventOrdersAdvance)} • ${_localizations.dashEventsDue}: ${_formatAmount(data.eventOrdersPending)}',
      gradient: metricGradient(4, const [AppTheme.purple700, AppTheme.deepPurple400]),
      icon: Icons.event_available_rounded,
      isLoading: isLoading,
    );

    // Shop expenses in the period, and the profit left after them. Profit
    // itself keeps its meaning (expenses are subtracted only here).
    final profitAfterExpenses = ExpenseMath.profitAfterExpenses(
      data.profit,
      data.totalExpenses,
    );
    final expensesCard = _buildGradientMetricCard(
      title: _localizations.dashExpenses,
      amount: _formatAmount(data.totalExpenses),
      subtitle: '${data.expenseCount} ${_localizations.dashExpenseEntries}',
      gradient: metricGradient(2, const [AppTheme.orange700, AppTheme.red800]),
      icon: Icons.receipt_long_rounded,
      isLoading: isLoading,
    );
    final afterExpensesCard = _buildGradientMetricCard(
      title: _localizations.dashProfitAfterExpenses,
      amount: _formatCompactAmount(profitAfterExpenses),
      subtitle:
          '${_formatCompactAmount(data.profit)} − ${_formatCompactAmount(data.totalExpenses)}',
      gradient: metricGradient(
        profitAfterExpenses >= 0 ? 0 : 3,
        profitAfterExpenses >= 0
            ? const [AppTheme.green800, AppTheme.green900]
            : const [AppTheme.error, AppTheme.red800],
      ),
      icon: Icons.savings_rounded,
      isLoading: isLoading,
    );

    // Desktop: single row of 4 cards, events card on its own row below
    if (isWide) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: salesCard),
              const SizedBox(width: 16),
              Expanded(child: purchaseCard),
              const SizedBox(width: 16),
              Expanded(child: returnsCard),
              const SizedBox(width: 16),
              Expanded(child: netSalesCard),
            ],
          ),
          const SizedBox(height: 16),
          eventsCard,
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: expensesCard),
              const SizedBox(width: 16),
              Expanded(child: afterExpensesCard),
            ],
          ),
        ],
      );
    }

    // Mobile: 2x2 grid (original layout)
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: salesCard),
            const SizedBox(width: 16),
            Expanded(child: purchaseCard),
          ],
        ),
        const SizedBox(height: 16),
        // Returns & Net Sales row
        Row(
          children: [
            Expanded(child: returnsCard),
            const SizedBox(width: 16),
            Expanded(child: netSalesCard),
          ],
        ),
        const SizedBox(height: 16),
        eventsCard,
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: expensesCard),
            const SizedBox(width: 16),
            Expanded(child: afterExpensesCard),
          ],
        ),
      ],
    );
  }

  Widget _raisedGlass({
    required Widget child,
    double radius = 20,
    Gradient? fill,
    Color? color,
  }) {
    final isDark = AppColors.isDark(context);
    final themeColor = Theme.of(context).primaryColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.5 : 0.16),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: themeColor.withValues(alpha: isDark ? 0.22 : 0.1),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      // The fill is rounded itself, so no per-card clip layer is needed.
      child: CustomPaint(
            foregroundPainter: GlassBevelBorderPainter(
              isDark: isDark,
              themeColor: themeColor,
              radius: radius,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                color: color,
                gradient: fill ??
                    (color == null
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.card(context).withValues(
                                alpha: isDark ? 0.72 : 0.96,
                              ),
                              AppColors.card(context).withValues(
                                alpha: isDark ? 0.92 : 0.82,
                              ),
                            ],
                          )
                        : null),
              ),
              child: child,
            ),
          ),
    );
  }

  Widget _buildGradientMetricCard({
    required String title,
    required String amount,
    required String subtitle,
    required Gradient gradient,
    required IconData icon,
    bool isLoading = false,
  }) {
    final isDark = AppColors.isDark(context);
    final lg = gradient as LinearGradient;
    return _raisedGlass(
      radius: 22,
      fill: LinearGradient(
        begin: lg.begin,
        end: lg.end,
        colors: isDark
            ? lg.colors
            : [
                lg.colors[0].withValues(alpha: 0.88),
                lg.colors[1].withValues(alpha: 0.72),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        color: AppColors.onAccentMuted(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: AppTheme.white, size: 16),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: FittedBox(
                  key: ValueKey(amount),
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount,
                    maxLines: 1,
                    style: const AppTextStyle(
                      color: AppTheme.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Poppins',
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  color: AppColors.onAccentMuted(context),
                  fontSize: 10,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildProfitCard(DashboardSummary data, bool isLoading) {
    final isProfitable = data.profit >= 0;
    final isDark = AppColors.isDark(context);
    return _raisedGlass(
      radius: 22,
      fill: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? AppColors.darkMetricGradient(0)
            : [
                AppColors.action(context).withValues(alpha: 0.92),
                AppTheme.green800.withValues(alpha: 0.78),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isProfitable
                                ? Icons.trending_up_rounded
                                : Icons.trending_down_rounded,
                            color: AppTheme.white,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isProfitable
                                ? _localizations.netProfit
                                : _localizations.loss,
                            style: const AppTextStyle(
                              color: AppTheme.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _formatAmount(data.profit.abs()),
                        key: ValueKey(data.profit),
                        style: const AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Poppins',
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '${data.profitPercentage.toStringAsFixed(1)}% ${_localizations.profitMargin}',
                      style: AppTextStyle(
                        color: AppColors.onAccentMuted(context),
                        fontSize: 12,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              // Same icon tile as the metric cards above.
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isProfitable
                      ? Icons.thumb_up_rounded
                      : Icons.thumb_down_rounded,
                  color: AppTheme.white,
                  size: 16,
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildMarginCard(DashboardSummary data, bool isLoading) {
    final isDark = AppColors.isDark(context);
    final color = isDark
        ? AppTheme.white
        : (data.profit >= 0 ? AppTheme.green800 : AppTheme.red700);
    return _raisedGlass(
      radius: 22,
      fill: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [AppTheme.darkCard, AppTheme.darkSurface]
            : [
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.06),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.white.withValues(alpha: 0.1)
                      : color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? AppTheme.white.withValues(alpha: 0.2)
                        : color.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(Icons.trending_up_rounded, color: color, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _localizations.margin,
                      style: AppTextStyle(
                        color: isDark
                            ? AppColors.secondaryText(context)
                            : color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        _formatCompactAmount(data.profit),
                        key: ValueKey(data.profit),
                        style: AppTextStyle(
                          color: AppColors.primaryText(context),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${data.profitPercentage.toStringAsFixed(1)}%',
                style: AppTextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildInventoryCard(DashboardSummary data, bool isLoading) {
    return _raisedGlass(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _localizations.stockAndPayments,
                style: AppTextStyle(
                  color: AppColors.primaryText(context),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                ),
              ),
              if (data.lowStockCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.isDark(context)
                        ? AppTheme.white.withValues(alpha: 0.1)
                        : AppTheme.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.isDark(context)
                            ? AppTheme.white
                            : AppTheme.orange,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${data.lowStockCount} ${_localizations.lowStock}',
                        style: AppTextStyle(
                          color: AppColors.isDark(context)
                              ? AppTheme.white
                              : AppTheme.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildMobileMoneyStat(
                  label: _localizations.stockValue,
                  amount: data.stockValue,
                  fill: AppColors.accentSoft(context, 0.08),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMobileMoneyStat(
                  label: _localizations.totalCollected,
                  amount: data.totalCollectedAmount,
                  fill: AppColors.chipFill(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMobileMoneyStat(
                  label: _localizations.pendingAmount,
                  amount: data.periodPendingAmount,
                  fill: AppColors.chipFill(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildPendingUpcomingTile(
            amountLabel: _formatAmount(data.totalPendingAmount),
            compact: true,
          ),
        ],
      ),
        ),
    );
  }

  Widget _buildMobileMoneyStat({
    required String label,
    required double amount,
    required Color fill,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 11,
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _formatAmount(amount),
              key: ValueKey('$label-$amount'),
              style: AppTextStyle(
                color: AppColors.primaryText(context),
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFamily: 'Poppins',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return GlassyBottomNavBar(
      selectedIndex: _selectedIndex,
      onTap: _navigateToPage,
      items: [
        GlassyNavItem(
          icon: Icons.dashboard_rounded,
          label: _localizations.dashboard,
        ),
        GlassyNavItem(
          icon: Icons.people_rounded,
          label: _localizations.customers,
        ),
        GlassyNavItem(
          icon: Icons.receipt_long_rounded,
          label: _localizations.billing,
          isPrimary: true,
        ),
        GlassyNavItem(
          icon: Icons.event_available_rounded,
          label: _localizations.availability,
        ),
        GlassyNavItem(
          icon: Icons.shopping_cart_rounded,
          label: _localizations.purchase,
        ),
      ],
    );
  }

  void _navigateToPage(int index) {
    _resetSessionTimer();
    if (!AccessControlService.instance.canAccessShellIndex(index)) {
      GlassyToast.show(context, 'Access not allowed for this module', kind: GlassyToastKind.warning);
      return;
    }
    if (DesktopCanvas.isDesktopPlatform) WebShell.popToRoot();
    setState(() => _selectedIndex = index);
    _refreshTabData(index);
    unawaited(AppTour.instance.visited(index));
  }

  // Which synced collections each tab shows. Switching to a tab pulls the
  // latest changes (e.g. made on the web or another device) for just those.
  // Home is not continuously watched; this map (and pull-to-refresh) is the
  // primary way dashboard collections re-pull while the shell is open.
  static const Map<int, Set<String>> _tabEntities = {
    // Home: LiveSyncPolicy.shellWatchEntities plus purchases/batches when the
    // user explicitly opens/returns to dashboard.
    WebShell.dashboard: {
      'bills',
      'customers',
      'customer_transactions',
      'products',
      'purchases',
      'purchaseBatches',
      'eventOrders',
      'expenses',
    },
    WebShell.customers: {'customers', 'customer_transactions', 'eventOrders'},
    WebShell.billing: {'products', 'customers', 'purchaseBatches'},
    WebShell.availability: {'products', 'purchaseBatches'},
    WebShell.purchase: {
      'purchases',
      'purchaseBatches',
      'products',
      'suppliers',
      'companies',
    },
    WebShell.invoices: {'bills', 'customers'},
    WebShell.products: {'products', 'purchaseBatches'},
    WebShell.suppliers: {'suppliers'},
    WebShell.companies: {'companies'},
    WebShell.purchaseReturn: {
      'purchases',
      'purchaseBatches',
      'suppliers',
      'products',
    },
    WebShell.events: {'eventOrders', 'customers'},
    WebShell.quotations: {'customers', 'products'},
    WebShell.barcode: {'products'},
    WebShell.expenses: {'expenses'},
    WebShell.gst: {'bills', 'purchases'},
  };

  void _refreshTabData(int index) {
    final entities = _tabEntities[index];
    if (entities == null) return;
    unawaited(LiveSyncService.instance.refreshNow(entities));
    // Re-read local Net Sales / Returns after a return bill (or any other
    // edit) even if the Drift watch frame was missed while on another tab.
    if (index == WebShell.dashboard && mounted) {
      final cubit = context.read<OptimizedDashboardCubit>();
      // The first visit already loads fresh figures.
      final loadedBefore = cubit.isInitialized;
      _ensureDashboardReady(forceInsights: true);
      if (loadedBefore) unawaited(cubit.refresh(force: true));
    }
  }


  // ============ QUICK INSIGHT CARDS ============

  _InsightTone _insightTone(List<Color> gradientColors) {
    final isDark = AppColors.isDark(context);
    final accent = gradientColors.last;
    if (isDark) {
      return _InsightTone(
        accent: accent,
        fill: [
          Color.lerp(AppTheme.darkCard, accent, 0.14)!,
          Color.lerp(AppTheme.darkCard, accent, 0.28)!,
          Color.lerp(AppTheme.darkSurface, accent, 0.5)!,
        ],
        tileFill: [
          Color.lerp(AppTheme.darkCard, accent, 0.18)!,
          Color.lerp(AppTheme.darkSurface, accent, 0.36)!,
        ],
        title: AppTheme.white,
        muted: AppTheme.white70,
        surface: AppTheme.white.withValues(alpha: 0.08),
        line: AppTheme.white.withValues(alpha: 0.14),
      );
    }
    return _InsightTone(
      accent: accent,
      fill: [
        Color.lerp(AppTheme.white, accent, 0.05)!,
        Color.lerp(AppTheme.white, accent, 0.16)!,
        Color.lerp(AppTheme.white, accent, 0.36)!,
      ],
      tileFill: [
        AppTheme.white,
        Color.lerp(AppTheme.white, accent, 0.16)!,
      ],
      title: AppTheme.lightText,
      muted: AppTheme.grey600,
      surface: AppTheme.white,
      line: accent.withValues(alpha: 0.16),
    );
  }

  Widget _insightGlassCard({
    required _InsightTone tone,
    required Widget child,
    double radius = 16,
    double strokeWidth = 1.2,
    Color? rimColor,
    List<Color>? fill,
    List<BoxShadow>? shadow,
    EdgeInsetsGeometry? margin,
  }) {
    final isDark = AppColors.isDark(context);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          foregroundPainter: GlassBevelBorderPainter(
            isDark: isDark,
            themeColor: rimColor ?? tone.accent,
            radius: radius,
            strokeWidth: strokeWidth,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: fill ?? tone.fill,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _insightIconTile({
    required Color accent,
    required Widget child,
    double size = 40,
  }) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }

  Widget _insightValuePill(String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const AppTextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppTheme.white,
          fontFamily: 'Poppins',
          decoration: TextDecoration.none,
        ),
      ),
    );
  }

  // Quick Insight row: same raised white card as the view cards (Stock &
  // Payments). Colour is kept only on the icon tile and the count badge.
  Widget _buildGlassyStatRow({
    required String title,
    required String subtitle,
    required int count,
    required IconData icon,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    final tones = isDark
        ? AppColors.darkMetricGradient(gradientColors.hashCode)
        : gradientColors;

    return _raisedGlass(
      radius: 22,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: tones,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppTheme.white, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText(context),
                          fontFamily: 'Poppins',
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: AppTextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.mutedText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: tones,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Text(
                    count.toString(),
                    style: const AppTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.white,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? AppTheme.white.withValues(alpha: 0.08)
                        : AppTheme.white.withValues(alpha: 0.85),
                    border: Border.all(
                      color: isDark
                          ? AppTheme.white.withValues(alpha: 0.16)
                          : AppColors.border(context),
                    ),
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.secondaryText(context),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showQuickInsightDetail(
    String title,
    List<Map<String, dynamic>> data,
    String type, {
    int? totalCount,
  }) {
    // Get icon and gradient colors based on type
    IconData icon;
    List<Color> gradientColors;

    switch (type) {
      case 'upcoming':
        icon = Icons.schedule_rounded;
        gradientColors = [AppTheme.paletteFF4A90E2, AppTheme.paletteFF7B68EE];
        break;
      case 'products':
        icon = Icons.star_rounded;
        gradientColors = [AppTheme.orange300, AppTheme.orange];
        break;
      case 'pending':
        icon = Icons.pending_actions_rounded;
        gradientColors = [AppTheme.error, AppTheme.red600];
        break;
      case 'dues':
        icon = Icons.receipt_long_rounded;
        gradientColors = [AppTheme.deepPurple300, AppTheme.deepPurple400];
        break;
      case 'lowstock':
        icon = Icons.shopping_cart_rounded;
        gradientColors = [AppTheme.teal400, AppTheme.teal600];
        break;
      case 'events':
        icon = Icons.event_rounded;
        gradientColors = [AppTheme.cyan, AppTheme.cyan700];
        break;
      default:
        icon = Icons.info_outline;
        gradientColors = [AppTheme.paletteFF667EEA, AppTheme.paletteFF764BA2];
    }

    final total = totalCount ?? data.length;
    final String subtitle;
    if (data.isEmpty) {
      subtitle = '0 items';
    } else if (total > data.length) {
      subtitle = 'Top ${data.length} of $total';
    } else {
      subtitle = '$total ${total == 1 ? 'item' : 'items'}';
    }

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: AppTheme.black.withValues(alpha: 0.5),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Container();
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final tone = _insightTone(gradientColors);
        final curvedAnimation = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInBack,
        );

        return ScaleTransition(
          scale: Tween<double>(begin: 0.8, end: 1.0).animate(curvedAnimation),
          child: FadeTransition(
            opacity: animation,
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 60,
                  ),
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.7,
                    maxWidth: 400,
                  ),
                  child: _insightGlassCard(
                    tone: tone,
                    radius: 20,
                    shadow: [
                      BoxShadow(
                        color: AppTheme.black.withValues(alpha: 0.16),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
                            child: Row(
                              children: [
                                _insightIconTile(
                                  accent: tone.accent,
                                  size: 44,
                                  child: Icon(icon, color: AppTheme.white, size: 22),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: AppTextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: tone.title,
                                          fontFamily: 'Poppins',
                                          letterSpacing: -0.2,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitle,
                                        style: AppTextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: tone.muted,
                                          fontFamily: 'Poppins',
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pop(),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: tone.accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      color: tone.accent,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(height: 1, color: tone.line),
                          Flexible(
                            child: data.isEmpty
                                ? _buildGlassyEmptyState(gradientColors)
                                : ListView.builder(
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
                                    itemCount: data.length,
                                    itemBuilder: (context, index) {
                                      final item = data[index];
                                      return _buildGlassyListItem(
                                        item,
                                        type,
                                        index,
                                        gradientColors,
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        );
      },
    );
  }

  Widget _insightSummaryTile({
    required List<Color> colors,
    required Widget leading,
    required String title,
    Widget? subtitle,
    required Widget trailing,
    Color? accentOverride,
  }) {
    final tone = _insightTone(colors);
    final accent = accentOverride ?? tone.accent;
    return _insightGlassCard(
      tone: tone,
      radius: 14,
      strokeWidth: 1.05,
      rimColor: accent,
      fill: tone.tileFill,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tone.title,
                    fontFamily: 'Poppins',
                    decoration: TextDecoration.none,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  subtitle,
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
        ),
      ),
    );
  }

  TextStyle _insightMetaStyle(List<Color> colors, {Color? color}) {
    return AppTextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: color ?? _insightTone(colors).muted,
      fontFamily: 'Poppins',
      decoration: TextDecoration.none,
    );
  }

  Widget _buildGlassyEmptyState(List<Color> colors) {
    final tone = _insightTone(colors);
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _insightIconTile(
            accent: tone.accent.withValues(alpha: 0.16),
            size: 56,
            child: Icon(Icons.inbox_outlined, size: 28, color: tone.accent),
          ),
          const SizedBox(height: 14),
          Text(
            _localizations.noDataAvailableDashboard,
            style: AppTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: tone.muted,
              fontFamily: 'Poppins',
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassyListItem(
    Map<String, dynamic> item,
    String type,
    int index,
    List<Color> colors,
  ) {
    switch (type) {
      case 'upcoming':
        final daysPending = (item['daysPending'] ?? 0) as int;
        final isOverdue = (item['isOverdue'] ?? false) as bool;
        return _buildGlassyUpcomingItem(
          customerName: item['customerName'] ?? 'Unknown',
          amount: ((item['pendingAmount'] ?? 0) as num).toDouble(),
          daysPending: daysPending,
          isOverdue: isOverdue,
          colors: colors,
        );
      case 'pending':
        return _buildGlassyPaymentItem(
          customerName: item['name'] ?? 'Unknown',
          amount: ((item['currentPendingAmount'] ?? 0) as num).toDouble(),
          colors: colors,
        );
      case 'dues':
        return _buildGlassyDuesItem(
          customerName: item['customerName'] ?? 'Unknown',
          amount: ((item['pendingAmount'] ?? 0) as num).toDouble(),
          billDate: _parseDate(item['billDate']),
          colors: colors,
        );
      case 'products':
        return _buildGlassyProductItem(
          rank: index + 1,
          name: item['productName'] ?? item['name'] ?? 'Unknown',
          quantity: ((item['totalQty'] ?? item['quantity'] ?? 0) as num)
              .toDouble(),
          revenue: ((item['totalAmount'] ?? item['revenue'] ?? 0) as num)
              .toDouble(),
          colors: colors,
        );
      case 'lowstock':
        return _buildGlassyLowStockItem(
          name: item['name'] ?? 'Unknown',
          currentStock:
              ((item['currentStock'] ?? item['stock'] ?? 0) as num).toDouble(),
          minStock: ((item['minStockLevel'] ?? 10) as num).toDouble(),
          colors: colors,
        );
      case 'events':
        return _buildGlassyEventItem(
          eventName: item['orderName'] ?? 'Unknown Order',
          customerName: item['customerName'] ?? 'Unknown',
          eventDate: _parseDate(item['eventDate']),
          daysUntil: (item['daysUntil'] ?? 0) as int,
          colors: colors,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildGlassyUpcomingItem({
    required String customerName,
    required double amount,
    required int daysPending,
    required bool isOverdue,
    required List<Color> colors,
  }) {
    final accent = isOverdue ? AppTheme.red600 : _insightTone(colors).accent;
    final status = daysPending == 0
        ? 'Due today'
        : daysPending == 1
        ? '1 day overdue'
        : '$daysPending days overdue';
    return _insightSummaryTile(
      colors: colors,
      accentOverride: accent,
      leading: _insightIconTile(
        accent: accent,
        child: Icon(
          isOverdue ? Icons.warning_rounded : Icons.schedule_rounded,
          color: AppTheme.white,
          size: 20,
        ),
      ),
      title: customerName,
      subtitle: Text(status, style: _insightMetaStyle(colors, color: isOverdue ? AppTheme.red600 : null)),
      trailing: _insightValuePill(_formatAmount(amount), accent),
    );
  }

  Widget _buildGlassyPaymentItem({
    required String customerName,
    required double amount,
    required List<Color> colors,
  }) {
    final accent = _insightTone(colors).accent;
    return _insightSummaryTile(
      colors: colors,
      leading: _insightIconTile(
        accent: accent,
        child: const Icon(
          Icons.person_outline_rounded,
          color: AppTheme.white,
          size: 20,
        ),
      ),
      title: customerName,
      trailing: _insightValuePill(_formatAmount(amount), accent),
    );
  }

  Widget _buildGlassyDuesItem({
    required String customerName,
    required double amount,
    DateTime? billDate,
    required List<Color> colors,
  }) {
    final accent = _insightTone(colors).accent;
    return _insightSummaryTile(
      colors: colors,
      leading: _insightIconTile(
        accent: accent,
        child: const Icon(
          Icons.receipt_long_rounded,
          color: AppTheme.white,
          size: 20,
        ),
      ),
      title: customerName,
      subtitle: billDate == null
          ? null
          : Text(_formatDate(billDate), style: _insightMetaStyle(colors)),
      trailing: _insightValuePill(_formatAmount(amount), accent),
    );
  }

  Widget _buildGlassyProductItem({
    required int rank,
    required String name,
    required double quantity,
    required double revenue,
    required List<Color> colors,
  }) {
    final tone = _insightTone(colors);
    final sold = quantity == quantity.truncate()
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(1);
    return _insightSummaryTile(
      colors: colors,
      leading: _insightIconTile(
        accent: tone.accent,
        child: Text(
          '#$rank',
          style: const AppTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppTheme.white,
            fontFamily: 'Poppins',
            decoration: TextDecoration.none,
          ),
        ),
      ),
      title: name,
      subtitle: Row(
        children: [
          Icon(Icons.shopping_bag_outlined, size: 12, color: tone.muted),
          const SizedBox(width: 4),
          Text('$sold sold', style: _insightMetaStyle(colors)),
        ],
      ),
      trailing: _insightValuePill(_formatCompactAmount(revenue), tone.accent),
    );
  }

  Widget _buildGlassyLowStockItem({
    required String name,
    required double currentStock,
    required double minStock,
    required List<Color> colors,
  }) {
    final isOutOfStock = currentStock <= 0;
    final stockPercent = minStock > 0
        ? (currentStock / minStock * 100).clamp(0, 100)
        : 0.0;
    final stockLabel = currentStock == currentStock.roundToDouble()
        ? currentStock.toInt().toString()
        : currentStock.toStringAsFixed(2);

    final accent = isOutOfStock ? AppTheme.red600 : _insightTone(colors).accent;
    return _insightSummaryTile(
      colors: colors,
      accentOverride: accent,
      leading: _insightIconTile(
        accent: accent,
        child: Icon(
          isOutOfStock ? Icons.error_outline : Icons.inventory_2_outlined,
          color: AppTheme.white,
          size: 20,
        ),
      ),
      title: name,
      subtitle: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: stockPercent / 100,
          backgroundColor: accent.withValues(alpha: 0.16),
          valueColor: AlwaysStoppedAnimation(accent),
          minHeight: 4,
        ),
      ),
      trailing: _insightValuePill(isOutOfStock ? 'Out' : stockLabel, accent),
    );
  }

  Widget _buildGlassyEventItem({
    required String eventName,
    required String customerName,
    required DateTime? eventDate,
    required int daysUntil,
    required List<Color> colors,
  }) {
    final isToday = daysUntil == 0;
    final isTomorrow = daysUntil == 1;

    final accent = _insightTone(colors).accent;
    final when = isToday
        ? 'Today'
        : isTomorrow
        ? 'Tomorrow'
        : '$daysUntil days';
    return _insightSummaryTile(
      colors: colors,
      leading: _insightIconTile(
        accent: accent,
        child: Icon(
          isToday ? Icons.celebration_rounded : Icons.event_rounded,
          color: AppTheme.white,
          size: 20,
        ),
      ),
      title: customerName,
      subtitle: Text(
        eventName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _insightMetaStyle(colors),
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _insightValuePill(when, accent),
          if (eventDate != null) ...[
            const SizedBox(height: 4),
            Text(_formatDate(eventDate), style: _insightMetaStyle(colors)),
          ],
        ],
      ),
    );
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
