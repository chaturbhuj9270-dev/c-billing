import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/core/services/inventory_report_service.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/data/services/product_sync_service.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/domain/entities/report_item.dart';
import 'package:c_billing/features/inventory_management/domain/entities/grouped_product.dart';
import 'package:c_billing/features/billing/domain/utils/medical_storage_location.dart';
import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/availability/presentation/pages/report_preview_screen.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_page.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/common_widgets/glass_summary_card.dart';
import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/pane_visibility.dart';

// Lets the dashboard download button open the stock report.
class AvailabilityScreenActions {
  static final List<VoidCallback> _downloads = [];

  static void register(VoidCallback onDownload) => _downloads.add(onDownload);

  static void unregister(VoidCallback onDownload) =>
      _downloads.remove(onDownload);

  static void download() {
    if (_downloads.isEmpty) return;
    _downloads.last();
  }
}

class AvailabilityPage extends StatefulWidget {
  final bool isEmbedded;

  const AvailabilityPage({super.key, this.isEmbedded = false});

  @override
  State<AvailabilityPage> createState() => _AvailabilityPageState();
}

class _AvailabilityPageState extends State<AvailabilityPage>
    with PaneRefreshMixin<AvailabilityPage> {
  late AppLocalizations _localizations;
  List<Product> _products = [];
  List<Product> _filteredProducts = [];
  bool _isLoading = false;
  bool _loadInFlight = false;
  bool _reloadQueued = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  // Data refresh subscription
  StreamSubscription<void>? _productRefreshSubscription;
  StreamSubscription<void>? _purchaseRefreshSubscription;
  StreamSubscription<void>? _purchaseReturnRefreshSubscription;
  StreamSubscription<void>? _billRefreshSubscription;

  // Filter states
  String _stockFilter =
      'all'; // all, in_stock, low_stock, out_of_stock, expired

  // Batch-level data for grouped view
  List<PurchaseBatchEntity> _allBatches = [];
  List<GroupedProduct> _groupedProducts = [];
  List<GroupedProduct> _filteredGroupedProducts = [];
  StreamSubscription<List<PurchaseBatchEntity>>? _batchStreamSubscription;
  final Set<String> _expandedStockCards = <String>{};

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );

    // Listen for language changes
    LanguageService.instance.addListener(_onLanguageChanged);
    AvailabilityScreenActions.register(_showReportBottomSheet);

    // Listen for product / purchase / return / bill changes so stock updates immediately
    void reloadIfMounted(_) => _onProductsChanged();

    _productRefreshSubscription = DashboardRefreshService
        .instance
        .onProductChanged
        .listen(reloadIfMounted);
    _purchaseRefreshSubscription = DashboardRefreshService
        .instance
        .onPurchaseChanged
        .listen(reloadIfMounted);
    _purchaseReturnRefreshSubscription = DashboardRefreshService
        .instance
        .onPurchaseReturnChanged
        .listen(reloadIfMounted);
    _billRefreshSubscription = DashboardRefreshService.instance.onBillChanged
        .listen(reloadIfMounted);

    // Listen for changes from ProductOfflineController
    ProductOfflineController.instance.addListener(_onProductsChanged);

    _loadProducts();
    _setupBatchStream();

    // Trigger sync in background
    ProductSyncService.instance.syncNow();
  }

  // Setup batch stream for real-time updates
  void _setupBatchStream() {
    final batchController = PurchaseBatchOfflineController.instance;
    _batchStreamSubscription = pauseWhileHidden(batchController
        .watchAllBatches(includeConsumed: false)
        .listen(
          (batches) {
            if (mounted) {
              _allBatches = batches;
              _rebuildGroupedProducts();
            }
          },
          onError: (e) {
            debugPrint('[ERROR] Batch stream error: $e');
          },
        ));
  }

  // Rebuild grouped product list from batches + products.
  // When [notify] is false the caller already wraps updates in setState.
  void _rebuildGroupedProducts({bool notify = true}) {
    // Pass the full catalog. GroupedProduct keeps a row unless a resolved open
    // batch already represents that catalog id. Filtering "has batches" first
    // hid Wood Cutter when local_1 was reused by an open PLIER batch and Wood
    // Cutter's own batch was consumed.
    final productById = <String, Product>{};
    final productByNormalizedName = <String, Product>{};
    for (final p in _products) {
      for (final key in productLookupKeys(id: p.id, localId: p.localId)) {
        productById[key] = p;
      }
      final norm = p.name.trim().toLowerCase();
      if (norm.isNotEmpty) {
        productByNormalizedName.putIfAbsent(norm, () => p);
      }
    }

    _groupedProducts = GroupedProduct.buildFromBatches(
      _allBatches,
      productsWithoutBatches: _products,
      productById: productById,
      productByNormalizedName: productByNormalizedName,
    );

    _applyGroupedFilters();
    if (notify && mounted) setState(() {});
  }

  bool _groupIsLowStock(GroupedProduct group) {
    final threshold = group.lowStockThreshold();
    return group.totalStock > 0 && group.totalStock <= threshold;
  }

  bool _groupIsInStock(GroupedProduct group) {
    return group.totalStock > group.lowStockThreshold();
  }

  bool _productIsLowStock(Product product) {
    final threshold = product.lowStockThreshold();
    return product.currentStock > 0 && product.currentStock <= threshold;
  }

  bool _productIsInStock(Product product) {
    return product.currentStock > product.lowStockThreshold();
  }

  void _applyGroupedFilters() {
    _filteredGroupedProducts = _groupedProducts.where((group) {
      // Search filter
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final nameMatch = group.productName.toLowerCase().contains(query);
        final companyMatch = group.companies.any(
          (c) => c.toLowerCase().contains(query),
        );
        if (!nameMatch && !companyMatch) return false;
      }

      // Stock filter
      switch (_stockFilter) {
        case 'in_stock':
          return _groupIsInStock(group);
        case 'low_stock':
          return _groupIsLowStock(group);
        case 'out_of_stock':
          return group.totalStock == 0;
        case 'expired':
          return group.hasExpiredStock;
        default:
          return true;
      }
    }).toList();

    // Sort: critical first (expired, then out of stock, then low stock)
    _filteredGroupedProducts.sort((a, b) {
      // Expired products first
      if (a.hasExpiredStock && !b.hasExpiredStock) return -1;
      if (b.hasExpiredStock && !a.hasExpiredStock) return 1;
      // Then out of stock
      if (a.totalStock == 0 && b.totalStock > 0) return -1;
      if (b.totalStock == 0 && a.totalStock > 0) return 1;
      // Then low stock
      final aLow = _groupIsLowStock(a);
      final bLow = _groupIsLowStock(b);
      if (aLow && !bLow) return -1;
      if (bLow && !aLow) return 1;
      return a.productName.compareTo(b.productName);
    });
  }

  void _onProductsChanged() {
    if (mounted) reloadWhenVisible(_loadProducts);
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

  @override
  void dispose() {
    AvailabilityScreenActions.unregister(_showReportBottomSheet);
    _productRefreshSubscription?.cancel();
    _purchaseRefreshSubscription?.cancel();
    _purchaseReturnRefreshSubscription?.cancel();
    _billRefreshSubscription?.cancel();
    _batchStreamSubscription?.cancel();
    ProductOfflineController.instance.removeListener(_onProductsChanged);
    LanguageService.instance.removeListener(_onLanguageChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _showReportBottomSheet() {
    ReportFormat selectedFormat = ReportFormat.pdf;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GlassSheetHandle(),
            // Header
            Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      color: AppColors.accent(context),
                      size: 22,
                    ),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _localizations.generateReport,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent(context),
                          ),
                        ),
                        Text(
                          _localizations.exportInventory,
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
            ),
            Divider(height: 1),
            // Filter info banner
            Container(
              margin: EdgeInsets.all(16),
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accentSoft(context, 0.2)),
              ),
              child: Row(
                children: [
                  Icon(
                    _getFilterIcon(),
                    color: AppColors.accent(context),
                    size: 22,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_localizations.exporting} ${_getFilterLabel()}',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent(context),
                          ),
                        ),
                        Text(
                          '${_filteredGroupedProducts.length} ${_localizations.productsWillBeIncluded}',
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
            ),
            const Divider(height: 1),
            // Format Selection
            Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _localizations.exportFormat,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFormatOption(
                          'PDF',
                          Icons.picture_as_pdf,
                          AppTheme.red,
                          ReportFormat.pdf,
                          selectedFormat,
                          (format) =>
                              setSheetState(() => selectedFormat = format),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildFormatOption(
                          'CSV (Excel)',
                          Icons.table_chart,
                          AppTheme.green,
                          ReportFormat.csv,
                          selectedFormat,
                          (format) =>
                              setSheetState(() => selectedFormat = format),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Generate Button
            Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).padding.bottom + 16,
                top: 8,
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _filteredGroupedProducts.isEmpty
                      ? null
                      : () async {
                          Navigator.pop(context);
                          await _openPreviewScreen(selectedFormat);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.action(context),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.preview, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        _localizations.previewAndGenerate,
                        style: const AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatOption(
    String label,
    IconData icon,
    Color color,
    ReportFormat format,
    ReportFormat selectedFormat,
    Function(ReportFormat) onSelect,
  ) {
    final isSelected = format == selectedFormat;
    return InkWell(
      onTap: () => onSelect(format),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.1)
              : AppColors.scaffold(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : AppColors.border(context),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? color : AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPreviewScreen(ReportFormat format) async {
    try {
      if (_filteredGroupedProducts.isEmpty) {
        GlassyToast.show(
          context,
          _localizations.noProductsForFilter,
          kind: GlassyToastKind.warning,
        );
        return;
      }

      // Convert GroupedProducts to Products for ReportItems
      final List<Product> productsForReport = [];
      for (final group in _filteredGroupedProducts) {
        // Use the first sub-entry to create a Product representation
        if (group.subEntries.isNotEmpty) {
          final firstEntry = group.subEntries.first;
          productsForReport.add(
            Product(
              id: firstEntry.productId,
              indexNo: 0,
              name: group.productName,
              companyName: group.companies.isNotEmpty
                  ? group.companies.first
                  : '',
              category: '',
              purchasePrice: group.minPurchasePrice,
              salesPrice: group.minSalesPrice,
              currentStock: group.totalStock,
              createdAt: firstEntry.purchaseDate,
              updatedAt: firstEntry.purchaseDate,
              defaultSupplierName: firstEntry.supplierName,
            ),
          );
        }
      }

      // Convert to ReportItems
      final reportItems = productsForReport
          .map((product) => ReportItem.fromProduct(product))
          .toList();

      // Generate report title based on current filter
      final reportTitle = '${_getFilterLabel()} Report';

      // Determine report type based on filter
      ReportType reportType;
      switch (_stockFilter) {
        case 'out_of_stock':
          reportType = ReportType.outOfStock;
          break;
        case 'low_stock':
          reportType = ReportType.lowStock;
          break;
        default:
          reportType = ReportType.allProducts;
      }

      await ReportPreviewScreen.open(
        context,
        reportItems: reportItems,
        reportType: reportType,
        selectedFormat: format,
        reportTitle: reportTitle,
      );
    } catch (e) {
      if (mounted) {
        GlassyToast.show(
          context,
          '${_localizations.errorOpeningPreview}: $e',
          isError: true,
        );
      }
    }
  }

  String _getFilterLabel() {
    switch (_stockFilter) {
      case 'in_stock':
        return _localizations.inStock;
      case 'low_stock':
        return _localizations.lowStock;
      case 'out_of_stock':
        return _localizations.outOfStock;
      case 'expired':
        return _localizations.expiredProducts;
      default:
        return _localizations.allProducts;
    }
  }

  IconData _getFilterIcon() {
    switch (_stockFilter) {
      case 'in_stock':
        return Icons.check_circle_rounded;
      case 'low_stock':
        return Icons.warning_rounded;
      case 'out_of_stock':
        return Icons.error_rounded;
      case 'expired':
        return Icons.event_busy_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }

  Future<void> _loadProducts() async {
    if (!mounted) return;
    if (_loadInFlight) {
      _reloadQueued = true;
      return;
    }
    _loadInFlight = true;
    // Spinner only on the first paint. Later stock refreshes keep the list up.
    final showSpinner = _products.isEmpty && _groupedProducts.isEmpty;
    try {
      if (showSpinner) setState(() => _isLoading = true);

      // Load products from offline-first local storage
      final productEntities = await ProductOfflineController.instance
          .getAllProducts();

      // Convert ProductEntity to Product domain model
      final products = productEntities
          .map((entity) => Product.fromProductEntity(entity))
          .toList();

      if (!mounted) return;
      setState(() {
        _products = products;
        _applyFilters();
        _rebuildGroupedProducts(notify: false);
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        GlassyToast.show(
          context,
          GlassyToastStyle.userFacingMessage(
            e,
            fallback: "Error loading products",
          ),
          isError: true,
        );
      }
    } finally {
      _loadInFlight = false;
      if (_reloadQueued && mounted) {
        _reloadQueued = false;
        unawaited(_loadProducts());
      }
    }
  }

  void _applyFilters() {
    _filteredProducts = _products.where((product) {
      // Search filter
      if (_searchQuery.isNotEmpty &&
          !product.name.toLowerCase().contains(_searchQuery.toLowerCase()) &&
          !product.category.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          ) &&
          !product.indexNo.toString().contains(_searchQuery)) {
        return false;
      }

      // Stock filter
      switch (_stockFilter) {
        case 'in_stock':
          return _productIsInStock(product);
        case 'low_stock':
          return _productIsLowStock(product);
        case 'out_of_stock':
          return product.currentStock == 0;
        default:
          return true;
      }
    }).toList();

    // Sort by stock level (critical first)
    _filteredProducts.sort((a, b) {
      if (a.currentStock == 0 && b.currentStock > 0) return -1;
      if (b.currentStock == 0 && a.currentStock > 0) return 1;
      final aLow = _productIsLowStock(a);
      final bLow = _productIsLowStock(b);
      if (aLow && !bLow) return -1;
      if (bLow && !aLow) return 1;
      return a.name.compareTo(b.name);
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query;
      _applyFilters();
      _applyGroupedFilters();
    });
  }

  void _onStockFilterChanged(String filter) {
    setState(() {
      _stockFilter = filter;
      _applyFilters();
      _applyGroupedFilters();
    });
  }

  Widget _buildProductsSliver() {
    if (_filteredGroupedProducts.isEmpty) {
      return SliverFillRemaining(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.grey.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 64,
                  color: AppTheme.grey400,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _searchQuery.isEmpty
                    ? _localizations.noProductsFound
                    : _localizations.noProductsMatch,
                style: AppTextStyle(
                  fontSize: 18,
                  color: AppColors.mutedText(context),
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isEmpty
                    ? _localizations.addProductsToSeeInventory
                    : _localizations.tryDifferentSearchTerm,
                style: AppTextStyle(
                  fontSize: 13,
                  color: AppColors.mutedText(context),
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final group = _filteredGroupedProducts[index];
          return _buildGroupedProductCard(group);
        }, childCount: _filteredGroupedProducts.length),
      ),
    );
  }

  String _stockCardKey(GroupedProduct group) {
    final id = group.subEntries.isEmpty
        ? ''
        : group.subEntries.first.productId.trim();
    return id.isNotEmpty ? '$id|${group.productName}' : group.productName;
  }

  Widget _buildGroupedProductCard(GroupedProduct group) {
    final isDark = AppColors.isDark(context);
    final isOut = group.totalStock == 0;
    final isLow = _groupIsLowStock(group);
    final statusColor = isOut
        ? AppTheme.error
        : isLow
        ? AppTheme.toneAmber
        : AppTheme.green700;
    final statusLabel = isOut
        ? _localizations.outOfStock
        : isLow
        ? _localizations.lowStock
        : _localizations.inStock;
    final company = group.companies.isNotEmpty ? group.companies.first : null;
    final locationBadge = MedicalStorageLocation.trimmedOrNull(
      group.storageLocationBadge,
    );
    final codeBadge = group.productCodeBadge;
    final packLabel =
        group.packHint ?? '${group.totalStockQtyText} ${group.unitLabel}';
    final rackLabel = locationBadge ?? _localizations.notSet;
    final codeLabel = codeBadge ?? _localizations.notSet;
    final cardKey = _stockCardKey(group);
    final expanded = _expandedStockCards.contains(cardKey);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            Material(
              color: AppTheme.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _toggleBatches(group),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _stockQtyBox(
                            qtyText: group.totalStockQtyText,
                            unit: group.unitLabel,
                            color: statusColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    group.productName,
                                    style: AppTextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'Poppins',
                                      color: AppColors.primaryText(context),
                                      height: 1.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (company != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      company,
                                      style: AppTextStyle(
                                        fontSize: 12,
                                        color: AppColors.mutedText(context),
                                        fontFamily: 'Poppins',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(
                                alpha: isDark ? 0.22 : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              statusLabel,
                              style: AppTextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Poppins',
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: AppColors.border(context)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _stockMetaColumn(
                              label: _localizations.stockPackLabel,
                              value: packLabel,
                            ),
                          ),
                          Expanded(
                            child: _stockMetaColumn(
                              label: _localizations.stockRackLabel,
                              value: rackLabel,
                            ),
                          ),
                          Expanded(
                            child: _stockMetaColumn(
                              label: _localizations.stockCodeLabel,
                              value: codeLabel,
                            ),
                          ),
                          Icon(
                            expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 22,
                            color: AppColors.mutedText(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (expanded) ...[
              ..._buildBatches(group),
            ],
          ],
        ),
      ),
    );
  }

  /// Batches of a product and the buttons to change its stock.
  List<Widget> _buildBatches(GroupedProduct group) {
    final accent = AppColors.actionBright(context);
    final isDark = AppColors.isDark(context);
    final company = group.companies.isNotEmpty ? group.companies.first : null;
    return [
      Divider(height: 1, color: AppColors.border(context)),
      ...group.subEntries.asMap().entries.map((mapEntry) {
        final i = mapEntry.key;
        final entry = mapEntry.value;
        final isLowBatch =
            entry.stockQuantity > 0 && entry.stockQuantity <= 5;
        final isOutBatch = entry.stockQuantity == 0;
        final isExpired = entry.isExpired;
        final qtyColor = isExpired
            ? AppTheme.toneViolet
            : isOutBatch
            ? AppTheme.error
            : isLowBatch
            ? AppTheme.toneAmber
            : accent;
        final brand = entry.companyName.isNotEmpty
            ? entry.companyName
            : (company ?? '-');
        final batchLocation = MedicalStorageLocation.trimmedOrNull(
          entry.storageLocation,
        );
        final batchCode = entry.indexNo > 0
            ? '${entry.indexNo}'
            : (entry.barcode?.trim().isNotEmpty == true
                  ? entry.barcode!.trim()
                  : null);
        final printed = TableCells.batchLine(
          _localizations,
          entry.batchNumber,
          entry.expiryDate,
        );
        final meta = [
          if (printed.isNotEmpty) printed,
          ?batchLocation,
          ?batchCode,
        ].join(' · ');

        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.border(context).withValues(alpha: 0.7),
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 16,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_localizations.batch} ${i + 1} · $brand',
                      style: AppTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        color: AppColors.primaryText(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        style: AppTextStyle(
                          fontSize: 11,
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.stockQtyText} ${entry.unitLabel}',
                style: AppTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Poppins',
                  color: qtyColor,
                ),
              ),
            ],
          ),
        );
      }),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
        child: Row(
          children: [
            Expanded(
              child: _cardActionButton(
                label: '+ Add stock',
                color: accent,
                filled: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const PurchasePage(isEmbedded: false),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _cardActionButton(
                label: 'Adjust',
                color: AppColors.secondaryText(context),
                filled: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const PurchasePage(isEmbedded: false),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ];
  }

  void _toggleBatches(GroupedProduct group) => setState(() {
    final key = _stockCardKey(group);
    if (!_expandedStockCards.remove(key)) _expandedStockCards.add(key);
  });

  Widget _stockQtyBox({
    required String qtyText,
    required String unit,
    required Color color,
  }) {
    final isDark = AppColors.isDark(context);
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            qtyText,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 20,
              height: 1.05,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            unit.toLowerCase(),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 10,
              height: 1.1,
              color: color.withValues(alpha: 0.9),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _stockMetaColumn({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppColors.mutedText(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryText(context),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _cardActionButton({
    required String label,
    required Color color,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled
                ? color.withValues(alpha: 0.14)
                : color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      body: Column(
        children: [
          if (!widget.isEmbedded)
            AppTopBar(
              title: _localizations.availability,
              subtitle: _localizations.stockAvailability,
              actions: [
                AppTopBar.action(
                  icon: Icons.file_download_outlined,
                  onTap: _showReportBottomSheet,
                ),
              ],
            ),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.action(context),
                    ),
                  )
                : DesktopCanvas.wide(context)
                ? Column(
                    children: [
                      _buildPageHeader(),
                      Expanded(child: _buildStockTable()),
                    ],
                  )
                : PullToRefresh(
                    onRefresh: _refresh,
                    child: CustomScrollView(
                      physics: AppScrollPhysics.alwaysScrollable(),
                      slivers: [
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildPageHeader())),
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildFilterChips())),
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildSearchField())),
                        _buildProductsSliver(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh() => PullToRefresh.syncAndReload(
    entities: const {'products', 'purchaseBatches'},
    reload: _loadProducts,
  );

  /// Stock list of wide desktop windows. It opens with what needs attention
  /// first. A press on a row shows its batches.
  Widget _buildStockTable() {
    final l = _localizations;
    final rows = _filteredGroupedProducts;
    String company(GroupedProduct g) => g.companies.firstOrNull ?? '';
    Widget badge(String? value) => TableCells.text(context, value);
    String rack(GroupedProduct g) =>
        MedicalStorageLocation.trimmedOrNull(g.storageLocationBadge) ?? '';
    // Oldest first, the order in which they are sold. One without a number is
    // called as in the opened row.
    List<(String, ProductSubEntry)> batches(GroupedProduct g) => [
      for (final (i, e) in g.subEntries.indexed)
        if (e.batchId != null)
          (
            (e.batchNumber ?? '').isEmpty
                ? '${l.batch} ${i + 1}'
                : e.batchNumber!,
            e,
          ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: AppDataTable<GroupedProduct>(
        id: 'stock',
        rows: rows,
        rowId: _stockCardKey,
        localizations: l,
        emptyState: AppTableEmpty(
          icon: Icons.inventory_2_outlined,
          title: _searchQuery.isEmpty ? l.noProductsFound : l.noProductsMatch,
          subtitle: _searchQuery.isEmpty
              ? l.addProductsToSeeInventory
              : l.tryDifferentSearchTerm,
        ),
        filterKey: (_searchQuery, _stockFilter),
        searchQuery: _searchQuery,
        searchHint: l.searchProducts,
        onSearchChanged: (query) {
          _searchController.text = query;
          _onSearchChanged(query);
        },
        filters: AppTableSegments(
          options: [
            for (final (value, label, matches) in [
              ('all', l.all, (GroupedProduct g) => true),
              ('in_stock', l.inStock, _groupIsInStock),
              ('low_stock', l.lowStock, _groupIsLowStock),
              (
                'out_of_stock',
                l.outOfStock,
                (GroupedProduct g) => g.totalStock == 0,
              ),
              ('expired', l.expired, (GroupedProduct g) => g.hasExpiredStock),
            ])
              (value, '$label  ${_groupedProducts.where(matches).length}'),
          ],
          selected: _stockFilter,
          onSelected: _onStockFilterChanged,
        ),
        onRefresh: _refresh,
        onRowTap: _toggleBatches,
        details: (context, g) => _expandedStockCards.contains(_stockCardKey(g))
            ? ColoredBox(
                color: AppColors.chipFill(context),
                child: Column(children: _buildBatches(g)),
              )
            : null,
        columns: [
          AppTableColumn(
            id: 'name',
            label: l.product,
            width: 180,
            tightWidth: 150,
            flex: 6,
            canHide: false,
            sortKey: (g) => g.productName.toLowerCase(),
            cell: (context, g, look) =>
                TableCells.title(context, g.productName, look: look),
            total: (context) =>
                TableCells.text(context, l.total, weight: FontWeight.w700),
          ),
          AppTableColumn(
            id: 'batch',
            label: l.batch,
            width: 130,
            tightWidth: 100,
            sortKey: (g) => TableCells.codeKey(batches(g).firstOrNull?.$1),
            cell: (context, g, look) {
              final all = batches(g);
              return TableCells.batch(
                context,
                l,
                name: all.firstOrNull?.$1,
                expiry: all.firstOrNull?.$2.expiryDate,
                more: math.max(0, all.length - 1),
                details: [
                  for (final (name, e) in all)
                    '${TableCells.batchLine(l, name, e.expiryDate)}'
                        ' · ${e.stockQtyText} ${e.unitLabel}',
                ].join('\n'),
                look: look,
              );
            },
          ),
          AppTableColumn(
            id: 'company',
            label: l.company,
            width: 120,
            tightWidth: 100,
            flex: 4,
            sortKey: (g) => company(g).toLowerCase(),
            cell: (context, g, _) => badge(company(g)),
          ),
          AppTableColumn(
            id: 'code',
            label: l.stockCodeLabel,
            width: 100,
            tightWidth: 70,
            sortKey: (g) => TableCells.codeKey(g.productCodeBadge),
            cell: (context, g, _) => badge(g.productCodeBadge),
          ),
          AppTableColumn(
            id: 'rack',
            label: l.stockRackLabel,
            width: 100,
            tightWidth: 70,
            sortKey: (g) => rack(g).toLowerCase(),
            cell: (context, g, _) => badge(rack(g)),
          ),
          AppTableColumn(
            id: 'status',
            label: l.tableStatus,
            width: 118,
            // What needs attention first.
            sortKey: (g) => g.hasExpiredStock
                ? 0
                : g.totalStock == 0
                ? 1
                : _groupIsLowStock(g)
                ? 2
                : 3,
            cell: (context, g, _) => g.hasExpiredStock
                ? TableCells.chip(context, l.expired, AppTheme.toneViolet)
                : g.totalStock == 0
                ? TableCells.chip(context, l.outOfStock, AppTheme.toneRose)
                : _groupIsLowStock(g)
                ? TableCells.chip(context, l.lowStock, AppTheme.toneAmber)
                : TableCells.chip(context, l.inStock, AppTheme.teal400),
          ),
          AppTableColumn(
            id: 'pack',
            label: l.stockPackLabel,
            width: 130,
            tightWidth: 104,
            sortKey: (g) => (g.packHint ?? '').toLowerCase(),
            cell: (context, g, _) => badge(
              g.packHint ?? '${g.totalStockQtyText} ${g.unitLabel}',
            ),
          ),
          AppTableColumn(
            id: 'stock',
            label: l.stock,
            width: 110,
            tightWidth: 94,
            isNumber: true,
            canHide: false,
            descendingFirst: false,
            sortKey: (g) => g.totalStock,
            cell: (context, g, _) => Text(
              '${g.totalStockQtyText} ${g.unitLabel}',
              style: TableCells.style(context, weight: FontWeight.w700),
            ),
          ),
          AppTableColumn(
            id: 'value',
            label: l.stockValue,
            width: 130,
            tightWidth: 106,
            isNumber: true,
            sortKey: (g) => g.totalStockValue,
            cell: (context, g, _) =>
                TableCells.money(context, g.totalStockValue),
            total: (context) => TableCells.money(
              context,
              rows.fold(0.0, (sum, g) => sum + g.totalStockValue),
              bold: true,
            ),
          ),
          AppTableColumn(
            id: 'open',
            label: '',
            width: 44,
            canHide: false,
            cell: (context, g, _) => Icon(
              _expandedStockCards.contains(_stockCardKey(g))
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageHeader() {
    final totalValue = _groupedProducts.fold<double>(
      0,
      (total, group) => total + group.totalStockValue,
    );
    final lowStock = _groupedProducts.where(_groupIsLowStock).length;

    if (DesktopCanvas.isDesktopPlatform) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, widget.isEmbedded ? 8 : 16, 16, 4),
        child: DesktopStatBar(
          stats: [
            DesktopStat(
              value: '${_groupedProducts.length}',
              label: _localizations.products,
            ),
            DesktopStat(
              value: '₹${_formatCompactNumber(totalValue)}',
              label: _localizations.stockValue,
            ),
            DesktopStat(
              value: '${_allBatches.length}',
              label: _localizations.batch,
            ),
            DesktopStat(value: '$lowStock', label: _localizations.lowStock),
          ],
        ),
      );
    }

    final isDark = AppColors.isDark(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, widget.isEmbedded ? 8 : 16, 16, 4),
      child: GlassSummaryCard(
        preferenceKey: OverviewCollapsePrefs.pageAvailability,
        title: _localizations.stockValue,
        amount: '₹${_formatCompactNumber(totalValue)}',
        trailing: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.white.withValues(alpha: isDark ? 0.16 : 0.28),
            border: Border.all(color: AppTheme.white.withValues(alpha: 0.45)),
          ),
          child: Icon(
            Icons.inventory_2_outlined,
            size: 17,
            color: AppTheme.white.withValues(alpha: 0.95),
          ),
        ),
        stats: [
          GlassSummaryStat(
            value: '${_groupedProducts.length}',
            label: _localizations.products,
          ),
          GlassSummaryStat(
            value: '${_allBatches.length}',
            label: _localizations.batch,
          ),
          GlassSummaryStat(value: '$lowStock', label: _localizations.lowStock),
        ],
      ),
    );
  }

  Widget _outlineIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Icon(icon, size: 18, color: AppColors.secondaryText(context)),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    final total = _groupedProducts.length;
    final inStock = _groupedProducts.where(_groupIsInStock).length;
    final lowStock = _groupedProducts.where(_groupIsLowStock).length;
    final outOfStock = _groupedProducts
        .where((group) => group.totalStock == 0)
        .length;
    final expired = _groupedProducts
        .where((group) => group.hasExpiredStock)
        .length;

    return AppHorizontalChipStrip(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          _filterChip(
            label: _localizations.all,
            count: total,
            color: AppColors.action(context),
            selected: _stockFilter == 'all',
            onTap: () => _onStockFilterChanged('all'),
          ),
          const SizedBox(width: 8),
          _filterChip(
            label: _localizations.inStock,
            count: inStock,
            color: AppColors.action(context),
            selected: _stockFilter == 'in_stock',
            onTap: () => _onStockFilterChanged('in_stock'),
          ),
          const SizedBox(width: 8),
          _filterChip(
            label: _localizations.lowStock,
            count: lowStock,
            color: AppTheme.toneAmber,
            selected: _stockFilter == 'low_stock',
            onTap: () => _onStockFilterChanged('low_stock'),
          ),
          const SizedBox(width: 8),
          _filterChip(
            label: _localizations.outOfStock,
            count: outOfStock,
            color: AppTheme.error,
            selected: _stockFilter == 'out_of_stock',
            onTap: () => _onStockFilterChanged('out_of_stock'),
          ),
          const SizedBox(width: 8),
          _filterChip(
            label: _localizations.expired,
            count: expired,
            color: AppTheme.toneViolet,
            selected: _stockFilter == 'expired',
            onTap: () => _onStockFilterChanged('expired'),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required int count,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.12)
              : AppTheme.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.7)
                : AppColors.border(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              '$label  $count',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppColors.primaryText(context)
                    : AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.primaryText(context),
              ),
              decoration: InputDecoration(
                hintText: _localizations.searchProducts,
                hintStyle: AppTextStyle(
                  color: AppColors.mutedText(context),
                  fontFamily: 'Poppins',
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: AppColors.mutedText(context),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.mutedText(context),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.card(context),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: AppColors.border(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: AppColors.border(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: AppColors.action(context),
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _outlineIconButton(
            icon: Icons.tune_rounded,
            onTap: () {
              GlassyToast.show(
                context,
                'Use the status chips above to filter stock',
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatCompactNumber(double number) {
    if (number >= 10000000) {
      return '${(number / 10000000).toStringAsFixed(1)}Cr';
    } else if (number >= 100000) {
      return '${(number / 100000).toStringAsFixed(1)}L';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    }
    return number.toStringAsFixed(0);
  }
}
