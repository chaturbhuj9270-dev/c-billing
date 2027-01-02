import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/unit_chain_fields.dart';
import '../../../../core/services/live_refresh_mixin.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/pack_unit_conversion.dart';
import '../../../../core/services/unit_catalog_service.dart';
import '../../../../core/services/product_settings_service.dart';
import '../../../../core/services/purchase_settings_service.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/qty.dart';
import '../../../../core/utils/product_id_matching.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../../product/data/services/product_sync_service.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/grouped_product.dart';
import '../../offline/controllers/purchase_batch_offline_controller.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import '../widgets/product_summary_widget.dart';
import '../widgets/product_filter_widget.dart';
import '../widgets/product_list_widget.dart';
import '../widgets/quick_add_party_sheet.dart';
import '../../domain/utils/quick_add_party_logic.dart';
import 'product_settings_page.dart';
import 'barcode_generator_page.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/master_data_form.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/common_widgets/desktop_drawer_scope.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:c_billing/core/ui/pane_visibility.dart';

// Lets the desktop shell header open the add-product sheet.
class ProductScreenActions {
  static VoidCallback? add;
}

class EnhancedProductPage extends StatefulWidget {
  final bool isEmbedded;

  const EnhancedProductPage({super.key, this.isEmbedded = false});

  @override
  State<EnhancedProductPage> createState() => _EnhancedProductPageState();
}

class _EnhancedProductPageState extends State<EnhancedProductPage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<EnhancedProductPage>,
        PaneRefreshMixin<EnhancedProductPage> {
  @override
  Set<String> get liveRefreshEntities => const {'products', 'purchaseBatches'};

  // Animation
  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;

  // State
  bool _isLoading = true;
  List<ProductEntity> _products = [];
  String _searchQuery = '';
  // Newest products first by default so a newly added product is always on top
  ProductSortField _sortField = ProductSortField.createdDate;
  bool _sortAscending = false;
  String? _selectedCategory;
  bool _isNavigatingAway = false;
  int _unsyncedCount = 0;

  // Grouped view support
  bool _isGroupedView = false;

  /// Built when the grouped view asks for it; null when out of date.
  List<GroupedProduct>? _groups;
  List<GroupedProduct> get _groupedProducts => _groups ??= _buildGroups();
  List<PurchaseBatchEntity> _allBatches = [];

  // local stream for real-time updates
  StreamSubscription<List<ProductEntity>>? _productStreamSub;
  // Firestore stream for cross-device real-time sync
  // Batch stream for grouped view
  StreamSubscription<List<PurchaseBatchEntity>>? _batchStreamSub;
  // Cross-page refresh subscriptions
  StreamSubscription<void>? _purchaseChangeSubscription;
  StreamSubscription<void>? _productChangeSubscription;
  StreamSubscription<void>? _purchaseReturnChangeSubscription;
  StreamSubscription<void>? _billChangeSubscription;

  // Services
  final _auth = FirebaseAuth.instance;
  late AppLocalizations _localizations;

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    LanguageService.instance.addListener(_onLanguageChanged);

    // Setup animations
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _offsetAnimation =
        Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );
    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    ProductScreenActions.add = _showAddProductSheet;
    _checkUserAuthentication();
    _setupLocalStream();
    _setupBatchStream();
    _setupCrossPageRefresh();

    // Start animation after frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animController.forward();
    });
  }

  @override
  void dispose() {
    ProductScreenActions.add = null;
    _isNavigatingAway = true;
    _animController.dispose();
    _productStreamSub?.cancel();
    _batchStreamSub?.cancel();
    _purchaseChangeSubscription?.cancel();
    _productChangeSubscription?.cancel();
    _purchaseReturnChangeSubscription?.cancel();
    _billChangeSubscription?.cancel();
    LanguageService.instance.removeListener(_onLanguageChanged);
    super.dispose();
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

  void _checkUserAuthentication() {
    if (_auth.currentUser == null) {
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  // ━━━ DATA: Local stream (offline-first, real-time) ━━━

  void _setupLocalStream() {
    final offlineCtrl = ProductOfflineController.instance;
    _productStreamSub = pauseWhileHidden(
      offlineCtrl.watchAllProducts().listen(
      (entities) {
        if (!mounted || _isNavigatingAway) return;
        setState(() {
          _products = entities.where((e) => e.isActive).toList();
          _isLoading = false;
        });
        _updateUnsyncedCount();
        _rebuildGroupedProducts();
        debugPrint(
          '[EnhancedProduct] local stream: ${entities.length} products',
        );
      },
      onError: (e) {
        debugPrint('[EnhancedProduct] local stream error: $e');
        if (mounted) setState(() => _isLoading = false);
      },
    ));
  }

  // Setup batch stream for grouped view
  void _setupBatchStream() {
    final batchController = PurchaseBatchOfflineController.instance;
    _batchStreamSub = pauseWhileHidden(batchController
        .watchAllBatches(includeConsumed: false)
        .listen(
          (batches) {
            if (mounted) {
              _allBatches = batches;
              _rebuildGroupedProducts();
            }
          },
          onError: (e) {
            debugPrint('[EnhancedProduct] Batch stream error: $e');
          },
        ));
  }

  // Listen for purchase/product/return/bill changes from other pages
  void _setupCrossPageRefresh() {
    void reloadIfMounted(_) {
      if (mounted) reloadWhenVisible(_reloadFromLocal);
    }

    _purchaseChangeSubscription = DashboardRefreshService
        .instance
        .onPurchaseChanged
        .listen(reloadIfMounted);
    _productChangeSubscription = DashboardRefreshService
        .instance
        .onProductChanged
        .listen(reloadIfMounted);
    _purchaseReturnChangeSubscription = DashboardRefreshService
        .instance
        .onPurchaseReturnChanged
        .listen(reloadIfMounted);
    _billChangeSubscription = DashboardRefreshService.instance.onBillChanged
        .listen(reloadIfMounted);
  }

  Future<void> _reloadFromLocal() async {
    try {
      final entities = await ProductOfflineController.instance.getAllProducts();
      if (mounted) {
        setState(() {
          _products = entities.where((e) => e.isActive).toList();
        });
        _updateUnsyncedCount();
        _rebuildGroupedProducts();
      }
    } catch (e) {
      debugPrint(
        '[EnhancedProduct] Failed to reload from the local database: $e',
      );
    }
  }

  Future<void> _updateUnsyncedCount() async {
    final count = await ProductOfflineController.instance.getUnsyncedCount();
    if (mounted && count != _unsyncedCount) {
      setState(() => _unsyncedCount = count);
    }
  }

  void _rebuildGroupedProducts() => setState(() => _groups = null);

  // Grouped product list from batches + products
  List<GroupedProduct> _buildGroups() {
    // Find products that have NO batches (e.g., only initial stock).
    // Match with catalog aliases + name so reused local ids cannot hide a product.
    final catalog = _products.map(Product.fromProductEntity).toList();
    final productById = <String, Product>{};
    final productByNormalizedName = <String, Product>{};
    for (final p in catalog) {
      for (final key in productLookupKeys(id: p.id, localId: p.localId)) {
        productById[key] = p;
      }
      final norm = p.name.trim().toLowerCase();
      if (norm.isNotEmpty) {
        productByNormalizedName.putIfAbsent(norm, () => p);
      }
    }
    // Pass the full catalog so a reused local id cannot hide a product whose
    // own open batches are gone. The builder skips ids already represented.
    return GroupedProduct.buildFromBatches(
      _allBatches,
      productsWithoutBatches: catalog,
      productById: productById,
      productByNormalizedName: productByNormalizedName,
    );
  }

  // ━━━ DATA: Firebase Stream for cross-device sync ━━━

  // ━━━ CATEGORY HELPERS ━━━

  List<String> get _allCategories {
    final categories = <String>{};
    for (final product in _products) {
      if (product.category.isNotEmpty) {
        categories.add(product.category);
      }
    }
    return categories.toList()..sort();
  }

  // ━━━ REFRESH ━━━

  Future<void> _onRefresh() async {
    await PullToRefresh.syncAndReload(
      entities: liveRefreshEntities,
      reload: _reloadFromLocal,
    );
  }

  // ━━━ BUILD ━━━

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isWide = size.width > 600;
    final table = !_isGroupedView && DesktopCanvas.wide(context);

    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      body: Column(
        children: [
          if (!widget.isEmbedded) _buildAppBar(),
          Expanded(
            child: SafeArea(
              top: widget.isEmbedded,
              child: SlideTransition(
                position: _offsetAnimation,
                child: FadeTransition(
                  opacity: _opacityAnimation,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 24 : 16,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Summary widget
                        ProductSummaryWidget(products: _products),
                        const SizedBox(height: 16),

                        // The table has its own search, filters and sorting.
                        if (!table) ...[
                          // Filter widget
                          ProductFilterWidget(
                            searchQuery: _searchQuery,
                            sortField: _sortField,
                            sortAscending: _sortAscending,
                            selectedCategory: _selectedCategory,
                            categories: _allCategories,
                            onSearchChanged: (value) {
                              setState(() => _searchQuery = value);
                            },
                            onSortFieldChanged: (field) {
                              setState(() {
                                _sortField = field;
                                // Date defaults to newest first, others to A-Z / low-high
                                _sortAscending =
                                    field != ProductSortField.createdDate;
                              });
                            },
                            onSortDirectionToggle: () {
                              setState(() => _sortAscending = !_sortAscending);
                            },
                            onCategoryChanged: (category) {
                              setState(() => _selectedCategory = category);
                            },
                            searchHint: _localizations.searchProducts,
                            sortByNameLabel: _localizations.name,
                            sortByStockLabel: _localizations.stock,
                            sortByPriceLabel: _localizations.price,
                            sortByDateLabel: _localizations.sortByDate,
                          ),
                          const SizedBox(height: 16),

                          // View mode toggle
                          _buildViewModeToggle(),
                          const SizedBox(height: 8),
                        ],

                        // Product list or grouped view
                        Expanded(
                          child: _isGroupedView
                              ? _buildGroupedProductList()
                              : ProductListWidget(
                                  products: _products,
                                  isLoading: _isLoading,
                                  searchQuery: _searchQuery,
                                  onSearchChanged: (value) =>
                                      setState(() => _searchQuery = value),
                                  searchHint: _localizations.searchProducts,
                                  tableFilters: _buildTableFilters(),
                                  sortField: _sortField,
                                  sortAscending: _sortAscending,
                                  selectedCategory: _selectedCategory,
                                  onRefresh: _onRefresh,
                                  onProductTap: _showProductDetails,
                                  onProductLongPress: _showProductContextMenu,
                                  emptyTitle: _localizations.noProductsFound,
                                  emptySubtitle:
                                      'Add your first product to get started',
                                  noResultsTitle: _localizations.noResultsFound,
                                  noResultsSubtitle:
                                      'Try a different search term',
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.action(context),
              icon: const Icon(Icons.add_rounded, color: AppTheme.white),
              label: Text(
                _localizations.addProduct,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  color: AppTheme.white,
                ),
              ),
              onPressed: _showAddProductSheet,
            ),
    );
  }

  Widget _buildAppBar() {
    return AppTopBar(
      title: _localizations.products,
      actions: [
        if (_unsyncedCount > 0)
          GestureDetector(
            onTap: () => ProductSyncService.instance.syncNow(),
            child: Chip(
              backgroundColor: AppTheme.toneAmber.withValues(alpha: 0.16),
              avatar: Icon(
                Icons.cloud_upload_rounded,
                size: 16,
                color: AppTheme.toneAmber,
              ),
              label: Text(
                '$_unsyncedCount',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: AppTheme.toneAmber,
                ),
              ),
            ),
          ),
        AppTopBar.action(
          icon: Icons.barcode_reader,
          onTap: () {
            showAppPage(context, BarcodeGeneratorPage());
          },
        ),
        AppTopBar.action(
          icon: Icons.settings_outlined,
          onTap: () {
            showAppPage(context, const ProductSettingsPage());
          },
        ),
      ],
    );
  }

  Widget _buildTableFilters() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppTableSegments(
          options: const [(false, 'Flat View'), (true, 'Grouped View')],
          selected: _isGroupedView,
          onSelected: (grouped) => setState(() => _isGroupedView = grouped),
        ),
        const SizedBox(width: 8),
        AppTablePicker<String?>(
          icon: Icons.category_outlined,
          options: [
            (null, _localizations.allCategories),
            for (final category in _allCategories) (category, category),
          ],
          selected: _selectedCategory,
          onSelected: (category) =>
              setState(() => _selectedCategory = category),
        ),
      ],
    );
  }

  Widget _buildViewModeToggle() {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _isGroupedView = false),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: !_isGroupedView
                    ? AppColors.action(context)
                    : AppColors.chipFill(context),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(10),
                ),
                border: Border.all(
                  color: !_isGroupedView
                      ? AppColors.action(context)
                      : AppColors.border(context),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.view_list_rounded,
                    size: 18,
                    color: !_isGroupedView ? AppTheme.white : AppColors.mutedText(context),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Flat View',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: !_isGroupedView
                          ? AppTheme.white
                          : AppColors.mutedText(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _isGroupedView = true),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: _isGroupedView
                    ? AppColors.action(context)
                    : AppColors.chipFill(context),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(10),
                ),
                border: Border.all(
                  color: _isGroupedView
                      ? AppColors.action(context)
                      : AppColors.border(context),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.account_tree_rounded,
                    size: 18,
                    color: _isGroupedView ? AppTheme.white : AppColors.mutedText(context),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Grouped View',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _isGroupedView ? AppTheme.white : AppColors.mutedText(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ━━━ GROUPED VIEW ━━━

  Widget _buildGroupedProductList() {
    // Apply filters
    var filteredGroups = _groupedProducts.toList();

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filteredGroups = filteredGroups.where((group) {
        return group.productName.toLowerCase().contains(query) ||
            group.companies.any((c) => c.toLowerCase().contains(query));
      }).toList();
    }

    // Apply category filter
    if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
      // Grouped products don't have category, so we filter by product name match
      filteredGroups = filteredGroups.where((group) {
        return _products.any(
          (p) =>
              p.name.toLowerCase() == group.productName.toLowerCase() &&
              p.category.toLowerCase() == _selectedCategory!.toLowerCase(),
        );
      }).toList();
    }

    // Newest created date of any product with this name (used for the Date sort)
    final createdByName = <String, DateTime>{};
    for (final p in _products) {
      final key = p.name.toLowerCase();
      final existing = createdByName[key];
      if (existing == null || p.createdAt.isAfter(existing)) {
        createdByName[key] = p.createdAt;
      }
    }
    DateTime newestCreated(String name) =>
        createdByName[name.toLowerCase()] ?? DateTime(2000);

    // Apply sort
    filteredGroups.sort((a, b) {
      int result;
      switch (_sortField) {
        case ProductSortField.name:
          result = a.productName.toLowerCase().compareTo(
            b.productName.toLowerCase(),
          );
          break;
        case ProductSortField.stock:
          result = a.totalStock.compareTo(b.totalStock);
          break;
        case ProductSortField.price:
          result = a.maxSalesPrice.compareTo(b.maxSalesPrice);
          break;
        case ProductSortField.category:
          result = a.productName.toLowerCase().compareTo(
            b.productName.toLowerCase(),
          );
          break;
        case ProductSortField.createdDate:
          result = newestCreated(
            a.productName,
          ).compareTo(newestCreated(b.productName));
          break;
      }
      if (result != 0) return _sortAscending ? result : -result;
      return a.productName.toLowerCase().compareTo(b.productName.toLowerCase());
    });

    if (filteredGroups.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                _searchQuery.isNotEmpty
                    ? Icons.search_off_rounded
                    : Icons.inventory_2_outlined,
                size: 48,
                color: AppColors.accentSoft(context, 0.4),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _searchQuery.isNotEmpty
                  ? _localizations.noResultsFound
                  : _localizations.noProductsFound,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppColors.secondaryText(context),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent(context),
      onRefresh: _onRefresh,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: EdgeInsets.only(bottom: 100),
        itemCount: filteredGroups.length,
        itemBuilder: (context, index) {
          return _buildGroupedProductCard(filteredGroups[index]);
        },
      ),
    );
  }

  Widget _buildGroupedProductCard(GroupedProduct group) {
    final isLow = group.totalStock <= 5;

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppDepth.card(context),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: AppTheme.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 22,
            backgroundColor: isLow
                ? AppTheme.red.withValues(alpha: 0.15)
                : AppColors.action(context).withValues(alpha: 0.15),
            child: Icon(
              Icons.inventory_2_rounded,
              color: isLow ? AppTheme.red : AppColors.actionBright(context),
              size: 20,
            ),
          ),
          title: Text(
            group.productName,
            style: AppTextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isLow
                        ? AppTheme.red.withValues(alpha: 0.15)
                        : AppTheme.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Stock: ${group.totalStock}',
                    style: AppTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                      color: isLow ? AppTheme.red : AppTheme.green700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (group.hasMultipleVariants)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.blue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${group.variantCount} batches',
                      style: AppTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Poppins',
                        color: AppTheme.blue700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          children: [
            // Summary bar
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.accentSoft(context, 0.06),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildGroupInfoChip(
                    Icons.shopping_cart_outlined,
                    group.purchasePriceRange,
                    'Purchase',
                  ),
                  _buildGroupInfoChip(
                    Icons.sell_outlined,
                    group.salesPriceRange,
                    'Sell',
                  ),
                  _buildGroupInfoChip(
                    Icons.account_balance_wallet_outlined,
                    MoneyFormat.rupee(group.totalStockValue),
                    'Value',
                  ),
                ],
              ),
            ),
            // Batch rows
            ...group.subEntries.asMap().entries.map((mapEntry) {
              final i = mapEntry.key;
              final entry = mapEntry.value;
              final isEven = i % 2 == 0;

              return Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isEven
                      ? AppColors.card(context)
                      : AppColors.scaffold(context),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.border(context),
                      width: 0.5,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        entry.companyName.isNotEmpty ? entry.companyName : '-',
                        style: const AppTextStyle(
                          fontSize: 12,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        MoneyFormat.rupee(entry.purchasePrice),
                        style: const AppTextStyle(
                          fontSize: 12,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        MoneyFormat.rupee(entry.salesPrice),
                        style: AppTextStyle(
                          fontSize: 12,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: AppTheme.green700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        '${entry.stockQuantity}',
                        style: AppTextStyle(
                          fontSize: 12,
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          color: entry.stockQuantity <= 5
                              ? AppTheme.red
                              : AppColors.primaryText(context),
                        ),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupInfoChip(IconData icon, String value, String label) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.accent(context)),
            SizedBox(width: 4),
            Text(
              value,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: AppColors.accent(context),
              ),
            ),
          ],
        ),
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 10,
            color: AppColors.mutedText(context),
          ),
        ),
      ],
    );
  }

  // ━━━ PRODUCT DETAILS SHEET ━━━

  void _showProductDetails(ProductEntity product) {
    final isSynced = product.syncStatus == SyncStatus.synced;
    final isLowStock = product.currentStock <= (product.minStockLevel ?? 5);
    final isOutOfStock = product.currentStock <= 0;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.grey300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    // Avatar
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isOutOfStock
                              ? [AppTheme.error, AppTheme.toneRose]
                              : isLowStock
                              ? [AppTheme.orange400, AppTheme.orange300]
                              : [
                                  AppColors.action(context),
                                  AppColors.action(
                                    context,
                                  ).withValues(alpha: 0.7),
                                ],
                        ),
                      ),
                      child: Center(
                        child: Text(
                          product.name.isNotEmpty
                              ? product.name[0].toUpperCase()
                              : 'P',
                          style: AppTextStyle(
                            color: AppTheme.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16),
                    // Name + Sync status
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 20,
                              color: AppColors.accent(context),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          // Sync status badge
                          SyncStatusIcon(
                            isSynced: isSynced,
                            size: 16,
                            padded: false,
                          ),
                        ],
                      ),
                    ),
                    // Close button
                    DesktopDrawerHeader(
                  child: IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: AppColors.mutedText(context)),
                    ),
                ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: RepaintBoundary(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Stock status
                      if (isOutOfStock)
                        _buildWarningBanner(
                          icon: Icons.error_outline_rounded,
                          color: AppTheme.red,
                          message: _localizations.outOfStock,
                        )
                      else if (isLowStock)
                        _buildWarningBanner(
                          icon: Icons.warning_amber_rounded,
                          color: AppTheme.orange,
                          message: _localizations.lowStock,
                        ),

                      // Info cards
                      _buildInfoCard(
                        icon: Icons.business_rounded,
                        label: _localizations.company,
                        value: product.companyName.isNotEmpty
                            ? product.companyName
                            : '-',
                      ),
                      _buildInfoCard(
                        icon: Icons.category_rounded,
                        label: _localizations.category,
                        value: product.category.isNotEmpty
                            ? product.category
                            : '-',
                      ),
                      _buildInfoCard(
                        icon: Icons.barcode_reader,
                        label: 'Barcode',
                        value: product.barcode ?? '-',
                      ),

                      const SizedBox(height: 16),
                      // Price row
                      Row(
                        children: [
                          Expanded(
                            child: _buildPriceCard(
                              label: _localizations.purchasePrice,
                              value: MoneyFormat.rupee(product.purchasePrice),
                              color: AppColors.secondaryText(context),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildPriceCard(
                              label: _localizations.salesPrice,
                              value: MoneyFormat.rupee(product.salesPrice),
                              color: AppTheme.green700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Stock and GST row
                      Row(
                        children: [
                          Expanded(
                            child: _buildPriceCard(
                              label: _localizations.currentStock,
                              value: '${product.currentStock}',
                              color: isOutOfStock
                                  ? AppTheme.red700
                                  : isLowStock
                                  ? AppTheme.orange700
                                  : AppColors.action(context),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildPriceCard(
                              label: 'GST',
                              value:
                                  '${(product.cgstPercent + product.sgstPercent).toStringAsFixed(1)}%',
                              color: AppTheme.blue700,
                            ),
                          ),
                        ],
                      ),

                      // HSN Code
                      if (product.hsnCode != null &&
                          product.hsnCode!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _buildInfoCard(
                          icon: Icons.tag_rounded,
                          label: 'HSN Code',
                          value: product.hsnCode!,
                        ),
                      ],

                      // Description
                      if (product.description != null &&
                          product.description!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          _localizations.description,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.scaffold(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            product.description!,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              color: AppColors.primaryText(context),
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),
                      // Action buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _showEditProductSheet(product);
                              },
                              icon: Icon(Icons.edit_rounded),
                              label: Text(_localizations.edit),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.action(context),
                                side: BorderSide(
                                  color: AppColors.accent(context),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                _showDeleteConfirmation(product);
                              },
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: Text(_localizations.delete),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.red,
                                foregroundColor: AppTheme.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWarningBanner({
    required IconData icon,
    required Color color,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Text(
            message,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.accent(context), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                  ),
                ),
                Text(
                  value,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceCard({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ━━━ CONTEXT MENU ━━━

  void _showProductContextMenu(ProductEntity product) {
    showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  product.name,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.accent(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.visibility_rounded,
                  color: AppColors.accent(context),
                ),
                title: Text(
                  'View Details',
                  style: AppTextStyle(fontFamily: 'Poppins'),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showProductDetails(product);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.edit_rounded,
                  color: AppColors.accent(context),
                ),
                title: Text(
                  _localizations.edit,
                  style: const AppTextStyle(fontFamily: 'Poppins'),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showEditProductSheet(product);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.red,
                ),
                title: Text(
                  _localizations.delete,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppTheme.red,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteConfirmation(product);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ━━━ DELETE CONFIRMATION ━━━

  void _showDeleteConfirmation(ProductEntity product) {
    showAppDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          _localizations.deleteProduct,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
            color: AppColors.accent(context),
          ),
        ),
        content: Text(
          '${_localizations.deleteConfirmation} "${product.name}"?\n\n${_localizations.actionCannotBeUndone}',
          style: const AppTextStyle(fontFamily: 'Poppins'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              _localizations.cancel,
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                color: AppTheme.grey,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteProduct(product);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.red),
            child: Text(
              _localizations.delete,
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                color: AppTheme.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteProduct(ProductEntity product) async {
    try {
      await ProductOfflineController.instance.deleteProduct(product.id);
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.product,
      );
      ProductSyncService.instance.syncNow();

      if (mounted) {
        GlassyToast.show(
          context,
          _localizations.productDeletedSuccessfully,
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, '${_localizations.error}: $e', isError: true);
      }
    }
  }

  // ━━━ ADD PRODUCT SHEET ━━━

  void _showAddProductSheet() {
    final nameController = TextEditingController();
    final categoryController = TextEditingController();
    final purchasePriceController = TextEditingController();
    final salesPriceController = TextEditingController();
    final initialStockController = TextEditingController(text: '0');
    final cgstController = TextEditingController();
    final sgstController = TextEditingController();
    final hsnController = TextEditingController();
    final minStockController = TextEditingController();
    final descriptionController = TextEditingController();
    final sizeController = TextEditingController();
    final colorController = TextEditingController();
    final mrpController = TextEditingController();
    final compositionController = TextEditingController();
    final drugScheduleController = TextEditingController();
    final settings = PurchaseSettingsService.instance;
    final defaultBase =
        settings.isUnitAvailable(settings.defaultUnit) &&
            !PackUnitConversion.isKnownPackUnit(settings.defaultUnit)
        ? settings.defaultUnit
        : (settings.availableUnits.firstWhere(
            (u) => !PackUnitConversion.isKnownPackUnit(u),
            orElse: () => 'Pcs',
          ));
    final unitController = TextEditingController(text: defaultBase);
    final packUnitController = TextEditingController();
    // Empty until pack is chosen and shopkeeper enters items-in-pack.
    final unitsPerPackController = TextEditingController();
    final packSalesPriceController = TextEditingController();
    final innerUnitsPerPackController = TextEditingController();
    final customBottleSizeController = TextEditingController();
    final chainForm = UnitChainForm();
    var useNestedPack = false;
    var bottleSizeChip = '1ltr';
    var customBottleSizeUnit = 'ml';
    String selectedBaseUnit = defaultBase;
    String? selectedPackUnit;
    final List<ProductUomConversion> uomConversions = [];
    String? defaultPurchaseUnit;
    String? defaultSalesUnit;
    // Price / GST / HSN fields are intentionally omitted on add; purchase
    // stamps them via InventoryIntegrationService.processPurchase.

    // Company and supplier state
    Map<String, dynamic>? dialogSelectedCompany;
    Map<String, dynamic>? dialogSelectedSupplier;
    List<Map<String, dynamic>> dialogCompanies = [];
    List<Map<String, dynamic>> dialogSuppliers = [];

    // Custom fields
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final Map<String, TextEditingController> customTextControllers = {};
    final Map<String, dynamic> customFieldValues = {};

    // Initialize custom field controllers
    for (final column in customColumns) {
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        customTextControllers[column.id] = TextEditingController(
          text: column.defaultValue ?? '',
        );
      } else if (column.type == CustomColumnType.boolean) {
        customFieldValues[column.id] = column.defaultValue == 'true';
      } else if (column.type == CustomColumnType.dropdown) {
        customFieldValues[column.id] =
            column.defaultValue ??
            ((column.dropdownOptions?.isNotEmpty ?? false)
                ? column.dropdownOptions!.first
                : '');
      } else if (column.type == CustomColumnType.date) {
        customFieldValues[column.id] = column.defaultValue;
      }
    }

    // Load companies and suppliers
    loadCompaniesAndSuppliers() async {
      final companyEntities = await CompanyOfflineController.instance
          .getAllCompanies();
      dialogCompanies = companyEntities
          .map(
            (e) => {
              'id': e.serverId ?? e.id.toString(),
              'companyName': e.companyName,
            },
          )
          .toList();

      final supplierEntities = await SupplierOfflineController.instance
          .getAllSuppliers();
      dialogSuppliers = supplierEntities
          .map(
            (e) => {
              'id': e.serverId ?? e.id.toString(),
              'firstName': e.firstName,
              'lastName': e.lastName,
              'fullName': '${e.firstName} ${e.lastName}'.trim(),
            },
          )
          .toList();
    }

    loadCompaniesAndSuppliers();

    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scrollController) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AppFormSheetScaffold(
            scrollController: scrollController,
            icon: Icons.inventory_2_rounded,
            title: _localizations.addNewProduct,
            subtitle: _localizations.createNewProductRecord,
            onClose: () => Navigator.pop(context),
            footer: AppFormSheetFooter(
              cancelLabel: _localizations.cancel,
              onCancel: () => Navigator.pop(context),
              primaryLabel: _localizations.addProduct,
              primaryIcon: Icons.check_rounded,
              onPrimary: () => _saveNewProduct(
                nameController: nameController,
                categoryController: categoryController,
                purchasePriceController: purchasePriceController,
                salesPriceController: salesPriceController,
                initialStockController: initialStockController,
                cgstController: cgstController,
                sgstController: sgstController,
                hsnController: hsnController,
                minStockController: minStockController,
                descriptionController: descriptionController,
                sizeController: sizeController,
                colorController: colorController,
                mrpController: mrpController,
                compositionController: compositionController,
                drugScheduleController: drugScheduleController,
                unitController: unitController,
                packUnitController: packUnitController,
                unitsPerPackController: unitsPerPackController,
                packSalesPriceController: packSalesPriceController,
                useNestedPack: useNestedPack,
                chainForm: chainForm,
                innerUnitsPerPackController: innerUnitsPerPackController,
                bottleSizeChip: bottleSizeChip,
                customBottleSizeController: customBottleSizeController,
                customBottleSizeUnit: customBottleSizeUnit,
                // Prices/GST come from purchase; add always saves zero rates.
                applyGst: false,
                purchaseTaxInclusive: null,
                saleTaxInclusive: null,
                selectedCompany: dialogSelectedCompany,
                selectedSupplier: dialogSelectedSupplier,
                customColumns: customColumns,
                customTextControllers: customTextControllers,
                customFieldValues: customFieldValues,
                uomConversions: uomConversions,
                defaultPurchaseUnit: defaultPurchaseUnit,
                defaultSalesUnit: defaultSalesUnit,
              ),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormSectionTitle(_localizations.sectionBasicDetails),
                _buildTextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  label: _localizations.productName,
                  icon: Icons.inventory_2_outlined,
                ),
                const SizedBox(height: 12),
                // Company selector (+ quick add)
                _buildSelectorWithAdd(
                  addTooltip: _localizations.addNewCompany,
                  onAdd: () async {
                    final added = await QuickAddPartySheet.company(context);
                    if (added != null) {
                      addPickerItemIfAbsent(dialogCompanies, added.pickerItem);
                      setDialogState(
                        () => dialogSelectedCompany = added.pickerItem,
                      );
                    }
                  },
                  selector: _buildSelectorField(
                    label: _localizations.selectCompany,
                    value: dialogSelectedCompany?['companyName'],
                    icon: Icons.business_rounded,
                    onTap: () async {
                      final company = await _showCompanyPickerDialog(
                        context,
                        dialogCompanies,
                      );
                      if (company != null) {
                        addPickerItemIfAbsent(dialogCompanies, company);
                        setDialogState(() => dialogSelectedCompany = company);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                // Supplier selector (+ quick add)
                _buildSelectorWithAdd(
                  addTooltip: _localizations.addNewSupplier,
                  onAdd: () async {
                    final added = await QuickAddPartySheet.supplier(context);
                    if (added != null) {
                      addPickerItemIfAbsent(dialogSuppliers, added.pickerItem);
                      setDialogState(
                        () => dialogSelectedSupplier = added.pickerItem,
                      );
                    }
                  },
                  selector: _buildSelectorField(
                    label: _localizations.selectSupplier,
                    value: dialogSelectedSupplier?['fullName'],
                    icon: Icons.person_rounded,
                    onTap: () async {
                      final supplier = await _showSupplierPickerDialog(
                        context,
                        dialogSuppliers,
                      );
                      if (supplier != null) {
                        addPickerItemIfAbsent(dialogSuppliers, supplier);
                        setDialogState(() => dialogSelectedSupplier = supplier);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: categoryController,
                  textCapitalization: TextCapitalization.words,
                  label: _localizations.category,
                  icon: Icons.category_outlined,
                ),
                const SizedBox(height: 20),
                const FormSectionTitle('Garment / Medical details'),
                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        controller: sizeController,
                        label: 'Size',
                        icon: Icons.straighten_rounded,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTextField(
                        controller: colorController,
                        textCapitalization: TextCapitalization.words,
                        label: 'Color',
                        icon: Icons.palette_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: mrpController,
                  label: 'MRP',
                  icon: Icons.price_change_outlined,
                  keyboardType: TextInputType.number,
                  prefix: '₹ ',
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: compositionController,
                  textCapitalization: TextCapitalization.words,
                  label: 'Composition',
                  icon: Icons.science_outlined,
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: drugScheduleController,
                  label: 'Drug schedule (H / H1 / X)',
                  icon: Icons.medication_outlined,
                ),
                const SizedBox(height: 20),
                FormSectionTitle(_localizations.pricing),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _localizations.productPricesGstSetOnPurchaseHint,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ),
                _buildProductPackPricingSection(
                  setDialogState: setDialogState,
                  selectedBaseUnit: selectedBaseUnit,
                  selectedPackUnit: selectedPackUnit,
                  onBaseUnitChanged: (u) {
                    selectedBaseUnit = u;
                    unitController.text = u;
                  },
                  onPackUnitChanged: (pack) {
                    // Tapping the same master again keeps typed quantities.
                    final changed = pack != selectedPackUnit;
                    selectedPackUnit = pack;
                    packUnitController.text = pack ?? '';
                    if (changed) {
                      chainForm.load(
                        UnitCatalogService.instance.childrenOf(pack),
                      );
                    }
                    if (pack == null) {
                      unitsPerPackController.clear();
                      packSalesPriceController.clear();
                    } else {
                      final suggested =
                          PackUnitConversion.suggestedBaseUnitForPack(pack);
                      if (suggested != null &&
                          settings.isUnitAvailable(suggested)) {
                        selectedBaseUnit = suggested;
                        unitController.text = suggested;
                      }
                      final current = int.tryParse(
                        unitsPerPackController.text.trim(),
                      );
                      if (current == null || current <= 1) {
                        // Shop's usual count for a one-level master, else empty.
                        final usual = UnitCatalogService.instance.childrenOf(pack);
                        unitsPerPackController.text = usual.length == 1
                            ? '${usual.single.qty ?? ''}'
                            : '';
                      }
                      if (chainForm.isActive) {
                        useNestedPack = false;
                        selectedBaseUnit = chainForm.stockUnit!;
                        unitController.text = selectedBaseUnit;
                      }
                    }
                  },
                  unitsPerPackController: unitsPerPackController,
                  purchasePriceController: purchasePriceController,
                  salesPriceController: salesPriceController,
                  packSalesPriceController: packSalesPriceController,
                  useNestedPack: useNestedPack,
                  chainForm: chainForm,
                  innerUnitsPerPackController: innerUnitsPerPackController,
                  bottleSizeChip: bottleSizeChip,
                  onBottleSizeChipChanged: (v) => bottleSizeChip = v,
                  customBottleSizeController: customBottleSizeController,
                  customBottleSizeUnit: customBottleSizeUnit,
                  onCustomBottleSizeUnitChanged: (v) =>
                      customBottleSizeUnit = v,
                  initialStockController: initialStockController,
                  showInitialStock: true,
                  showPricingFields: false,
                  uomConversions: uomConversions,
                  defaultPurchaseUnit: defaultPurchaseUnit,
                  defaultSalesUnit: defaultSalesUnit,
                  onDefaultPurchaseUnitChanged: (u) => defaultPurchaseUnit = u,
                  onDefaultSalesUnitChanged: (u) => defaultSalesUnit = u,
                  onUomConversionsChanged: (rows) {
                    uomConversions
                      ..clear()
                      ..addAll(rows);
                  },
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  controller: minStockController,
                  label: _localizations.minStockLevel,
                  icon: Icons.notifications_active_outlined,
                  keyboardType: TextInputType.number,
                  helperText: _localizations.minStockLevelHint,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: 20),
                FormSectionTitle(_localizations.description),
                _buildTextField(
                  controller: descriptionController,
                  textCapitalization: TextCapitalization.sentences,
                  label:
                      '${_localizations.description} (${_localizations.optional})',
                  icon: Icons.notes_rounded,
                  maxLines: 3,
                ),
                // Custom fields
                if (customColumns.isNotEmpty) ...[
                  SizedBox(height: 16),
                  Text(
                    'Custom Fields',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppColors.accent(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...customColumns.map(
                    (column) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildCustomFieldWidget(
                        column,
                        customTextControllers[column.id],
                        customFieldValues,
                        setDialogState,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sheetFooter(
    BuildContext context, {
    required bool desktop,
    required Widget primary,
  }) {
    final cancel = OutlinedButton(
      onPressed: () => Navigator.pop(context),
      style: OutlinedButton.styleFrom(
        foregroundColor: desktop
            ? AppColors.primaryText(context)
            : AppTheme.grey700,
        side: BorderSide(
          color: desktop ? AppColors.border(context) : AppColors.border(context),
        ),
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(desktop ? 28 : 12),
        ),
        textStyle: const AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Text(_localizations.cancel),
    );
    final row = Row(
      children: [
        Expanded(child: cancel),
        const SizedBox(width: 12),
        if (desktop) Expanded(child: primary) else primary,
      ],
    );
    if (desktop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: primary,
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(child: row),
    );
  }

  Widget _buildApplyGstToggle({
    required bool applyGst,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!applyGst),
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Checkbox(
            value: applyGst,
            onChanged: (value) => onChanged(value ?? false),
            activeColor: AppColors.action(context),
            checkColor: AppTheme.white,
            side: BorderSide(color: AppColors.border(context)),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _localizations.applyGst,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText(context),
                  ),
                ),
                Text(
                  _localizations.applyGstHint,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveNewProduct({
    required TextEditingController nameController,
    required TextEditingController categoryController,
    required TextEditingController purchasePriceController,
    required TextEditingController salesPriceController,
    required TextEditingController initialStockController,
    required TextEditingController cgstController,
    required TextEditingController sgstController,
    required TextEditingController hsnController,
    required TextEditingController minStockController,
    required TextEditingController descriptionController,
    required TextEditingController sizeController,
    required TextEditingController colorController,
    required TextEditingController mrpController,
    required TextEditingController compositionController,
    required TextEditingController drugScheduleController,
    required TextEditingController unitController,
    required TextEditingController packUnitController,
    required TextEditingController unitsPerPackController,
    required TextEditingController packSalesPriceController,
    bool useNestedPack = false,
    required UnitChainForm chainForm,
    TextEditingController? innerUnitsPerPackController,
    String bottleSizeChip = '1ltr',
    TextEditingController? customBottleSizeController,
    String customBottleSizeUnit = 'ml',
    required bool applyGst,
    bool? purchaseTaxInclusive,
    bool? saleTaxInclusive,
    Map<String, dynamic>? selectedCompany,
    Map<String, dynamic>? selectedSupplier,
    required List<CustomColumn> customColumns,
    required Map<String, TextEditingController> customTextControllers,
    required Map<String, dynamic> customFieldValues,
    List<ProductUomConversion> uomConversions = const [],
    String? defaultPurchaseUnit,
    String? defaultSalesUnit,
  }) async {
    // Validate
    final name = nameController.text.trim();
    if (name.isEmpty) {
      GlassyToast.show(
        context,
        'Product name is required',
        kind: GlassyToastKind.warning,
      );
      return;
    }

    // Prices + GST/HSN are collected on purchase; processPurchase stamps the
    // product master (salesPrice when still 0; GST via shouldStampProductGst).
    // Controllers remain in the signature for call-site stability / edit parity.
    final purchasePrice =
        double.tryParse(purchasePriceController.text.trim()) ?? 0.0;
    final salesPrice = double.tryParse(salesPriceController.text.trim()) ?? 0.0;
    final enteredStock = Qty.tryParse(initialStockController.text) ?? 0.0;
    // Add sheet hides price/GST fields; empty controllers → 0 / no HSN.
    final cgstVal = applyGst
        ? (double.tryParse(cgstController.text) ?? 0.0)
        : 0.0;
    final sgstVal = applyGst
        ? (double.tryParse(sgstController.text) ?? 0.0)
        : 0.0;
    final hsnVal = applyGst ? hsnController.text.trim() : '';
    if ((cgstVal > 0 || sgstVal > 0) && hsnVal.isEmpty) {
      GlassyToast.show(
        context,
        'HSN Code is required when GST is applied',
        isError: true,
      );
      return;
    }

    // Collect custom field values
    final Map<String, dynamic> finalCustomFields = {};
    for (final column in customColumns) {
      String? value;
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        value = customTextControllers[column.id]?.text.trim();
      } else if (column.type == CustomColumnType.boolean) {
        value = (customFieldValues[column.id] ?? false).toString();
      } else if (column.type == CustomColumnType.dropdown ||
          column.type == CustomColumnType.date) {
        value = customFieldValues[column.id]?.toString();
      }
      if (value != null && value.isNotEmpty) {
        finalCustomFields[column.id] = value;
      }
    }

    String? customFieldsJson;
    if (finalCustomFields.isNotEmpty) {
      customFieldsJson = jsonEncode(finalCustomFields);
    }

    try {
      final sizeVal = sizeController.text.trim();
      final colorVal = colorController.text.trim();
      final compositionVal = compositionController.text.trim();
      final scheduleVal = drugScheduleController.text.trim();
      final mrpVal = double.tryParse(mrpController.text.trim());
      final unitVal = unitController.text.trim();
      final packUnitVal = packUnitController.text.trim();
      String? nestedInnerUnit;
      int? nestedInnerCount;
      double? nestedBasePerInner;
      var unitsPerPackVal = PackUnitConversion.normalizeUnitsPerPack(
        int.tryParse(unitsPerPackController.text.trim()),
      );
      final chain = packUnitVal.isEmpty ? null : chainForm.fields;
      if (packUnitVal.isNotEmpty && chainForm.isActive) {
        if (chain == null) {
          GlassyToast.show(
            context,
            _localizations.unitChainEnterAll,
            isError: true,
          );
          return;
        }
        unitsPerPackVal = chain.unitsPerPack;
        nestedInnerUnit = chain.innerUnit;
        nestedInnerCount = chain.innerUnitsPerPack;
        nestedBasePerInner = chain.baseQtyPerInner;
      } else if (useNestedPack) {
        nestedInnerUnit = _localizations.innerUnitBottle;
        nestedInnerCount =
            int.tryParse(innerUnitsPerPackController?.text.trim() ?? '') ?? 0;
        double? sizeValue;
        var sizeUnit = 'Ltr';
        switch (bottleSizeChip) {
          case '500ml':
            sizeValue = 500;
            sizeUnit = 'ml';
            break;
          case '1ltr':
            sizeValue = 1;
            sizeUnit = 'Ltr';
            break;
          case 'custom':
            sizeValue = double.tryParse(
              customBottleSizeController?.text.trim() ?? '',
            );
            sizeUnit = customBottleSizeUnit;
            break;
        }
        nestedBasePerInner = (sizeValue != null && sizeValue > 0)
            ? PackUnitConversion.baseQtyPerInnerFromSize(
                sizeValue: sizeValue,
                sizeUnit: sizeUnit,
                stockUnit: unitVal,
              )
            : 0.0;
        if (nestedInnerCount < 1 || nestedBasePerInner <= 0) {
          GlassyToast.show(
            context,
            _localizations.nestedPackEnterHint(
              packLabel: packUnitVal.isNotEmpty ? packUnitVal : 'pack',
              innerUnit: nestedInnerUnit,
            ),
            isError: true,
          );
          return;
        }
        unitsPerPackVal = PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: nestedInnerCount,
          baseQtyPerInner: nestedBasePerInner,
        );
      }
      final packSalesParsed = double.tryParse(
        packSalesPriceController.text.trim(),
      );
      if (packUnitVal.isNotEmpty &&
          !useNestedPack &&
          chain == null &&
          (unitsPerPackController.text.trim().isEmpty ||
              unitsPerPackVal <= 1)) {
        GlassyToast.show(
          context,
          _localizations.enterUnitsPerPackHint(
            unitLabel: unitVal.isNotEmpty ? unitVal : 'unit',
            packLabel: packUnitVal,
          ),
          isError: true,
        );
        return;
      }
      // Same contract as purchase: inventory/ledger always store base units.
      final sellingAsPack = PackUnitConversion.hasPack(
        packUnit: packUnitVal,
        unitsPerPack: unitsPerPackVal,
      );
      if (sellingAsPack && PackUnitConversion.isKnownPackUnit(unitVal)) {
        GlassyToast.show(
          context,
          'Stock unit must be the unit inside the pack (e.g. Kg, Tablet), not $unitVal',
          isError: true,
        );
        return;
      }
      final initialStock = sellingAsPack
          ? PackUnitConversion.toBaseQuantity(enteredStock, unitsPerPackVal)
          : enteredStock;
      // purchasePrice / salesPrice are always per base unit (like purchase page).
      final descriptionVal = descriptionController.text.trim();
      final minStockVal = int.tryParse(minStockController.text.trim());
      final newProduct = await ProductOfflineController.instance.addProduct(
        name: name,
        companyName: selectedCompany?['companyName'] ?? '',
        category: categoryController.text.trim(),
        purchasePrice: purchasePrice,
        salesPrice: salesPrice,
        currentStock: initialStock,
        description: descriptionVal.isEmpty ? null : descriptionVal,
        minStockLevel: minStockVal,
        cgstPercent: cgstVal,
        sgstPercent: sgstVal,
        hsnCode: hsnVal.isNotEmpty ? hsnVal : null,
        purchaseTaxInclusive: applyGst ? purchaseTaxInclusive : null,
        saleTaxInclusive: applyGst ? saleTaxInclusive : null,
        defaultSupplierId: selectedSupplier?['id'],
        defaultSupplierName: selectedSupplier?['fullName'],
        customFieldsJson: customFieldsJson,
        size: sizeVal.isNotEmpty ? sizeVal : null,
        color: colorVal.isNotEmpty ? colorVal : null,
        mrp: mrpVal,
        composition: compositionVal.isNotEmpty ? compositionVal : null,
        drugSchedule: scheduleVal.isNotEmpty ? scheduleVal : null,
        unit: unitVal.isNotEmpty ? unitVal : null,
        packUnit: sellingAsPack ? packUnitVal : null,
        unitsPerPack: sellingAsPack ? unitsPerPackVal : 1,
        packSalesPrice:
            sellingAsPack && packSalesParsed != null && packSalesParsed > 0
            ? packSalesParsed
            : null,
        innerUnit: sellingAsPack && (useNestedPack || chain != null)
            ? nestedInnerUnit
            : null,
        innerUnitsPerPack: sellingAsPack && (useNestedPack || chain != null)
            ? nestedInnerCount
            : null,
        baseQtyPerInner: sellingAsPack && (useNestedPack || chain != null)
            ? nestedBasePerInner
            : null,
        defaultPurchaseUnit: defaultPurchaseUnit?.trim().isNotEmpty == true
            ? defaultPurchaseUnit!.trim()
            : null,
        defaultSalesUnit: defaultSalesUnit?.trim().isNotEmpty == true
            ? defaultSalesUnit!.trim()
            : chain?.stockUnit,
        uomConversionsJson: ProductUomConversion.encode([
          ...uomConversions,
          ...?chain?.levels,
        ]),
      );

      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.product,
      );
      ProductSyncService.instance.syncNow();

      if (mounted) {
        Navigator.pop(context);
        GlassyToast.show(context, '#${newProduct.indexNo}');
      }
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, '${_localizations.error}: $e', isError: true);
      }
    }
  }

  // ━━━ EDIT PRODUCT SHEET ━━━

  void _showEditProductSheet(ProductEntity product) {
    final nameController = TextEditingController(text: product.name);
    final categoryController = TextEditingController(text: product.category);
    final companyController = TextEditingController(text: product.companyName);
    final purchasePriceController = TextEditingController(
      text: MoneyFormat.amount(product.purchasePrice),
    );
    final salesPriceController = TextEditingController(
      text: MoneyFormat.amount(product.salesPrice),
    );
    final cgstController = TextEditingController(
      text: product.cgstPercent.toString(),
    );
    final sgstController = TextEditingController(
      text: product.sgstPercent.toString(),
    );
    final hsnController = TextEditingController(text: product.hsnCode ?? '');
    final minStockController = TextEditingController(
      text: product.minStockLevel?.toString() ?? '',
    );
    final descriptionController = TextEditingController(
      text: product.description ?? '',
    );
    final sizeController = TextEditingController(text: product.size ?? '');
    final colorController = TextEditingController(text: product.color ?? '');
    final mrpController = TextEditingController(
      text: product.mrp != null ? product.mrp.toString() : '',
    );
    final compositionController = TextEditingController(
      text: product.composition ?? '',
    );
    final drugScheduleController = TextEditingController(
      text: product.drugSchedule ?? '',
    );
    final settings = PurchaseSettingsService.instance;
    final initialBase =
        (product.unit != null && product.unit!.trim().isNotEmpty)
        ? product.unit!.trim()
        : (settings.isUnitAvailable(settings.defaultUnit) &&
                  !PackUnitConversion.isKnownPackUnit(settings.defaultUnit)
              ? settings.defaultUnit
              : 'Pcs');
    final unitController = TextEditingController(text: initialBase);
    final hasExistingPack = PackUnitConversion.hasPack(
      packUnit: product.packUnit,
      unitsPerPack: product.unitsPerPack,
    );
    final packUnitController = TextEditingController(
      text: hasExistingPack ? (product.packUnit ?? '') : '',
    );
    final unitsPerPackController = TextEditingController(
      text:
          hasExistingPack && product.unitsPerPack > 1 && !product.hasNestedPack
          ? '${product.unitsPerPack}'
          : '',
    );
    final packSalesPriceController = TextEditingController(
      text: product.packSalesPrice != null && product.packSalesPrice! > 0
          ? product.packSalesPrice!.toString()
          : '',
    );
    final innerUnitsPerPackController = TextEditingController(
      text: product.hasNestedPack ? '${product.innerUnitsPerPack}' : '',
    );
    final customBottleSizeController = TextEditingController();
    // Bunch → Box → Bottle → ml products edit each level by name; the older
    // "bottles in a box" products keep their own fields.
    final savedChain = UnitChain.fromProduct(
      stockUnit: product.unit,
      packUnit: product.packUnit,
      unitsPerPack: product.unitsPerPack,
      innerUnit: product.innerUnit,
      innerUnitsPerPack: product.innerUnitsPerPack,
      baseQtyPerInner: product.baseQtyPerInner,
      uomConversionsJson: product.uomConversionsJson,
      catalogChildren: UnitCatalogService.instance.childrenOf(
        product.packUnit,
      ),
    );
    final chainForm = UnitChainForm()..load(savedChain);
    var useNestedPack = product.hasNestedPack && !chainForm.isActive;
    var bottleSizeChip = '1ltr';
    var customBottleSizeUnit = 'ml';
    if (product.hasNestedPack) {
      final qty = product.baseQtyPerInner!;
      final stock = (product.unit ?? '').trim().toLowerCase();
      if ((stock == 'ltr' || stock == 'l') && (qty - 1).abs() < 1e-9) {
        bottleSizeChip = '1ltr';
      } else if ((stock == 'ltr' || stock == 'l') && (qty - 0.5).abs() < 1e-9) {
        bottleSizeChip = '500ml';
      } else if (stock == 'ml' && (qty - 500).abs() < 1e-9) {
        bottleSizeChip = '500ml';
      } else if (stock == 'ml' && (qty - 1000).abs() < 1e-9) {
        bottleSizeChip = '1ltr';
      } else {
        bottleSizeChip = 'custom';
        customBottleSizeController.text = qty == qty.roundToDouble()
            ? qty.toInt().toString()
            : '$qty';
        customBottleSizeUnit = (stock == 'ml') ? 'ml' : 'Ltr';
      }
    }
    String selectedBaseUnit = initialBase;
    String? selectedPackUnit = hasExistingPack
        ? product.packUnit?.trim()
        : null;
    final List<ProductUomConversion> uomConversions =
        ProductUomConversion.decode(
          product.uomConversionsJson,
        ).where((c) => !chainForm.isActive || !c.isLevel).toList();
    String? defaultPurchaseUnit = product.defaultPurchaseUnit;
    String? defaultSalesUnit = product.defaultSalesUnit;
    var applyGst =
        product.cgstPercent > 0 ||
        product.sgstPercent > 0 ||
        (product.hsnCode != null && product.hsnCode!.isNotEmpty);
    bool? purchaseTaxInclusive = product.purchaseTaxInclusive;
    bool? saleTaxInclusive = product.saleTaxInclusive;

    // Sync CGST and SGST values
    bool isSyncingGst = false;
    cgstController.addListener(() {
      if (!isSyncingGst && cgstController.text != sgstController.text) {
        isSyncingGst = true;
        sgstController.text = cgstController.text;
        isSyncingGst = false;
      }
    });
    sgstController.addListener(() {
      if (!isSyncingGst && sgstController.text != cgstController.text) {
        isSyncingGst = true;
        cgstController.text = sgstController.text;
        isSyncingGst = false;
      }
    });

    // Custom fields
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final Map<String, TextEditingController> customTextControllers = {};
    final Map<String, dynamic> customFieldValues = {};

    // Parse existing custom fields
    Map<String, dynamic> existingCustomFields = {};
    if (product.customFieldsJson != null &&
        product.customFieldsJson!.isNotEmpty) {
      try {
        existingCustomFields =
            jsonDecode(product.customFieldsJson!) as Map<String, dynamic>;
      } catch (_) {}
    }

    // Initialize controllers
    for (final column in customColumns) {
      final existingValue = existingCustomFields[column.id]?.toString();
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        customTextControllers[column.id] = TextEditingController(
          text: existingValue ?? column.defaultValue ?? '',
        );
      } else if (column.type == CustomColumnType.boolean) {
        customFieldValues[column.id] =
            existingValue == 'true' ||
            (existingValue == null && column.defaultValue == 'true');
      } else if (column.type == CustomColumnType.dropdown) {
        customFieldValues[column.id] =
            existingValue ??
            column.defaultValue ??
            ((column.dropdownOptions?.isNotEmpty ?? false)
                ? column.dropdownOptions!.first
                : '');
      } else if (column.type == CustomColumnType.date) {
        customFieldValues[column.id] = existingValue ?? column.defaultValue;
      }
    }

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final desktop = DesktopCanvas.isDesktopPlatform;
          final sheet = Column(
            children: [
              if (!desktop)
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.grey300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, desktop ? 20 : 16, 16, 16),
                child: Row(
                  children: [
                    Text(
                      _localizations.editProduct,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: AppColors.accent(context),
                      ),
                    ),
                    if (!desktop) ...[
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.close_rounded,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: RepaintBoundary(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FormSectionTitle(_localizations.sectionBasicDetails),
                      _buildTextField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        label: _localizations.productName,
                        icon: Icons.inventory_2_outlined,
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: companyController,
                        textCapitalization: TextCapitalization.words,
                        label: _localizations.companyName,
                        icon: Icons.business_rounded,
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: categoryController,
                        textCapitalization: TextCapitalization.words,
                        label: _localizations.category,
                        icon: Icons.category_outlined,
                      ),
                      const SizedBox(height: 20),
                      const FormSectionTitle('Garment / Medical details'),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: sizeController,
                              label: 'Size',
                              icon: Icons.straighten_rounded,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildTextField(
                              controller: colorController,
                              textCapitalization: TextCapitalization.words,
                              label: 'Color',
                              icon: Icons.palette_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: mrpController,
                        label: 'MRP',
                        icon: Icons.price_change_outlined,
                        keyboardType: TextInputType.number,
                        prefix: '₹ ',
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: compositionController,
                        textCapitalization: TextCapitalization.words,
                        label: 'Composition',
                        icon: Icons.science_outlined,
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: drugScheduleController,
                        label: 'Drug schedule (H / H1 / X)',
                        icon: Icons.medication_outlined,
                      ),
                      const SizedBox(height: 20),
                      FormSectionTitle(_localizations.pricing),
                      _buildProductPackPricingSection(
                        setDialogState: setDialogState,
                        selectedBaseUnit: selectedBaseUnit,
                        selectedPackUnit: selectedPackUnit,
                        onBaseUnitChanged: (u) {
                          selectedBaseUnit = u;
                          unitController.text = u;
                        },
                        onPackUnitChanged: (pack) {
                          // Existing stock must not be re-read in another unit.
                          final chain = UnitCatalogService.instance.childrenOf(
                            pack,
                          );
                          final stockUnit = product.unit?.trim() ?? '';
                          if (chain.length > 1 &&
                              product.currentStock > 0 &&
                              stockUnit.isNotEmpty &&
                              !PurchaseSettingsService.unitNamesMatch(
                                stockUnit,
                                chain.last.unit,
                              )) {
                            GlassyToast.show(
                              context,
                              _localizations.unitChainStockMismatch(
                                stockUnit,
                                chain.last.unit,
                              ),
                              kind: GlassyToastKind.warning,
                            );
                            return;
                          }
                          // Its own master brings back the product's own
                          // quantities; tapping it again keeps typed ones.
                          if (pack != selectedPackUnit) {
                            final ownPack =
                                PurchaseSettingsService.unitNamesMatch(
                                  pack ?? '',
                                  product.packUnit ?? '',
                                );
                            chainForm.load(
                              ownPack && savedChain != null
                                  ? savedChain
                                  : UnitCatalogService.instance.childrenOf(
                                      pack,
                                    ),
                            );
                            useNestedPack = ownPack &&
                                product.hasNestedPack &&
                                !chainForm.isActive;
                          }
                          selectedPackUnit = pack;
                          packUnitController.text = pack ?? '';
                          if (pack == null) {
                            unitsPerPackController.clear();
                            packSalesPriceController.clear();
                          } else {
                            final suggested =
                                PackUnitConversion.suggestedBaseUnitForPack(
                                  pack,
                                );
                            if (suggested != null &&
                                settings.isUnitAvailable(suggested)) {
                              selectedBaseUnit = suggested;
                              unitController.text = suggested;
                            }
                            final current = int.tryParse(
                              unitsPerPackController.text.trim(),
                            );
                            if (current == null || current <= 1) {
                              // Shop's usual count for a one-level master, else empty.
                              final usual = UnitCatalogService.instance.childrenOf(pack);
                              unitsPerPackController.text = usual.length == 1
                                  ? '${usual.single.qty ?? ''}'
                                  : '';
                            }
                            if (chainForm.isActive) {
                              useNestedPack = false;
                              selectedBaseUnit = chainForm.stockUnit!;
                              unitController.text = selectedBaseUnit;
                            }
                          }
                        },
                        unitsPerPackController: unitsPerPackController,
                        purchasePriceController: purchasePriceController,
                        salesPriceController: salesPriceController,
                        packSalesPriceController: packSalesPriceController,
                        useNestedPack: useNestedPack,
                        chainForm: chainForm,
                        innerUnitsPerPackController:
                            innerUnitsPerPackController,
                        bottleSizeChip: bottleSizeChip,
                        onBottleSizeChipChanged: (v) => bottleSizeChip = v,
                        customBottleSizeController: customBottleSizeController,
                        customBottleSizeUnit: customBottleSizeUnit,
                        onCustomBottleSizeUnitChanged: (v) =>
                            customBottleSizeUnit = v,
                        showInitialStock: false,
                        uomConversions: uomConversions,
                        defaultPurchaseUnit: defaultPurchaseUnit,
                        defaultSalesUnit: defaultSalesUnit,
                        onDefaultPurchaseUnitChanged: (u) =>
                            defaultPurchaseUnit = u,
                        onDefaultSalesUnitChanged: (u) => defaultSalesUnit = u,
                        onUomConversionsChanged: (rows) {
                          uomConversions
                            ..clear()
                            ..addAll(rows);
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildTextField(
                        controller: minStockController,
                        label: _localizations.minStockLevel,
                        icon: Icons.notifications_active_outlined,
                        keyboardType: TextInputType.number,
                        helperText: _localizations.minStockLevelHint,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                      const SizedBox(height: 20),
                      FormSectionTitle(_localizations.sectionTaxDetails),
                      _buildApplyGstToggle(
                        applyGst: applyGst,
                        onChanged: (value) =>
                            setDialogState(() => applyGst = value),
                      ),
                      if (applyGst) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTextField(
                                controller: cgstController,
                                label: 'CGST %',
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTextField(
                                controller: sgstController,
                                label: 'SGST %',
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: hsnController,
                          label: 'HSN Code',
                          icon: Icons.tag_rounded,
                          keyboardType: TextInputType.number,
                          maxLength: 8,
                        ),
                        const SizedBox(height: 12),
                        _buildProductGstModeSelector(
                          label: _localizations.purchaseGstMode,
                          value: purchaseTaxInclusive,
                          onChanged: (v) =>
                              setDialogState(() => purchaseTaxInclusive = v),
                        ),
                        const SizedBox(height: 10),
                        _buildProductGstModeSelector(
                          label: _localizations.saleGstMode,
                          value: saleTaxInclusive,
                          onChanged: (v) =>
                              setDialogState(() => saleTaxInclusive = v),
                        ),
                      ],
                      const SizedBox(height: 12),
                      // Current stock (read-only) — always base units for ledger
                      Container(
                        padding: EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.chipFill(context),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border(context)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_rounded,
                              color: AppColors.mutedText(context),
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _localizations.currentStock,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppColors.mutedText(context),
                                    ),
                                  ),
                                  Text(
                                    '${PackUnitConversion.formatStockLabel(baseStock: product.currentStock, baseUnit: selectedBaseUnit, packUnit: selectedPackUnit, unitsPerPack: int.tryParse(unitsPerPackController.text.trim()) ?? product.unitsPerPack)} (Read Only)',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      FormSectionTitle(_localizations.description),
                      _buildTextField(
                        controller: descriptionController,
                        textCapitalization: TextCapitalization.sentences,
                        label:
                            '${_localizations.description} (${_localizations.optional})',
                        icon: Icons.notes_rounded,
                        maxLines: 3,
                      ),
                      // Custom fields
                      if (customColumns.isNotEmpty) ...[
                        SizedBox(height: 16),
                        Text(
                          'Custom Fields',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.accent(context),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...customColumns.map(
                          (column) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildCustomFieldWidget(
                              column,
                              customTextControllers[column.id],
                              customFieldValues,
                              setDialogState,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  )),
                ),
              ),
              _sheetFooter(
                context,
                desktop: desktop,
                primary: AppPillButton(
                  label: _localizations.update,
                  icon: Icons.check_rounded,
                  expanded: desktop,
                  onPressed: () => _updateProduct(
                    product: product,
                    nameController: nameController,
                    companyController: companyController,
                    categoryController: categoryController,
                    purchasePriceController: purchasePriceController,
                    salesPriceController: salesPriceController,
                    cgstController: cgstController,
                    sgstController: sgstController,
                    hsnController: hsnController,
                    minStockController: minStockController,
                    descriptionController: descriptionController,
                    sizeController: sizeController,
                    colorController: colorController,
                    mrpController: mrpController,
                    compositionController: compositionController,
                    drugScheduleController: drugScheduleController,
                    unitController: unitController,
                    packUnitController: packUnitController,
                    unitsPerPackController: unitsPerPackController,
                    packSalesPriceController: packSalesPriceController,
                    useNestedPack: useNestedPack,
                    chainForm: chainForm,
                    innerUnitsPerPackController: innerUnitsPerPackController,
                    bottleSizeChip: bottleSizeChip,
                    customBottleSizeController: customBottleSizeController,
                    customBottleSizeUnit: customBottleSizeUnit,
                    applyGst: applyGst,
                    purchaseTaxInclusive: purchaseTaxInclusive,
                    saleTaxInclusive: saleTaxInclusive,
                    customColumns: customColumns,
                    customTextControllers: customTextControllers,
                    customFieldValues: customFieldValues,
                    uomConversions: uomConversions,
                    defaultPurchaseUnit: defaultPurchaseUnit,
                    defaultSalesUnit: defaultSalesUnit,
                  ),
                ),
              ),
            ],
          );
          return desktop
              ? sheet
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Container(
                    height: MediaQuery.of(context).size.height * 0.85,
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    child: sheet,
                  ),
                );
        },
      ),
    );
  }

  Future<void> _updateProduct({
    required ProductEntity product,
    required TextEditingController nameController,
    required TextEditingController companyController,
    required TextEditingController categoryController,
    required TextEditingController purchasePriceController,
    required TextEditingController salesPriceController,
    required TextEditingController cgstController,
    required TextEditingController sgstController,
    required TextEditingController hsnController,
    required TextEditingController minStockController,
    required TextEditingController descriptionController,
    required TextEditingController sizeController,
    required TextEditingController colorController,
    required TextEditingController mrpController,
    required TextEditingController compositionController,
    required TextEditingController drugScheduleController,
    required TextEditingController unitController,
    required TextEditingController packUnitController,
    required TextEditingController unitsPerPackController,
    required TextEditingController packSalesPriceController,
    bool useNestedPack = false,
    required UnitChainForm chainForm,
    TextEditingController? innerUnitsPerPackController,
    String bottleSizeChip = '1ltr',
    TextEditingController? customBottleSizeController,
    String customBottleSizeUnit = 'ml',
    required bool applyGst,
    bool? purchaseTaxInclusive,
    bool? saleTaxInclusive,
    required List<CustomColumn> customColumns,
    required Map<String, TextEditingController> customTextControllers,
    required Map<String, dynamic> customFieldValues,
    List<ProductUomConversion> uomConversions = const [],
    String? defaultPurchaseUnit,
    String? defaultSalesUnit,
  }) async {
    // Validate
    final name = nameController.text.trim();
    if (name.isEmpty) {
      GlassyToast.show(
        context,
        'Product name is required',
        kind: GlassyToastKind.warning,
      );
      return;
    }

    final purchasePrice = double.tryParse(purchasePriceController.text) ?? 0.0;
    final salesPrice = double.tryParse(salesPriceController.text) ?? 0.0;
    final cgstVal = applyGst
        ? (double.tryParse(cgstController.text) ?? 0.0)
        : 0.0;
    final sgstVal = applyGst
        ? (double.tryParse(sgstController.text) ?? 0.0)
        : 0.0;
    final hsnVal = applyGst ? hsnController.text.trim() : '';

    // Validate HSN
    if ((cgstVal > 0 || sgstVal > 0) && hsnVal.isEmpty) {
      GlassyToast.show(
        context,
        'HSN Code is required when GST is applied',
        isError: true,
      );
      return;
    }

    // Collect custom field values
    final Map<String, dynamic> finalCustomFields = {};
    for (final column in customColumns) {
      String? value;
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        value = customTextControllers[column.id]?.text.trim();
      } else if (column.type == CustomColumnType.boolean) {
        value = (customFieldValues[column.id] ?? false).toString();
      } else if (column.type == CustomColumnType.dropdown ||
          column.type == CustomColumnType.date) {
        value = customFieldValues[column.id]?.toString();
      }
      if (value != null && value.isNotEmpty) {
        finalCustomFields[column.id] = value;
      }
    }

    String? customFieldsJson;
    if (finalCustomFields.isNotEmpty) {
      customFieldsJson = jsonEncode(finalCustomFields);
    }

    try {
      final sizeVal = sizeController.text.trim();
      final colorVal = colorController.text.trim();
      final compositionVal = compositionController.text.trim();
      final scheduleVal = drugScheduleController.text.trim();
      final mrpVal = double.tryParse(mrpController.text.trim());
      final unitVal = unitController.text.trim();
      final packUnitVal = packUnitController.text.trim();
      String? nestedInnerUnit;
      int? nestedInnerCount;
      double? nestedBasePerInner;
      var unitsPerPackVal = PackUnitConversion.normalizeUnitsPerPack(
        int.tryParse(unitsPerPackController.text.trim()),
      );
      final chain = packUnitVal.isEmpty ? null : chainForm.fields;
      if (packUnitVal.isNotEmpty && chainForm.isActive) {
        if (chain == null) {
          GlassyToast.show(
            context,
            _localizations.unitChainEnterAll,
            isError: true,
          );
          return;
        }
        unitsPerPackVal = chain.unitsPerPack;
        nestedInnerUnit = chain.innerUnit;
        nestedInnerCount = chain.innerUnitsPerPack;
        nestedBasePerInner = chain.baseQtyPerInner;
      } else if (useNestedPack) {
        nestedInnerUnit = _localizations.innerUnitBottle;
        nestedInnerCount =
            int.tryParse(innerUnitsPerPackController?.text.trim() ?? '') ?? 0;
        double? sizeValue;
        var sizeUnit = 'Ltr';
        switch (bottleSizeChip) {
          case '500ml':
            sizeValue = 500;
            sizeUnit = 'ml';
            break;
          case '1ltr':
            sizeValue = 1;
            sizeUnit = 'Ltr';
            break;
          case 'custom':
            sizeValue = double.tryParse(
              customBottleSizeController?.text.trim() ?? '',
            );
            sizeUnit = customBottleSizeUnit;
            break;
        }
        nestedBasePerInner = (sizeValue != null && sizeValue > 0)
            ? PackUnitConversion.baseQtyPerInnerFromSize(
                sizeValue: sizeValue,
                sizeUnit: sizeUnit,
                stockUnit: unitVal,
              )
            : 0.0;
        if (nestedInnerCount < 1 || nestedBasePerInner <= 0) {
          GlassyToast.show(
            context,
            _localizations.nestedPackEnterHint(
              packLabel: packUnitVal.isNotEmpty ? packUnitVal : 'pack',
              innerUnit: nestedInnerUnit,
            ),
            isError: true,
          );
          return;
        }
        unitsPerPackVal = PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: nestedInnerCount,
          baseQtyPerInner: nestedBasePerInner,
        );
      }
      final packSalesParsed = double.tryParse(
        packSalesPriceController.text.trim(),
      );
      if (packUnitVal.isNotEmpty &&
          !useNestedPack &&
          chain == null &&
          (unitsPerPackController.text.trim().isEmpty ||
              unitsPerPackVal <= 1)) {
        GlassyToast.show(
          context,
          _localizations.enterUnitsPerPackHint(
            unitLabel: unitVal.isNotEmpty ? unitVal : 'unit',
            packLabel: packUnitVal,
          ),
          isError: true,
        );
        return;
      }
      final sellingAsPack = PackUnitConversion.hasPack(
        packUnit: packUnitVal,
        unitsPerPack: unitsPerPackVal,
      );
      if (sellingAsPack && PackUnitConversion.isKnownPackUnit(unitVal)) {
        GlassyToast.show(
          context,
          'Stock unit must be the unit inside the pack (e.g. Kg, Tablet), not $unitVal',
          isError: true,
        );
        return;
      }
      final descriptionVal = descriptionController.text.trim();
      final minStockVal = int.tryParse(minStockController.text.trim());
      await ProductOfflineController.instance.updateProduct(
        id: product.id,
        name: name,
        companyName: companyController.text.trim(),
        category: categoryController.text.trim(),
        purchasePrice: purchasePrice,
        salesPrice: salesPrice,
        cgstPercent: cgstVal,
        sgstPercent: sgstVal,
        hsnCode: hsnVal.isNotEmpty ? hsnVal : null,
        purchaseTaxInclusive: applyGst ? purchaseTaxInclusive : null,
        clearPurchaseTaxInclusive: !applyGst || purchaseTaxInclusive == null,
        saleTaxInclusive: applyGst ? saleTaxInclusive : null,
        clearSaleTaxInclusive: !applyGst || saleTaxInclusive == null,
        customFieldsJson: customFieldsJson,
        size: sizeVal.isNotEmpty ? sizeVal : null,
        color: colorVal.isNotEmpty ? colorVal : null,
        mrp: mrpVal,
        composition: compositionVal.isNotEmpty ? compositionVal : null,
        drugSchedule: scheduleVal.isNotEmpty ? scheduleVal : null,
        unit: unitVal.isNotEmpty ? unitVal : null,
        packUnit: sellingAsPack ? packUnitVal : null,
        unitsPerPack: sellingAsPack ? unitsPerPackVal : 1,
        packSalesPrice:
            sellingAsPack && packSalesParsed != null && packSalesParsed > 0
            ? packSalesParsed
            : null,
        innerUnit: sellingAsPack && (useNestedPack || chain != null)
            ? nestedInnerUnit
            : null,
        innerUnitsPerPack: sellingAsPack && (useNestedPack || chain != null)
            ? nestedInnerCount
            : null,
        baseQtyPerInner: sellingAsPack && (useNestedPack || chain != null)
            ? nestedBasePerInner
            : null,
        defaultPurchaseUnit: defaultPurchaseUnit?.trim().isNotEmpty == true
            ? defaultPurchaseUnit!.trim()
            : null,
        defaultSalesUnit: defaultSalesUnit?.trim().isNotEmpty == true
            ? defaultSalesUnit!.trim()
            : chain?.stockUnit,
        uomConversionsJson: ProductUomConversion.encode([
          ...uomConversions,
          ...?chain?.levels,
        ]),
        updateVariantFields: true,
        description: descriptionVal.isEmpty ? null : descriptionVal,
        clearDescription: descriptionVal.isEmpty,
        minStockLevel: minStockVal,
        clearMinStockLevel: minStockVal == null,
      );

      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.product,
      );
      ProductSyncService.instance.syncNow();

      if (mounted) {
        Navigator.pop(context);
        GlassyToast.show(context, _localizations.productUpdatedSuccessfully);
      }
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, '${_localizations.error}: $e', isError: true);
      }
    }
  }

  // ━━━ HELPER WIDGETS ━━━

  /// Pack / unit / price UI matching purchase (Strip/Bag/Box → base stock).
  /// Prices and stock are always persisted in base units for FIFO/ledger.
  Widget _buildProductPackPricingSection({
    required void Function(VoidCallback) setDialogState,
    required String selectedBaseUnit,
    required String? selectedPackUnit,
    required ValueChanged<String> onBaseUnitChanged,
    required ValueChanged<String?> onPackUnitChanged,
    required TextEditingController unitsPerPackController,
    required TextEditingController purchasePriceController,
    required TextEditingController salesPriceController,
    required TextEditingController packSalesPriceController,
    TextEditingController? initialStockController,
    bool showInitialStock = false,

    /// Add-product omits prices; purchase stamps purchase/sales/pack sale.
    bool showPricingFields = true,
    List<ProductUomConversion> uomConversions = const [],
    String? defaultPurchaseUnit,
    String? defaultSalesUnit,
    ValueChanged<String?>? onDefaultPurchaseUnitChanged,
    ValueChanged<String?>? onDefaultSalesUnitChanged,
    ValueChanged<List<ProductUomConversion>>? onUomConversionsChanged,
    bool useNestedPack = false,
    required UnitChainForm chainForm,
    TextEditingController? innerUnitsPerPackController,
    String bottleSizeChip = '1ltr',
    ValueChanged<String>? onBottleSizeChipChanged,
    TextEditingController? customBottleSizeController,
    String customBottleSizeUnit = 'ml',
    ValueChanged<String>? onCustomBottleSizeUnitChanged,
  }) {
    final settings = PurchaseSettingsService.instance;
    final unitOptions = List<String>.from(settings.availableUnits);
    final chipSelection = selectedPackUnit ?? selectedBaseUnit;
    if (chipSelection.trim().isNotEmpty &&
        !unitOptions.any(
          (u) => u.toLowerCase() == chipSelection.toLowerCase(),
        )) {
      unitOptions.add(chipSelection);
    }

    final baseOptions = <String>[];
    final suggested = PackUnitConversion.suggestedBaseUnitForPack(
      selectedPackUnit,
    );
    if (suggested != null && settings.isUnitAvailable(suggested)) {
      baseOptions.add(suggested);
    }
    for (final u in settings.availableUnits) {
      if (!PackUnitConversion.isKnownPackUnit(u) &&
          !baseOptions.any((p) => p.toLowerCase() == u.toLowerCase())) {
        baseOptions.add(u);
      }
    }
    if (selectedBaseUnit.trim().isNotEmpty &&
        !PackUnitConversion.isKnownPackUnit(selectedBaseUnit) &&
        !baseOptions.any(
          (u) => u.toLowerCase() == selectedBaseUnit.toLowerCase(),
        )) {
      baseOptions.insert(0, selectedBaseUnit);
    }

    int resolveEffectiveUnitsPerPack() {
      if (chainForm.isActive) return chainForm.fields?.unitsPerPack ?? 1;
      if (useNestedPack && innerUnitsPerPackController != null) {
        final count =
            int.tryParse(innerUnitsPerPackController.text.trim()) ?? 0;
        if (count > 0) {
          double? sizeValue;
          String sizeUnit = 'Ltr';
          switch (bottleSizeChip) {
            case '500ml':
              sizeValue = 500;
              sizeUnit = 'ml';
              break;
            case '1ltr':
              sizeValue = 1;
              sizeUnit = 'Ltr';
              break;
            case 'custom':
              sizeValue = double.tryParse(
                customBottleSizeController?.text.trim() ?? '',
              );
              sizeUnit = customBottleSizeUnit;
              break;
          }
          if (sizeValue != null && sizeValue > 0) {
            final basePer = PackUnitConversion.baseQtyPerInnerFromSize(
              sizeValue: sizeValue,
              sizeUnit: sizeUnit,
              stockUnit: selectedBaseUnit,
            );
            if (basePer > 0) {
              return PackUnitConversion.effectiveBaseUnitsPerPack(
                innerUnitsPerPack: count,
                baseQtyPerInner: basePer,
              );
            }
          }
        }
        return 1;
      }
      return PackUnitConversion.normalizeUnitsPerPack(
        int.tryParse(unitsPerPackController.text.trim()),
      );
    }

    final unitsPerPack = resolveEffectiveUnitsPerPack();
    final packSelected =
        selectedPackUnit != null && selectedPackUnit.trim().isNotEmpty;
    // Math only when items-in-pack is valid; UI stays while pack chip is on.
    final buyAsPack = packSelected && unitsPerPack > 1;
    final packLabel = selectedPackUnit ?? 'pack';
    final unitLabel = selectedBaseUnit.trim().isNotEmpty
        ? selectedBaseUnit
        : 'unit';
    final enteredPrice = double.tryParse(purchasePriceController.text) ?? 0;
    final packCost = buyAsPack ? enteredPrice * unitsPerPack : enteredPrice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildProductUnitChipSelector(
          label: _localizations.measurementUnitLabel,
          options: unitOptions,
          selectedValue: chipSelection,
          icon: Icons.straighten_rounded,
          color: AppColors.accent(context),
          onSelected: (unit) {
            setDialogState(() {
              if (PackUnitConversion.isKnownPackUnit(unit)) {
                onPackUnitChanged(unit);
              } else {
                onPackUnitChanged(null);
                onBaseUnitChanged(unit);
              }
            });
          },
        ),
        if (packSelected) ...[
          if (chainForm.isActive) ...[
            const SizedBox(height: 12),
            UnitChainFieldsView(
              master: packLabel,
              form: chainForm,
              localizations: _localizations,
              onChanged: () => setDialogState(() {}),
            ),
          ] else if (useNestedPack && innerUnitsPerPackController != null) ...[
            const SizedBox(height: 8),
            _buildTextField(
              controller: innerUnitsPerPackController,
              label: _localizations.bottlesPerPackLabel(packLabel),
              icon: Icons.grid_view_rounded,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: false,
              ),
              onChanged: (_) => setDialogState(() {}),
            ),
            const SizedBox(height: 10),
            Text(
              _localizations.bottleSizeLabel,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final chip in const ['500ml', '1ltr', 'custom'])
                  ChoiceChip(
                    label: Text(
                      chip == '500ml'
                          ? _localizations.bottleSize500ml
                          : chip == '1ltr'
                          ? _localizations.bottleSize1Ltr
                          : _localizations.bottleSizeCustom,
                    ),
                    selected: bottleSizeChip == chip,
                    onSelected: onBottleSizeChipChanged == null
                        ? null
                        : (_) => setDialogState(
                            () => onBottleSizeChipChanged(chip),
                          ),
                  ),
              ],
            ),
            if (bottleSizeChip == 'custom' &&
                customBottleSizeController != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _buildTextField(
                      controller: customBottleSizeController,
                      label: _localizations.bottleSizeCustom,
                      icon: Icons.straighten_rounded,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildProductUnitChipSelector(
                      label: 'Unit',
                      options: const ['ml', 'Ltr'],
                      selectedValue: customBottleSizeUnit,
                      icon: Icons.water_drop_outlined,
                      color: AppTheme.toneCyan,
                      onSelected: (u) {
                        setDialogState(() {
                          onCustomBottleSizeUnitChanged?.call(u);
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              unitsPerPack > 1
                  ? PackUnitConversion.nestedPackHint(
                      packUnit: packLabel,
                      innerUnit: _localizations.innerUnitBottle,
                      innerUnitsPerPack:
                          int.tryParse(
                            innerUnitsPerPackController.text.trim(),
                          ) ??
                          0,
                      baseQtyPerInner:
                          PackUnitConversion.baseQtyPerInnerFromSize(
                            sizeValue: bottleSizeChip == '500ml'
                                ? 500
                                : bottleSizeChip == '1ltr'
                                ? 1
                                : (double.tryParse(
                                        customBottleSizeController?.text
                                                .trim() ??
                                            '',
                                      ) ??
                                      0),
                            sizeUnit: bottleSizeChip == '500ml'
                                ? 'ml'
                                : bottleSizeChip == '1ltr'
                                ? 'Ltr'
                                : customBottleSizeUnit,
                            stockUnit: selectedBaseUnit,
                          ),
                      baseUnit: unitLabel,
                    )
                  : _localizations.nestedPackEnterHint(
                      packLabel: packLabel,
                      innerUnit: _localizations.innerUnitBottle,
                    ),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            _buildTextField(
              controller: unitsPerPackController,
              label: _localizations.unitsPerPackLabel(
                unitLabel: unitLabel,
                packLabel: packLabel,
                example: PackUnitConversion.unitsPerPackExample(
                  packUnit: selectedPackUnit,
                  baseUnit: selectedBaseUnit,
                ),
              ),
              icon: Icons.grid_view_rounded,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: false,
              ),
              onChanged: (_) => setDialogState(() {}),
            ),
          ],
          const SizedBox(height: 12),
          if (!chainForm.isActive) _buildProductUnitChipSelector(
            label: _localizations.stockUnitInsidePack(packLabel),
            options: baseOptions,
            selectedValue: selectedBaseUnit,
            icon: Icons.inventory_2_outlined,
            color: AppTheme.toneCyan,
            onSelected: (unit) {
              setDialogState(() => onBaseUnitChanged(unit));
            },
          ),
          if (!useNestedPack && !chainForm.isActive) ...[
            const SizedBox(height: 8),
            Text(
              PackUnitConversion.hasPack(
                    packUnit: selectedPackUnit,
                    unitsPerPack: unitsPerPack,
                  )
                  ? _localizations.packStockExample(
                      packLabel: packLabel,
                      unitLabel: unitLabel,
                      unitsPerPack: unitsPerPack,
                    )
                  : _localizations.enterUnitsPerPackHint(
                      unitLabel: unitLabel,
                      packLabel: packLabel,
                    ),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ],
        if (showPricingFields) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: purchasePriceController,
                  label: _localizations.purchasePricePerUnit(unitLabel),
                  icon: Icons.shopping_cart_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  prefix: '₹ ',
                  onChanged: (_) => setDialogState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: buyAsPack
                      ? packSalesPriceController
                      : salesPriceController,
                  label: buyAsPack
                      ? _localizations.salePricePerPack(packLabel)
                      : _localizations.salePricePerUnit(unitLabel),
                  icon: Icons.sell_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  prefix: '₹ ',
                ),
              ),
            ],
          ),
          if (buyAsPack) ...[
            const SizedBox(height: 12),
            PriceFieldGrid(
              children: [
                for (final m in chainForm.middlePrices)
                  _buildTextField(
                    controller: m.price,
                    label: _localizations.salePricePerPack(m.unit),
                    icon: Icons.sell_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    prefix: '₹ ',
                  ),
                _buildTextField(
                  controller: salesPriceController,
                  label: _localizations.salePricePerUnitLoose(unitLabel),
                  icon: Icons.sell_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  prefix: '₹ ',
                ),
              ],
            ),
            if (chainForm.isActive) ...[
              const SizedBox(height: 8),
              Text(
                _localizations.unitChainSalePriceHint(unitLabel),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              _localizations.packSaleIndependentHint(
                packLabel: packLabel,
                unitLabel: unitLabel,
                unitsPerPack: unitsPerPack,
                packCost: packCost,
                unitCost: enteredPrice,
              ),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ],
        if (showInitialStock && initialStockController != null) ...[
          const SizedBox(height: 12),
          _buildTextField(
            controller: initialStockController,
            label: buyAsPack
                ? _localizations.initialStockPack(packLabel)
                : _localizations.initialStockUnit(unitLabel),
            icon: Icons.inventory_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          if (buyAsPack) ...[
            const SizedBox(height: 8),
            Text(
              _localizations.initialStockPackHint(
                unitsPerPack: unitsPerPack,
                unitLabel: unitLabel,
              ),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ],
        if (onUomConversionsChanged != null) ...[
          const SizedBox(height: 16),
          Text(
            _localizations.otherUnitsConversionTitle,
            style: AppTextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _localizations.otherUnitsConversionHint(unitLabel),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 8),
          ...uomConversions.asMap().entries.map((entry) {
            final i = entry.key;
            final row = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '1 ${row.unit} = ${row.factorToStock} $unitLabel',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      final next = List<ProductUomConversion>.from(
                        uomConversions,
                      )..removeAt(i);
                      setDialogState(() => onUomConversionsChanged(next));
                    },
                  ),
                ],
              ),
            );
          }),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _showAddProductUomDialog(
                setDialogState: setDialogState,
                stockUnit: unitLabel,
                packUnit: selectedPackUnit,
                existing: uomConversions,
                onAdded: (row) {
                  final next = [...uomConversions, row];
                  onUomConversionsChanged(next);
                },
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                _localizations.addAlternateUnit,
                style: const AppTextStyle(fontFamily: 'Poppins'),
              ),
            ),
          ),
        ],
        if (onDefaultPurchaseUnitChanged != null &&
            onDefaultSalesUnitChanged != null) ...[
          const SizedBox(height: 12),
          _buildProductUnitChipSelector(
            label: _localizations.defaultPurchaseUnit,
            options: _productAllowedUnits(
              stockUnit: selectedBaseUnit,
              packUnit: selectedPackUnit,
              conversions: uomConversions,
            ),
            selectedValue: defaultPurchaseUnit ?? selectedBaseUnit,
            icon: Icons.shopping_cart_outlined,
            color: AppColors.accent(context),
            onSelected: (u) =>
                setDialogState(() => onDefaultPurchaseUnitChanged(u)),
          ),
          const SizedBox(height: 12),
          _buildProductUnitChipSelector(
            label: _localizations.defaultSalesUnit,
            options: _productAllowedUnits(
              stockUnit: selectedBaseUnit,
              packUnit: selectedPackUnit,
              conversions: [...uomConversions, ...?chainForm.fields?.allLevels],
            ),
            selectedValue: defaultSalesUnit ?? selectedBaseUnit,
            icon: Icons.sell_outlined,
            color: AppTheme.toneCyan,
            onSelected: (u) =>
                setDialogState(() => onDefaultSalesUnitChanged(u)),
          ),
        ],
      ],
    );
  }

  List<String> _productAllowedUnits({
    required String stockUnit,
    String? packUnit,
    required List<ProductUomConversion> conversions,
  }) {
    final out = <String>[];
    void add(String? u) {
      final t = u?.trim() ?? '';
      if (t.isEmpty) return;
      if (!out.any((e) => e.toLowerCase() == t.toLowerCase())) out.add(t);
    }

    add(stockUnit);
    add(packUnit);
    for (final c in conversions) {
      add(c.unit);
    }
    return out;
  }

  void _showAddProductUomDialog({
    required void Function(VoidCallback) setDialogState,
    required String stockUnit,
    String? packUnit,
    required List<ProductUomConversion> existing,
    required ValueChanged<ProductUomConversion> onAdded,
  }) {
    final settings = PurchaseSettingsService.instance;
    final options = settings.availableUnits.where((u) {
      final lower = u.toLowerCase();
      if (lower == stockUnit.toLowerCase()) return false;
      if (packUnit != null && lower == packUnit.toLowerCase()) return false;
      if (existing.any((e) => e.unit.toLowerCase() == lower)) return false;
      return true;
    }).toList();
    if (options.isEmpty) {
      GlassyToast.show(
        context,
        _localizations.noAlternateUnitsAvailable,
        isError: true,
      );
      return;
    }
    var selected = options.first;
    final factorController = TextEditingController(text: '1');
    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            _localizations.addAlternateUnit,
            style: const AppTextStyle(fontFamily: 'Poppins'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected,
                items: options
                    .map(
                      (u) => DropdownMenuItem(
                        value: u,
                        child: Text(
                          u,
                          style: const AppTextStyle(fontFamily: 'Poppins'),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => selected = v);
                },
                decoration: InputDecoration(
                  labelText: _localizations.unit,
                  labelStyle: const AppTextStyle(fontFamily: 'Poppins'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: factorController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const AppTextStyle(fontFamily: 'Poppins'),
                decoration: InputDecoration(
                  labelText: _localizations.factorToStockLabel(stockUnit),
                  labelStyle: const AppTextStyle(fontFamily: 'Poppins'),
                  helperText: _localizations.factorToStockHelper(
                    selected,
                    stockUnit,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_localizations.cancel),
            ),
            ElevatedButton(
              onPressed: () {
                final factor = double.tryParse(factorController.text.trim());
                if (factor == null || factor <= 0) {
                  GlassyToast.show(
                    context,
                    _localizations.invalidConversionFactor,
                    isError: true,
                  );
                  return;
                }
                Navigator.pop(ctx);
                setDialogState(
                  () => onAdded(
                    ProductUomConversion(unit: selected, factorToStock: factor),
                  ),
                );
              },
              child: Text(_localizations.add),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductUnitChipSelector({
    required String label,
    required List<String> options,
    required String? selectedValue,
    required IconData icon,
    required Color color,
    required ValueChanged<String> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: options.map((option) {
              final isSelected =
                  selectedValue?.toLowerCase() == option.toLowerCase();
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => onSelected(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.action(context)
                          : (AppColors.isDark(context)
                                ? AppTheme.darkScaffold
                                : AppTheme.grey100),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? Icons.check_rounded : icon,
                          size: 16,
                          color: isSelected
                              ? AppTheme.white
                              : AppColors.mutedText(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          option,
                          style: AppTextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                            color: isSelected
                                ? AppTheme.white
                                : AppColors.primaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildProductGstModeSelector({
    required String label,
    required bool? value,
    required ValueChanged<bool?> onChanged,
  }) {
    final options = <(bool?, String)>[
      (null, _localizations.shopDefault),
      (true, _localizations.includingGst),
      (false, _localizations.excludingGst),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final selected = value == opt.$1;
            return ChoiceChip(
              label: Text(
                opt.$2,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              selected: selected,
              onSelected: (_) => onChanged(opt.$1),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    TextInputType? keyboardType,
    String? prefix,
    int? maxLength,
    ValueChanged<String>? onChanged,
    int maxLines = 1,
    String? helperText,
    List<TextInputFormatter>? inputFormatters,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      textCapitalization: textCapitalization,
      keyboardType: keyboardType,
      maxLength: maxLength,
      onChanged: onChanged,
      maxLines: maxLines,
      inputFormatters:
          inputFormatters ?? AppTextCase.formatters(textCapitalization),
      decoration: InputDecoration(
        labelText: label,
        hintText: label,
        hintStyle: AppTextStyle(
          fontFamily: 'Poppins',
          color: AppColors.fieldHint(context),
        ),
        helperText: helperText,
        helperMaxLines: 2,
        prefixText: prefix,
        prefixIcon: icon != null
            ? Icon(icon, color: AppColors.accent(context), size: 20)
            : null,
        counterText: '',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.accent(context), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      style: AppTextStyle(
        fontFamily: 'Poppins',
        color: AppColors.fieldText(context),
      ),
    );
  }

  Widget _buildSelectorField({
    required String label,
    String? value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final hasValue = value != null && value.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(
            color: hasValue ? AppColors.action(context) : AppTheme.grey400,
            width: hasValue ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: hasValue ? AppColors.actionBright(context) : AppColors.mutedText(context),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                hasValue ? value : label,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: hasValue ? AppColors.primaryText(context) : AppColors.mutedText(context),
                  fontSize: 14,
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, color: AppColors.mutedText(context)),
          ],
        ),
      ),
    );
  }

  // Selector field with a "+" button beside it to add a new company/supplier
  // without leaving the add product form.
  Widget _buildSelectorWithAdd({
    required Widget selector,
    required VoidCallback onAdd,
    required String addTooltip,
  }) {
    return Row(
      children: [
        Expanded(child: selector),
        const SizedBox(width: 10),
        Tooltip(
          message: addTooltip,
          child: Material(
            color: AppColors.accentSoft(context),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onAdd,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.action(context).withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  Icons.add_rounded,
                  color: AppColors.actionBright(context),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // "Add new" row shown at the top of the company / supplier pickers.
  Widget _buildPickerAddTile({
    required BuildContext context,
    required String label,
    required Future<QuickAddPartyResult?> Function() onAdd,
  }) {
    return ListTile(
      leading: Icon(
        Icons.add_circle_outline_rounded,
        color: AppColors.actionBright(context),
      ),
      title: Text(
        label,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w700,
          color: AppColors.actionBright(context),
        ),
      ),
      onTap: () async {
        final added = await onAdd();
        if (added != null && context.mounted) {
          Navigator.pop(context, added.pickerItem);
        }
      },
    );
  }

  Widget _buildCustomFieldWidget(
    CustomColumn column,
    TextEditingController? textController,
    Map<String, dynamic> fieldValues,
    StateSetter setDialogState,
  ) {
    switch (column.type) {
      case CustomColumnType.text:
        return TextField(
          controller: textController,
          decoration: InputDecoration(
            labelText: column.name,
            hintText: column.name,
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.fieldHint(context),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: AppColors.accent(context),
                width: 2,
              ),
            ),
          ),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.fieldText(context),
          ),
        );

      case CustomColumnType.number:
        return TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: column.name,
            hintText: column.name,
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.fieldHint(context),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: AppColors.accent(context),
                width: 2,
              ),
            ),
          ),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.fieldText(context),
          ),
        );

      case CustomColumnType.decimal:
        return TextField(
          controller: textController,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: column.name,
            hintText: column.name,
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.fieldHint(context),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: AppColors.accent(context),
                width: 2,
              ),
            ),
          ),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.fieldText(context),
          ),
        );

      case CustomColumnType.boolean:
        return Row(
          children: [
            Expanded(
              child: Text(
                column.name,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Switch(
              value: fieldValues[column.id] ?? false,
              onChanged: (value) {
                setDialogState(() => fieldValues[column.id] = value);
              },
            ),
          ],
        );

      case CustomColumnType.dropdown:
        return DropdownButtonFormField<String>(
          initialValue: fieldValues[column.id],
          decoration: InputDecoration(
            labelText: column.name,
            hintText: column.name,
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.fieldHint(context),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: AppColors.accent(context),
                width: 2,
              ),
            ),
          ),
          items: (column.dropdownOptions ?? []).map((option) {
            return DropdownMenuItem(value: option, child: Text(option));
          }).toList(),
          onChanged: (value) {
            setDialogState(() => fieldValues[column.id] = value);
          },
        );

      case CustomColumnType.date:
        return InkWell(
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (date != null) {
              setDialogState(() {
                fieldValues[column.id] = date
                    .toIso8601String()
                    .split('T')
                    .first;
              });
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: column.name,
              hintText: column.name,
              hintStyle: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.fieldHint(context),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              fieldValues[column.id] ?? 'Select Date',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: fieldValues[column.id] != null
                    ? AppColors.primaryText(context)
                    : AppColors.mutedText(context),
              ),
            ),
          ),
        );
    }
  }

  // ━━━ PICKER DIALOGS ━━━

  Future<Map<String, dynamic>?> _showCompanyPickerDialog(
    BuildContext context,
    List<Map<String, dynamic>> companies,
  ) async {
    return showAppBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  _localizations.selectCompany,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.accent(context),
                  ),
                ),
              ),
              const Divider(height: 1),
              _buildPickerAddTile(
                context: context,
                label: _localizations.addNewCompany,
                onAdd: () => QuickAddPartySheet.company(context),
              ),
              Flexible(
                child: companies.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            'No companies found',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: companies.length,
                        itemBuilder: (context, index) {
                          final company = companies[index];
                          return ListTile(
                            leading: Icon(
                              Icons.business_rounded,
                              color: AppColors.accent(context),
                            ),
                            title: Text(
                              company['companyName'] ?? '',
                              style: const AppTextStyle(fontFamily: 'Poppins'),
                            ),
                            onTap: () => Navigator.pop(context, company),
                          );
                        },
                      ),
              ),
              SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> _showSupplierPickerDialog(
    BuildContext context,
    List<Map<String, dynamic>> suppliers,
  ) async {
    return showAppBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.grey300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  _localizations.selectSupplier,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppColors.accent(context),
                  ),
                ),
              ),
              const Divider(height: 1),
              _buildPickerAddTile(
                context: context,
                label: _localizations.addNewSupplier,
                onAdd: () => QuickAddPartySheet.supplier(context),
              ),
              Flexible(
                child: suppliers.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            'No suppliers found',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: suppliers.length,
                        itemBuilder: (context, index) {
                          final supplier = suppliers[index];
                          return ListTile(
                            leading: Icon(
                              Icons.person_rounded,
                              color: AppColors.accent(context),
                            ),
                            title: Text(
                              supplier['fullName'] ?? '',
                              style: const AppTextStyle(fontFamily: 'Poppins'),
                            ),
                            onTap: () => Navigator.pop(context, supplier),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
