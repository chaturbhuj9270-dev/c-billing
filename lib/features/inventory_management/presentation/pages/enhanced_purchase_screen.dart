import 'package:c_billing/core/services/local_database.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:c_billing/features/inventory_management/presentation/widgets/unit_chain_fields.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/services/live_refresh_mixin.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/common_widgets/file_preview_page.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import '../../offline/entities/purchase_entity.dart';
import '../../offline/controllers/purchase_batch_offline_controller.dart';
import '../../offline/controllers/purchase_offline_controller.dart';
import '../../data/services/purchase_sync_service.dart';
import '../../data/services/purchase_batch_sync_service.dart';
import '../../data/services/purchase_report_pdf_generator.dart';
import '../../domain/utils/gst_rate_parse.dart';
import '../../domain/utils/pack_purchase_pricing.dart';
import '../../domain/utils/sale_price_policy.dart';
import '../../domain/utils/purchase_batch_gst_link.dart';
import '../../domain/utils/purchase_product_custom_fields.dart';
import '../../domain/utils/purchase_batch_return_math.dart';
import '../../domain/utils/purchase_totals_math.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../supplier/offline/entities/supplier_entity.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../../product/data/services/product_sync_service.dart';
import '../widgets/purchase_filter_widget.dart';
import '../widgets/purchase_desktop_table.dart';
import '../widgets/purchase_list_widget.dart';
import 'purchase_cart_session_page.dart';
import 'purchase_settings_page.dart';
import 'purchase_report_settings_page.dart';
import 'invoice_scanner_page.dart';
import '../widgets/purchase_supplier_pick_sheet.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/glass_icon_fab.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:c_billing/core/ui/pane_visibility.dart';

// Lets the dashboard download button trigger the visible purchase report.
class PurchaseScreenActions {
  static final List<VoidCallback> _downloads = [];
  static VoidCallback? add;

  static void register(VoidCallback onDownload) => _downloads.add(onDownload);

  static void unregister(VoidCallback onDownload) =>
      _downloads.remove(onDownload);

  static void download() {
    if (_downloads.isEmpty) return;
    _downloads.last();
  }
}

// Enhanced Purchase Screen with purchase list as default view Features: Modern UI, filters, FAB for adding purchases, real-time updates
class EnhancedPurchaseScreen extends StatefulWidget {
  final bool isEmbedded;

  const EnhancedPurchaseScreen({super.key, this.isEmbedded = false});

  @override
  State<EnhancedPurchaseScreen> createState() => _EnhancedPurchaseScreenState();
}

class _EnhancedPurchaseScreenState extends State<EnhancedPurchaseScreen>
    with
        SingleTickerProviderStateMixin,
        LiveRefreshMixin<EnhancedPurchaseScreen>,
        PaneRefreshMixin<EnhancedPurchaseScreen> {
  @override
  Set<String> get liveRefreshEntities => const {'purchases', 'purchaseBatches'};

  late AppLocalizations _localizations;
  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;

  // Data
  List<PurchaseBatchEntity> _purchases = [];
  List<Map<String, dynamic>> _suppliers = [];
  Map<int, double> _invoiceTotalsByBatchId = {};
  bool _isLoading = true;

  // Filters
  PurchaseDateFilter _dateFilter = PurchaseDateFilter.all;
  String? _supplierFilter;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  String _search = '';

  // Streams
  StreamSubscription<void>? _purchaseStreamSubscription;
  bool _loadInFlight = false;
  bool _reloadQueued = false;
  StreamSubscription<List<SupplierEntity>>? _supplierStreamSubscription;
  StreamSubscription<void>? _purchaseChangeSubscription;
  StreamSubscription<void>? _purchaseReturnChangeSubscription;

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    LanguageService.instance.addListener(_onLanguageChanged);

    // Initialize animations
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeIn));

    PurchaseScreenActions.register(_generatePurchaseReport);
    PurchaseScreenActions.add = _navigateToAddPurchase;

    // Watch before reading, so no change in between is missed.
    _setupPurchaseStream();
    _loadPurchasesFromLocal();
    _setupSupplierStream();
    _setupCrossPageRefresh();

    // Start animation
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _animController.forward();
    });

    // Trigger background sync for both PurchaseEntity and PurchaseBatchEntity
    PurchaseSyncService.instance.syncNow();
    PurchaseBatchSyncService.instance.syncNow();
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
    PurchaseScreenActions.add = null;
    PurchaseScreenActions.unregister(_generatePurchaseReport);
    LanguageService.instance.removeListener(_onLanguageChanged);
    _animController.dispose();
    _purchaseStreamSubscription?.cancel();
    _supplierStreamSubscription?.cancel();
    _purchaseChangeSubscription?.cancel();
    _purchaseReturnChangeSubscription?.cancel();
    super.dispose();
  }

  // Load purchases directly from the local database
  Future<void> _loadPurchasesFromLocal() async {
    if (_loadInFlight) {
      _reloadQueued = true;
      return;
    }
    _loadInFlight = true;
    try {
      final controller = PurchaseBatchOfflineController.instance;

      var batches = await controller.getAllBatches(includeConsumed: true);
      debugPrint(
        '[EnhancedPurchase] Local cache found ${batches.length} batches',
      );

      if (batches.isEmpty) {
        debugPrint(
          '[EnhancedPurchase] Local cache empty, requesting sync service to download...',
        );
        await PurchaseBatchSyncService.instance.forceFullSync();
        batches = await controller.getAllBatches(includeConsumed: true);
        debugPrint(
          '[EnhancedPurchase] After batch sync: ${batches.length} batches',
        );
      }

      if (batches.isEmpty) {
        debugPrint(
          '[EnhancedPurchase] Still empty, syncing legacy purchases and backfilling stock...',
        );
        await PurchaseSyncService.instance.forceFullSync();
        final available = await controller.ensurePurchaseHistoryAvailable();
        batches = await controller.getAllBatches(includeConsumed: true);
        debugPrint(
          '[EnhancedPurchase] After legacy migration/backfill: $available batches',
        );
      }

      final invoiceTotals = await _invoiceTotalsFor(batches);

      if (mounted) {
        setState(() {
          _purchases = batches
            ..sort((a, b) {
              final c = b.purchaseDate.compareTo(a.purchaseDate);
              return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
            });
          _invoiceTotalsByBatchId = invoiceTotals;
          _isLoading = false;
        });
      }
    } catch (e, stack) {
      debugPrint(
        '[EnhancedPurchase] Error loading from the local database: $e',
      );
      debugPrint('[EnhancedPurchase] Stack: $stack');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } finally {
      _loadInFlight = false;
      if (_reloadQueued && mounted) {
        _reloadQueued = false;
        unawaited(_loadPurchasesFromLocal());
      }
    }
  }

  // Reload after every saved change of the purchases or their invoices.
  void _setupPurchaseStream() {
    final db = LocalDatabase.instance.db;
    _purchaseStreamSubscription = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.purchaseBatchRecords,
            db.purchaseRecords,
          ]),
        )
        .listen((_) => _reloadPurchases());
  }

  void _reloadPurchases() {
    if (mounted) reloadWhenVisible(_loadPurchasesFromLocal);
  }

  Future<Map<int, double>> _invoiceTotalsFor(
    List<PurchaseBatchEntity> batches,
  ) async {
    try {
      final invoices =
          await PurchaseOfflineController.instance.getAllPurchases();
      return invoiceTotalsByBatchId(
        batches: batches,
        purchases: invoices,
      );
    } catch (e) {
      debugPrint('[EnhancedPurchase] Invoice link failed: $e');
      return const {};
    }
  }

  // Setup supplier stream for filter dropdown
  void _setupSupplierStream() {
    // Load suppliers once instead of streaming to avoid rebuilds
    _loadSuppliers();
  }

  // Load suppliers once
  Future<void> _loadSuppliers() async {
    try {
      final suppliers = await SupplierOfflineController.instance
          .getAllSuppliers();
      if (mounted) {
        setState(() {
          _suppliers = suppliers
              .map(
                (s) => {
                  'id': s.serverId ?? s.id.toString(),
                  'firstName': s.firstName,
                  'lastName': s.lastName,
                  'fullName': '${s.firstName} ${s.lastName}'.trim(),
                  'contact': s.contact,
                },
              )
              .toList();
        });
      }
    } catch (e) {
      debugPrint('[EnhancedPurchase] Error loading suppliers: $e');
    }
  }

  // Listen for purchase / purchase-return changes from other screens
  void _setupCrossPageRefresh() {
    void reloadIfMounted(_) => _reloadPurchases();

    _purchaseChangeSubscription = DashboardRefreshService
        .instance
        .onPurchaseChanged
        .listen(reloadIfMounted);
    _purchaseReturnChangeSubscription = DashboardRefreshService
        .instance
        .onPurchaseReturnChanged
        .listen(reloadIfMounted);
  }

  // Supplier pick → multi-product cart session → back here
  void _navigateToAddPurchase() async {
    final supplier = await PurchaseSupplierPickSheet.show(context);
    if (supplier == null || !mounted) return;
    await showAppPage(
      context,
      PurchaseCartSessionPage(supplier: supplier),
    );
    _loadPurchasesFromLocal();
  }

  // Show purchase details bottom sheet (shared Add Product chrome)
  void _showPurchaseDetails(PurchaseBatchEntity purchase) {
    showAppFormSheet(
      context: context,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (sheetContext, controller) {
        final cardBg = AppColors.isDark(sheetContext)
            ? AppColors.card(sheetContext)
            : AppTheme.white;
        return AppFormSheetScaffold(
          scrollController: controller,
          icon: Icons.inventory_2_rounded,
          title: purchase.productName,
          subtitle: purchase.companyName.isNotEmpty
              ? purchase.companyName
              : null,
          onClose: () => Navigator.pop(sheetContext),
          footer: _PurchaseDetailsFooter(
            cardBg: cardBg,
            editLabel: _localizations.edit,
            deleteLabel: _localizations.delete,
            onEdit: () {
              Navigator.pop(sheetContext);
              _showEditPurchaseDialog(purchase);
            },
            onDelete: () {
              Navigator.pop(sheetContext);
              _confirmDeletePurchase(purchase);
            },
          ),
          body: _PurchaseDetailsBody(
            purchase: purchase,
            invoiceTotalAmount: _invoiceTotalsByBatchId[purchase.id],
          ),
        );
      },
    );
  }

  // Show purchase context menu on long press
  void _showPurchaseContextMenu(PurchaseBatchEntity purchase) {
    showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlassSheetHandle(),
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              purchase.productName,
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
          const Divider(height: 1),
          _buildContextMenuItem(
            icon: Icons.visibility_rounded,
            label: _localizations.viewDetails,
            onTap: () {
              Navigator.pop(context);
              _showPurchaseDetails(purchase);
            },
          ),
          _buildContextMenuItem(
            icon: Icons.edit_rounded,
            label: _localizations.edit,
            onTap: () {
              Navigator.pop(context);
              _showEditPurchaseDialog(purchase);
            },
          ),
          _buildContextMenuItem(
            icon: Icons.delete_outline_rounded,
            label: _localizations.delete,
            isDestructive: true,
            onTap: () {
              Navigator.pop(context);
              _confirmDeletePurchase(purchase);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildContextMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isDestructive ? AppTheme.red : AppTheme.grey700,
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: isDestructive
                    ? AppTheme.red
                    : AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Catalog product for a purchase batch.
  ///
  /// Trust the stored id only when the product name still matches. Recycled
  /// local ids otherwise open another product's pack prices on Edit Purchase.
  Future<ProductEntity?> _productForPurchaseBatch(
    PurchaseBatchEntity purchase,
  ) async {
    ProductEntity? product;
    try {
      product = await ProductOfflineController.instance.getProductByServerId(
        purchase.productId,
      );
      if (product == null) {
        final localId = parseLocalProductId(purchase.productId);
        if (localId != null) {
          product = await ProductOfflineController.instance.getProductById(
            localId,
          );
        }
      }
    } catch (_) {
      product = null;
    }

    bool sameProduct(ProductEntity candidate) {
      return batchBelongsToProduct(
        batchProductId: purchase.productId,
        productId: candidate.serverId ?? candidate.id.toString(),
        productName: candidate.name,
        batchProductName: purchase.productName,
        productCompanyName: candidate.companyName,
        batchCompanyName: purchase.companyName,
      );
    }

    if (product != null &&
        purchase.productName.trim().isNotEmpty &&
        !sameProduct(product)) {
      product = null;
    }
    if (product != null) return product;
    if (purchase.productName.trim().isEmpty) return null;

    try {
      final products = await ProductOfflineController.instance.getAllProducts();
      for (final candidate in products) {
        if (sameProduct(candidate)) return candidate;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  // Show edit purchase form sheet (shared Add Product chrome)
  Future<void> _showEditPurchaseDialog(PurchaseBatchEntity purchase) async {
    // Load product first so pack/master–subunit fields match Add Purchase.
    // A stored local id can now belong to a different product after the
    // catalog was rebuilt, so confirm the name before trusting the id.
    final editProduct = await _productForPurchaseBatch(purchase);

    final packSeed = editProduct == null
        ? null
        : PackPurchasePricing.seedEditPackForm(
            baseQty: purchase.quantityPurchased,
            basePurchasePrice: purchase.purchasePrice,
            batchSellingPrice: purchase.sellingPrice,
            productStockUnit: editProduct.unit,
            productPackUnit: editProduct.packUnit,
            productUnitsPerPack: editProduct.unitsPerPack,
            productPackSalesPrice: editProduct.packSalesPrice,
            productSalesPrice: editProduct.salesPrice,
            isPackContainer: UnitCatalogService.instance.isPackContainer,
            suggestedBaseUnit: PackUnitConversion.suggestedBaseUnitForPack,
            fallbackStockUnit: purchase.unit,
          );
    final editingAsPack = packSeed != null;

    final purchasePriceController = TextEditingController(
      text: editingAsPack
          ? MoneyFormat.amount(packSeed.basePurchasePrice)
          : MoneyFormat.amount(purchase.purchasePrice),
    );
    final packPurchasePriceController = TextEditingController(
      text: editingAsPack
          ? MoneyFormat.amount(packSeed.packPurchasePrice)
          : '',
    );
    final sellingPriceController = TextEditingController(
      text: MoneyFormat.amount(
        editingAsPack ? packSeed.packSalesPrice : purchase.sellingPrice,
      ),
    );
    final unitSalesPriceController = TextEditingController(
      text: editingAsPack
          ? MoneyFormat.amount(packSeed.unitSalesPrice)
          : '',
    );
    // Middle units (Pack of Box → Pack → Ampoule) with their own sale price.
    final middleUnits = UnitChainForm()
      ..load(
        !editingAsPack
            ? null
            : UnitChain.fromProduct(
                stockUnit: editProduct!.unit,
                packUnit: editProduct.packUnit,
                unitsPerPack: editProduct.unitsPerPack,
                innerUnit: editProduct.innerUnit,
                innerUnitsPerPack: editProduct.innerUnitsPerPack,
                baseQtyPerInner: editProduct.baseQtyPerInner,
                uomConversionsJson: editProduct.uomConversionsJson,
                catalogChildren: UnitCatalogService.instance.childrenOf(
                  editProduct.packUnit,
                ),
              ),
      );
    final unitsPerPackController = TextEditingController(
      text: editingAsPack && packSeed.unitsPerPack > 1
          ? '${packSeed.unitsPerPack}'
          : '',
    );
    final quantityController = TextEditingController(
      text: Qty.formatDisplay(
        editingAsPack ? packSeed.packQty : purchase.quantityPurchased,
      ),
    );
    final unitController = TextEditingController(
      text: editingAsPack ? packSeed.stockUnit : purchase.unit,
    );
    final packUnitLabel = editingAsPack ? packSeed.packUnit : '';
    final stockUnitLabel = editingAsPack ? packSeed.stockUnit : purchase.unit;
    final notesController = TextEditingController(text: purchase.notes ?? '');
    final warrantyController = TextEditingController(
      text: (purchase.warrantyMonths ?? 0) > 0
          ? purchase.warrantyMonths.toString()
          : '',
    );
    // Untouched prices keep their exact value; the box only shows 2 decimals.
    final shownPurchasePrice = purchasePriceController.text;
    final shownPackPrice = packPurchasePriceController.text;
    var syncingEditPackCost = false;

    void syncEditBaseFromPack() {
      if (!editingAsPack || syncingEditPackCost) return;
      final n = PackUnitConversion.normalizeUnitsPerPack(
        int.tryParse(unitsPerPackController.text.trim()),
      );
      final packPrice = double.tryParse(packPurchasePriceController.text.trim());
      if (n <= 1 || packPrice == null) return;
      syncingEditPackCost = true;
      purchasePriceController.text = PackPurchasePricing.formatBasePurchasePrice(
        PackPurchasePricing.basePurchaseFromPack(
          packPurchasePrice: packPrice,
          unitsPerPack: n,
        ),
      );
      syncingEditPackCost = false;
    }

    // Linked PurchaseEntity holds the GST/ITC snapshot (batch is FIFO-only).
    PurchaseEntity? linkedPurchase;
    try {
      final candidates = await PurchaseOfflineController.instance
          .getPurchasesByProductId(purchase.productId);
      linkedPurchase = findLinkedPurchaseForBatch(
        purchases: candidates,
        batch: purchase,
      );
    } catch (_) {
      linkedPurchase = null;
    }

    final showEditGst = linkedPurchase != null;
    final editIsInterstate = linkedPurchase?.isInterstate ?? false;
    final cgstPercentController = TextEditingController(
      text: formatGstPercent(linkedPurchase?.cgstPercent ?? 0),
    );
    final sgstPercentController = TextEditingController(
      text: formatGstPercent(linkedPurchase?.sgstPercent ?? 0),
    );
    final igstPercentController = TextEditingController(
      text: formatGstPercent(
        (linkedPurchase?.cgstPercent ?? 0) + (linkedPurchase?.sgstPercent ?? 0),
      ),
    );
    var syncingEditGstRates = false;

    DateTime? selectedPurchaseDate = purchase.purchaseDate;
    DateTime? selectedExpiryDate = purchase.expiryDate;
    DateTime? selectedProductionDate = purchase.productionDate;
    String? selectedSupplierId = purchase.supplierId;
    String? selectedSupplierName = purchase.supplierName;
    final originalQty = purchase.quantityPurchased;
    final consumed = originalQty - purchase.quantityRemaining;

    // Load custom columns + existing product values (editable on this sheet).
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final existingCustomFields =
        await _loadProductCustomFields(purchase.productId);
    final Map<String, TextEditingController> customTextControllers = {};
    final Map<String, dynamic> customFieldValues = {};
    for (final column in customColumns) {
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        customTextControllers[column.id] = TextEditingController(
          text: PurchaseProductCustomFields.textSeed(
            column: column,
            existing: existingCustomFields,
          ),
        );
      } else {
        customFieldValues[column.id] = PurchaseProductCustomFields.fieldSeed(
          column: column,
          existing: existingCustomFields,
        );
      }
    }

    Future<void> submitUpdate(BuildContext sheetContext) async {
      try {
        double newPurchasePrice;
        double newSellingPrice;
        double newQuantity;
        String newUnit;
        EditPackPurchaseSave? packSave;

        if (editingAsPack) {
          final packQty = Qty.tryParse(quantityController.text);
          final packPurchase =
              packPurchasePriceController.text == shownPackPrice
              ? packSeed.packPurchasePrice
              : double.tryParse(packPurchasePriceController.text.trim());
          final packSale =
              double.tryParse(sellingPriceController.text.trim()) ?? 0;
          final unitSale =
              double.tryParse(unitSalesPriceController.text.trim()) ?? 0;
          final units = PackUnitConversion.normalizeUnitsPerPack(
            int.tryParse(unitsPerPackController.text.trim()),
          );
          if (packQty == null ||
              packQty <= 0 ||
              packPurchase == null ||
              packPurchase < 0 ||
              units <= 1) {
            GlassyToast.show(
              sheetContext,
              units <= 1
                  ? _localizations.enterUnitsPerPackHint(
                      unitLabel: stockUnitLabel,
                      packLabel: packUnitLabel,
                    )
                  : _localizations.pleaseEnterValidPurchasePrice,
              isError: true,
            );
            return;
          }
          packSave = PackPurchasePricing.resolveEditPackSave(
            packQty: packQty,
            packPurchasePrice: packPurchase,
            packSalesPrice: packSale,
            unitSalesPrice: unitSale,
            unitsPerPack: units,
            packUnit: packUnitLabel,
            stockUnit: stockUnitLabel,
          );
          if (packSave == null) {
            GlassyToast.show(
              sheetContext,
              _localizations.pleaseEnterValidPurchasePrice,
              isError: true,
            );
            return;
          }
          if (!SalePricePolicy.isPackBuySalesAboveCost(
                packSale: packSale,
                packPurchase: packPurchase,
                unitSale: unitSale,
                unitPurchase: packSave.basePurchasePrice,
              ) ||
              !SalePricePolicy.areLevelSalesAboveCost(
                levels: middleUnits.fields?.allLevels ?? const [],
                unitPurchase: packSave.basePurchasePrice,
              )) {
            GlassyToast.warning(
              sheetContext,
              _localizations.salePriceMustExceedPurchasePrice,
            );
            return;
          }
          newQuantity = packSave.baseQty;
          newPurchasePrice = packSave.basePurchasePrice;
          newSellingPrice = packSave.unitSalesPrice;
          newUnit = packSave.stockUnit;
        } else {
          newPurchasePrice = purchasePriceController.text == shownPurchasePrice
              ? purchase.purchasePrice
              : double.tryParse(purchasePriceController.text) ??
                    purchase.purchasePrice;
          newSellingPrice = double.tryParse(sellingPriceController.text) ??
              purchase.sellingPrice;
          newQuantity = Qty.tryParse(quantityController.text) ??
              purchase.quantityPurchased;
          newUnit = unitController.text.trim().isNotEmpty
              ? unitController.text.trim()
              : purchase.unit;
          if (!SalePricePolicy.isFlatSaleAboveCost(
                sale: newSellingPrice,
                purchase: newPurchasePrice,
              )) {
            GlassyToast.warning(
              sheetContext,
              _localizations.salePriceMustExceedPurchasePrice,
            );
            return;
          }
        }

        final newNotes = notesController.text.trim().isNotEmpty
            ? notesController.text.trim()
            : null;
        final newWarranty = int.tryParse(warrantyController.text);

        // Validate: quantity cannot be less than already consumed
        if (newQuantity < consumed) {
          final returned = purchase.quantityReturned;
          final sold = PurchaseBatchReturnMath.quantitySoldExcludingReturns(
            quantityPurchased: purchase.quantityPurchased,
            quantityRemaining: purchase.quantityRemaining,
            quantityReturned: returned,
          );
          final reason = returned > Qty.epsilon && sold > Qty.epsilon
              ? _localizations.unitsSoldAndReturnedFromBatch(
                  sold: Qty.formatDisplay(sold),
                  returned: Qty.formatDisplay(returned),
                )
              : returned > Qty.epsilon
                  ? _localizations.unitsAlreadyReturnedFromBatch(
                      Qty.formatDisplay(returned),
                    )
                  : '${Qty.formatDisplay(consumed)} (${_localizations.alreadySold})';
          GlassyToast.show(
            sheetContext,
            'Quantity cannot be less than $reason',
            isError: true,
          );
          return;
        }

        // Calculate new remaining: newQuantity - consumed
        final newRemaining = newQuantity - consumed;

        double? editCgst;
        double? editSgst;
        bool? editGstApplied;
        if (showEditGst) {
          if (editIsInterstate) {
            final split =
                splitIgstPercent(parseGstPercent(igstPercentController.text));
            editCgst = split.cgst;
            editSgst = split.sgst;
          } else {
            editCgst = parseGstPercent(cgstPercentController.text);
            editSgst = parseGstPercent(sgstPercentController.text);
          }
          editGstApplied = (editCgst > 0 || editSgst > 0);
        }

        final controller = PurchaseBatchOfflineController.instance;
        await controller.updateBatch(
          id: purchase.id,
          purchasePrice: newPurchasePrice,
          sellingPrice: newSellingPrice,
          quantityPurchased: newQuantity,
          quantityRemaining: newRemaining,
          unit: newUnit,
          notes: newNotes,
          supplierId: selectedSupplierId,
          supplierName: selectedSupplierName,
          purchaseDate: selectedPurchaseDate,
          expiryDate: selectedExpiryDate,
          productionDate: selectedProductionDate,
          warrantyMonths: newWarranty,
        );

        // Recompute PurchaseEntity GST snapshot when a linked invoice exists.
        // Does not write supplier/customer ledger (batch edit never did).
        if (linkedPurchase != null) {
          // For inclusive GST, batch stores exclusive COGS — keep entity's
          // entered purchasePrice unless user changed qty only; still pass
          // batch price when entity price matches batch (exclusive shops).
          final entityPrice = linkedPurchase.isTaxInclusive
              ? linkedPurchase.purchasePrice
              : newPurchasePrice;
          await PurchaseOfflineController.instance.updatePurchase(
            id: linkedPurchase.id,
            quantity: newQuantity,
            unit: newUnit,
            purchasePrice: entityPrice,
            salesPrice: newSellingPrice,
            productionDate: selectedProductionDate,
            expiryDate: selectedExpiryDate,
            warrantyMonths: newWarranty,
            notes: newNotes,
            isGstApplied: editGstApplied,
            cgstPercent: editCgst,
            sgstPercent: editSgst,
            isInterstate: linkedPurchase.isInterstate,
          );
          PurchaseSyncService.instance.syncNow();
        }

        // Persist product custom fields + pack sale stamps on the product
        // master — not the batch. Never touches customer ledger.
        final textValues = <String, String>{
          for (final e in customTextControllers.entries) e.key: e.value.text,
        };
        final collected = customColumns.isEmpty
            ? null
            : PurchaseProductCustomFields.collect(
                columns: customColumns,
                textValues: textValues,
                fieldValues: customFieldValues,
              );
        try {
          final product =
              editProduct ?? await _productForPurchaseBatch(purchase);
          if (product != null && product.id != 0) {
            if (packSave != null) {
              await ProductOfflineController.instance.updateProduct(
                id: product.id,
                purchasePrice: packSave.basePurchasePrice,
                salesPrice: packSave.unitSalesPrice,
                unit: packSave.stockUnit,
                packUnit: packSave.packUnit,
                unitsPerPack: packSave.unitsPerPack,
                packSalesPrice: packSave.packSalesPrice,
                levelSalesPrices: {
                  for (final m in middleUnits.middlePrices)
                    m.unit: double.tryParse(m.price.text.trim()),
                },
                customFieldsJson: collected == null
                    ? null
                    : PurchaseProductCustomFields.encodeJsonForUpdate(
                        collected,
                      ),
                updateVariantFields: true,
                packFieldsOnly: true,
              );
            } else if (collected != null) {
              await ProductOfflineController.instance.updateProduct(
                id: product.id,
                customFieldsJson:
                    PurchaseProductCustomFields.encodeJsonForUpdate(collected),
              );
            }
            if (packSave != null || collected != null) {
              ProductSyncService.instance.syncNow();
              DashboardRefreshService.instance.notifyDataChanged(
                DataChangeType.product,
              );
            }
          }
        } catch (e) {
          debugPrint('[EditPurchase] Could not save product fields: $e');
        }

        // Notify dashboard
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.purchase,
        );

        // Trigger background sync
        PurchaseBatchSyncService.instance.syncNow();

        if (mounted && sheetContext.mounted) {
          Navigator.pop(sheetContext);
          GlassyToast.show(
            sheetContext,
            _localizations.purchaseUpdatedSuccessfully,
          );
        }
      } catch (e) {
        if (!sheetContext.mounted) return;
        GlassyToast.show(
          sheetContext,
          '${_localizations.errorUpdatingPurchase}: $e',
          isError: true,
        );
      }
    }

    if (!mounted) return;
    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (sheetContext, scrollController) => StatefulBuilder(
        builder: (sheetContext, setDialogState) {
          final cardBg = AppColors.isDark(sheetContext)
              ? AppColors.card(sheetContext)
              : AppTheme.white;
          return AppFormSheetScaffold(
            scrollController: scrollController,
            icon: Icons.edit_rounded,
            title: _localizations.editPurchase,
            subtitle: purchase.productName,
            onClose: () => Navigator.pop(sheetContext),
            footer: AppFormSheetFooter(
              cancelLabel: _localizations.cancel,
              onCancel: () => Navigator.pop(sheetContext),
              primaryLabel: _localizations.update,
              primaryIcon: Icons.check_rounded,
              onPrimary: () => submitUpdate(sheetContext),
            ),
            body: Column(
              children: [
                AppFormSectionCard(
                  background: cardBg,
                  title: _localizations.pricing,
                  children: [
                    if (editingAsPack) ...[
                      Text(
                        '${_localizations.masterUnitPurchaseLabel}: $packUnitLabel  ·  '
                        '${_localizations.subunitPurchaseLabel(packUnitLabel)}: $stockUnitLabel',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildEditField(
                        controller: unitsPerPackController,
                        label: _localizations.unitsPerPackLabel(
                          unitLabel: stockUnitLabel,
                          packLabel: packUnitLabel,
                          example: PackUnitConversion.unitsPerPackExample(
                            packUnit: packUnitLabel,
                            baseUnit: stockUnitLabel,
                          ),
                        ),
                        icon: Icons.grid_view_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                        onChanged: (_) {
                          syncEditBaseFromPack();
                          setDialogState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildEditField(
                        controller: packPurchasePriceController,
                        label: _localizations.purchasePricePerPack(packUnitLabel),
                        icon: Icons.currency_rupee_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) {
                          syncEditBaseFromPack();
                          setDialogState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      _buildEditField(
                        controller: purchasePriceController,
                        label: _localizations.purchasePricePerUnitAuto(
                          stockUnitLabel,
                        ),
                        icon: Icons.currency_rupee_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        readOnly: true,
                      ),
                      const SizedBox(height: 12),
                      PriceFieldGrid(
                        children: [
                          _buildEditField(
                            controller: sellingPriceController,
                            label: _localizations.salePricePerPack(
                              packUnitLabel,
                            ),
                            icon: Icons.sell_rounded,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                          for (final m in middleUnits.middlePrices)
                            _buildEditField(
                              controller: m.price,
                              label: _localizations.salePricePerPack(m.unit),
                              icon: Icons.sell_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                            ),
                          _buildEditField(
                            controller: unitSalesPriceController,
                            label: _localizations.salePricePerUnitLoose(
                              stockUnitLabel,
                            ),
                            icon: Icons.sell_outlined,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        middleUnits.isActive
                            ? _localizations.unitChainSalePriceHint(
                                stockUnitLabel,
                              )
                            : _localizations.packSalePricesEnterHint,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildEditField(
                              controller: quantityController,
                              label:
                                  '${_localizations.quantity} ($packUnitLabel; min base: ${Qty.formatDisplay(consumed)} sold)',
                              icon: Icons.inventory_2_rounded,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildEditField(
                              controller: unitController,
                              label: _localizations.unit,
                              icon: Icons.straighten_rounded,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      _buildEditField(
                        controller: purchasePriceController,
                        label: _localizations.purchasePrice,
                        icon: Icons.currency_rupee_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildEditField(
                        controller: sellingPriceController,
                        label: _localizations.salesPrice,
                        icon: Icons.sell_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildEditField(
                              controller: quantityController,
                              label:
                                  '${_localizations.quantity} (min: $consumed sold)',
                              icon: Icons.inventory_2_rounded,
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildEditField(
                              controller: unitController,
                              label: _localizations.unit,
                              icon: Icons.straighten_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (showEditGst) ...[
                      const SizedBox(height: 12),
                      if (editIsInterstate)
                        _buildEditField(
                          controller: igstPercentController,
                          label: _localizations.igstPercent,
                          icon: Icons.percent_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: _buildEditField(
                                controller: cgstPercentController,
                                label: _localizations.cgstPercent,
                                icon: Icons.percent_rounded,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (v) {
                                  if (syncingEditGstRates) return;
                                  syncingEditGstRates = true;
                                  final parsed = parseGstPercent(v);
                                  sgstPercentController.text =
                                      formatGstPercent(parsed);
                                  igstPercentController.text =
                                      formatGstPercent(parsed * 2);
                                  syncingEditGstRates = false;
                                  setDialogState(() {});
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildEditField(
                                controller: sgstPercentController,
                                label: _localizations.sgstPercent,
                                icon: Icons.percent_rounded,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (v) {
                                  if (syncingEditGstRates) return;
                                  syncingEditGstRates = true;
                                  final parsed = parseGstPercent(v);
                                  cgstPercentController.text =
                                      formatGstPercent(parsed);
                                  igstPercentController.text =
                                      formatGstPercent(parsed * 2);
                                  syncingEditGstRates = false;
                                  setDialogState(() {});
                                },
                              ),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  background: cardBg,
                  title: _localizations.supplier,
                  children: [
                    InkWell(
                      onTap: () async {
                        final supplier =
                            await _showSupplierPickerDialog(sheetContext);
                        if (supplier != null) {
                          setDialogState(() {
                            selectedSupplierId = supplier['id'] as String?;
                            selectedSupplierName =
                                supplier['fullName'] as String?;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border(context)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_rounded,
                              size: 20,
                              color: AppColors.mutedText(context),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                selectedSupplierName ??
                                    _localizations.selectSupplier,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                  color: selectedSupplierName != null
                                      ? AppColors.primaryText(context)
                                      : AppColors.mutedText(context),
                                ),
                              ),
                            ),
                            if (selectedSupplierName != null)
                              GestureDetector(
                                onTap: () {
                                  setDialogState(() {
                                    selectedSupplierId = null;
                                    selectedSupplierName = null;
                                  });
                                },
                                child: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: AppColors.mutedText(context),
                                ),
                              ),
                            if (selectedSupplierName == null)
                              Icon(Icons.arrow_drop_down, color: AppColors.mutedText(context)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  background: cardBg,
                  title: _localizations.purchaseDate,
                  children: [
                    InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: sheetContext,
                          initialDate: selectedPurchaseDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate:
                              DateTime.now().add(const Duration(days: 1)),
                        );
                        if (date != null) {
                          setDialogState(() => selectedPurchaseDate = date);
                        }
                      },
                      child: _buildDateField(
                        label: _localizations.purchaseDate,
                        date: selectedPurchaseDate,
                        icon: Icons.calendar_today_rounded,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final date = await showDatePicker(
                                context: sheetContext,
                                initialDate:
                                    selectedProductionDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 1),
                                ),
                              );
                              if (date != null) {
                                setDialogState(
                                  () => selectedProductionDate = date,
                                );
                              }
                            },
                            child: _buildDateField(
                              label: _localizations.mfgDate,
                              date: selectedProductionDate,
                              icon: Icons.factory_rounded,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final date = await showDatePicker(
                                context: sheetContext,
                                initialDate: selectedExpiryDate ??
                                    DateTime.now().add(
                                      const Duration(days: 365),
                                    ),
                                firstDate: DateTime.now(),
                                lastDate: DateTime(2035),
                              );
                              if (date != null) {
                                setDialogState(() => selectedExpiryDate = date);
                              }
                            },
                            child: _buildDateField(
                              label: _localizations.expiry,
                              date: selectedExpiryDate,
                              icon: Icons.event_busy_rounded,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildEditField(
                      controller: warrantyController,
                      label: _localizations.warrantyMonths,
                      icon: Icons.verified_user_rounded,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  background: cardBg,
                  title: _localizations.notes,
                  children: [
                    _buildEditField(
                      controller: notesController,
                      textCapitalization: TextCapitalization.sentences,
                      label: _localizations.notes,
                      icon: Icons.notes_rounded,
                      maxLines: 3,
                    ),
                  ],
                ),
                if (customColumns.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  AppFormSectionCard(
                    background: cardBg,
                    // No "CUSTOM FIELDS" label — same chrome as Notes / dates.
                    children: [
                      for (var i = 0; i < customColumns.length; i++) ...[
                        if (i > 0) const SizedBox(height: 12),
                        _buildEditCustomField(
                          column: customColumns[i],
                          textController:
                              customTextControllers[customColumns[i].id],
                          fieldValues: customFieldValues,
                          setDialogState: setDialogState,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  // Build a text field for the edit dialog
  Widget _buildEditField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
    bool readOnly = false,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      textCapitalization: textCapitalization,
      inputFormatters: AppTextCase.formatters(textCapitalization),
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      readOnly: readOnly,
      style: AppTextStyle(fontFamily: 'Poppins', fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          color: AppColors.mutedText(context),
        ),
        prefixIcon: Icon(icon, size: 20, color: AppColors.accent(context)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border(context)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.accent(context), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
        isDense: true,
      ),
    );
  }

  // Build a date display field for the edit dialog
  Widget _buildDateField({
    required String label,
    required DateTime? date,
    required IconData icon,
  }) {
    final dateFormat = DateFormat('dd MMM yyyy');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border(context)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent(context)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: AppColors.mutedText(context),
                  ),
                ),
                Text(
                  date != null
                      ? dateFormat.format(date)
                      : _localizations.notSet,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: date != null ? AppColors.primaryText(context) : AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Load custom field values from the product
  Future<Map<String, dynamic>> _loadProductCustomFields(
    String productId,
  ) async {
    try {
      final product = await ProductOfflineController.instance
          .getProductByServerId(productId);
      if (product != null &&
          product.customFieldsJson != null &&
          product.customFieldsJson!.isNotEmpty) {
        return jsonDecode(product.customFieldsJson!) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error loading product custom fields: $e');
    }
    return {};
  }

  /// Editable custom field matching Notes / date field chrome (white card inputs).
  Widget _buildEditCustomField({
    required CustomColumn column,
    required TextEditingController? textController,
    required Map<String, dynamic> fieldValues,
    required StateSetter setDialogState,
  }) {
    final primaryColor = AppColors.accent(context);
    final label = column.name + (column.isRequired ? ' *' : '');
    final hint =
        column.placeholder ?? 'Enter ${column.name.toLowerCase()}';

    switch (column.type) {
      case CustomColumnType.text:
        return _buildEditField(
          controller: textController!,
          label: label,
          icon: Icons.text_fields_rounded,
        );
      case CustomColumnType.number:
        return _buildEditField(
          controller: textController!,
          label: label,
          icon: Icons.numbers_rounded,
          keyboardType: TextInputType.number,
        );
      case CustomColumnType.decimal:
        return _buildEditField(
          controller: textController!,
          label: label,
          icon: Icons.percent_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        );
      case CustomColumnType.date:
        final currentValue = fieldValues[column.id]?.toString();
        DateTime? selectedDate;
        if (currentValue != null && currentValue.isNotEmpty) {
          try {
            selectedDate = DateTime.parse(currentValue);
          } catch (_) {}
        }
        return InkWell(
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: selectedDate ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (date != null) {
              setDialogState(() {
                fieldValues[column.id] =
                    date.toIso8601String().split('T').first;
              });
            }
          },
          child: _buildDateField(
            label: label,
            date: selectedDate,
            icon: Icons.calendar_today_rounded,
          ),
        );
      case CustomColumnType.dropdown:
        final currentValue = fieldValues[column.id]?.toString();
        return DropdownButtonFormField<String>(
          initialValue: (currentValue != null && currentValue.isNotEmpty)
              ? currentValue
              : null,
          decoration: InputDecoration(
            labelText: label,
            labelStyle: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              color: AppColors.mutedText(context),
            ),
            prefixIcon: Icon(
              Icons.arrow_drop_down_circle_rounded,
              size: 20,
              color: primaryColor,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            isDense: true,
          ),
          hint: Text(
            hint,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: AppColors.mutedText(context),
            ),
          ),
          items: (column.dropdownOptions ?? []).map((option) {
            return DropdownMenuItem<String>(
              value: option,
              child: Text(option, style: const AppTextStyle(fontFamily: 'Poppins')),
            );
          }).toList(),
          onChanged: (value) {
            setDialogState(() => fieldValues[column.id] = value);
          },
        );
      case CustomColumnType.boolean:
        final currentValue = fieldValues[column.id] == true;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border(context)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.toggle_on_rounded, size: 20, color: primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const AppTextStyle(fontFamily: 'Poppins', fontSize: 14),
                ),
              ),
              Switch(
                value: currentValue,
                onChanged: (value) {
                  setDialogState(() => fieldValues[column.id] = value);
                },
              ),
            ],
          ),
        );
    }
  }

  // Show supplier picker dialog
  Future<Map<String, dynamic>?> _showSupplierPickerDialog(
    BuildContext parentContext,
  ) async {
    return await showAppDialog<Map<String, dynamic>>(
      context: parentContext,
      builder: (context) {
        var filtered = _suppliers.toList();
        return StatefulBuilder(
          builder: (context, setPickerState) => AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              _localizations.selectSupplier,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                color: AppColors.accent(context),
                fontSize: 16,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: Column(
                children: [
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search supplier...',
                      hintStyle: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                      ),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      isDense: true,
                    ),
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                    ),
                    onChanged: (q) {
                      setPickerState(() {
                        filtered = _suppliers
                            .where(
                              (s) => (s['fullName'] as String)
                                  .toLowerCase()
                                  .contains(q.toLowerCase()),
                            )
                            .toList();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              _localizations.noSuppliersFound,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                color: AppColors.mutedText(context),
                                fontSize: 13,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final supplier = filtered[index];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  supplier['fullName'] as String,
                                  style: const AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: supplier['contact'] != null
                                    ? Text(
                                        supplier['contact'] as String,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: AppColors.mutedText(context),
                                        ),
                                      )
                                    : null,
                                onTap: () => Navigator.pop(context, supplier),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _deleteBatchConsumptionWarning(PurchaseBatchEntity purchase) {
    final returned = purchase.quantityReturned;
    final sold = PurchaseBatchReturnMath.quantitySoldExcludingReturns(
      quantityPurchased: purchase.quantityPurchased,
      quantityRemaining: purchase.quantityRemaining,
      quantityReturned: returned,
    );
    if (returned > Qty.epsilon && sold > Qty.epsilon) {
      return _localizations.unitsSoldAndReturnedFromBatch(
        sold: Qty.formatDisplay(sold),
        returned: Qty.formatDisplay(returned),
      );
    }
    if (returned > Qty.epsilon) {
      return _localizations.unitsAlreadyReturnedFromBatch(
        Qty.formatDisplay(returned),
      );
    }
    return '${Qty.formatDisplay(sold)} units already sold from this batch';
  }

  // Confirm and delete a purchase batch
  void _confirmDeletePurchase(PurchaseBatchEntity purchase) {
    showAppDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            _localizations.deletePurchase,
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              color: AppTheme.red,
              fontSize: 16,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _localizations.confirmDeletePurchase,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.red.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.red.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      purchase.productName,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Qty: ${Qty.formatDisplay(purchase.quantityPurchased)} ${purchase.unit} • ${MoneyFormat.rupee(purchase.purchasePrice)}/unit',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                    if (purchase.quantityRemaining <
                        purchase.quantityPurchased) ...[
                      const SizedBox(height: 4),
                      Text(
                        '⚠ ${_deleteBatchConsumptionWarning(purchase)}',
                        style: const AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: AppTheme.orange,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This action cannot be undone. Stock will be adjusted accordingly.',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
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
                try {
                  final controller = PurchaseBatchOfflineController.instance;
                  await controller.deleteBatch(purchase.id);

                  // Update product stock
                  DashboardRefreshService.instance.notifyDataChanged(
                    DataChangeType.purchase,
                  );
                  DashboardRefreshService.instance.notifyDataChanged(
                    DataChangeType.product,
                  );

                  // Trigger background sync
                  PurchaseBatchSyncService.instance.syncNow();

                  if (mounted && context.mounted) {
                    Navigator.pop(context);
                    GlassyToast.show(
                      context,
                      _localizations.purchaseDeletedSuccessfully,
                    );
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  GlassyToast.show(
                    context,
                    '${_localizations.errorDeletingPurchase}: $e',
                    isError: true,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.red,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Delete',
                style: AppTextStyle(fontFamily: 'Poppins', color: AppTheme.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : GlassIconFab(
              tooltip: _localizations.addPurchase,
              onPressed: _navigateToAddPurchase,
            ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (!widget.isEmbedded) _buildHeader(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SlideTransition(
                  position: _offsetAnimation,
                  child: FadeTransition(
                    opacity: _opacityAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        PurchaseSummaryWidget(
                          purchases: _searchedPurchases,
                          dateFilter: _dateFilter,
                          supplierFilter: _supplierFilter,
                          customStartDate: _customStartDate,
                          customEndDate: _customEndDate,
                          invoiceTotalsByBatchId: _invoiceTotalsByBatchId,
                        ),
                        const SizedBox(height: 12),
                        if (DesktopCanvas.wide(context)) ...[
                          Expanded(child: _buildDesktopTable()),
                          // Room for the add button of the expanded view.
                          SizedBox(height: widget.isEmbedded ? 16 : 88),
                        ] else ...[
                          _buildFilters(),
                          const SizedBox(height: 12),
                          Expanded(child: _buildList(_purchases)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters({bool toolbar = false}) {
    return PurchaseFilterWidget(
      toolbar: toolbar,
      selectedDateFilter: _dateFilter,
      selectedSupplierId: _supplierFilter,
      suppliers: _suppliers,
      customStartDate: _customStartDate,
      customEndDate: _customEndDate,
      onDateFilterChanged: (filter) {
        setState(() => _dateFilter = filter);
      },
      onSupplierChanged: (supplierId) {
        setState(() => _supplierFilter = supplierId);
      },
      onCustomDateRangeSelected: (start, end) {
        setState(() {
          _customStartDate = start;
          _customEndDate = end;
        });
      },
      allLabel: _localizations.all,
      todayLabel: _localizations.today,
      supplierLabel: toolbar
          ? _localizations.allSuppliers
          : _localizations.supplier,
    );
  }

  Future<void> _refresh() => PullToRefresh.syncAndReload(
    entities: liveRefreshEntities,
    reload: _loadPurchasesFromLocal,
  );

  Widget _buildList(List<PurchaseBatchEntity> purchases) {
    return PurchaseListWidget(
      purchases: purchases,
      isLoading: _isLoading,
      dateFilter: _dateFilter,
      supplierFilter: _supplierFilter,
      customStartDate: _customStartDate,
      customEndDate: _customEndDate,
      invoiceTotalsByBatchId: _invoiceTotalsByBatchId,
      onRefresh: _refresh,
      onPurchaseTap: _showPurchaseDetails,
      onPurchaseLongPress: _showPurchaseContextMenu,
      emptyTitle: _localizations.noPurchasesFound,
      emptySubtitle: _localizations.trackPurchases,
      isSearching: _activeSearch.isNotEmpty,
    );
  }

  Widget _buildDesktopTable() {
    return PurchaseDesktopTable(
      purchases: _filteredPurchases,
      invoiceTotalsByBatchId: _invoiceTotalsByBatchId,
      localizations: _localizations,
      isLoading: _isLoading,
      filters: _buildFilters(toolbar: true),
      // Without purchases the list shows its usual empty state.
      emptyState: _buildList(const []),
      filterKey: (
        _dateFilter,
        _supplierFilter,
        _customStartDate,
        _customEndDate,
        _search,
      ),
      searchQuery: _search,
      onSearchChanged: (query) => setState(() => _search = query),
      onRefresh: _refresh,
      onPurchaseTap: _showPurchaseDetails,
      onPurchaseMenu: _showPurchaseContextMenu,
    );
  }

  /// Only the desktop table has a search field. In a window made narrow the
  /// text must not go on hiding purchases.
  String get _activeSearch =>
      DesktopCanvas.wide(context) ? _search.trim() : '';

  List<PurchaseBatchEntity> get _searchedPurchases =>
      searchPurchases(_purchases, _activeSearch);

  // ── Filtered purchases (same PurchaseTotalsMath as list / TOTAL VALUE) ──
  List<PurchaseBatchEntity> get _filteredPurchases {
    return PurchaseTotalsMath.filterByPeriod(
      _searchedPurchases,
      purchaseDateOf: (p) => p.purchaseDate,
      period: purchaseDateFilterToPeriod(_dateFilter),
      customStart: _customStartDate,
      customEnd: _customEndDate,
      extraKeep: (p) {
        if (_supplierFilter == null || _supplierFilter!.isEmpty) return true;
        return p.supplierId == _supplierFilter;
      },
    );
  }

  String _buildFilterDescription() {
    final parts = <String>[];
    if (_dateFilter == PurchaseDateFilter.today) {
      parts.add('Today');
    } else if (_dateFilter == PurchaseDateFilter.thisMonth) {
      parts.add('This Month');
    } else if (_dateFilter == PurchaseDateFilter.thisYear) {
      parts.add('This Year');
    } else if (_dateFilter == PurchaseDateFilter.custom &&
        _customStartDate != null) {
      final dateFormat = DateFormat('dd MMM yyyy');
      final start = dateFormat.format(_customStartDate!);
      if (_customEndDate == null || _customStartDate == _customEndDate) {
        parts.add(start);
      } else {
        final end = dateFormat.format(_customEndDate!);
        parts.add('$start - $end');
      }
    } else {
      parts.add('All Time');
    }
    if (_supplierFilter != null && _supplierFilter!.isNotEmpty) {
      final supplierName = _suppliers
          .where((s) => s['id'] == _supplierFilter)
          .map((s) => s['name'] as String?)
          .firstOrNull;
      if (supplierName != null) {
        parts.add('Supplier: $supplierName');
      }
    }
    if (_activeSearch.isNotEmpty) parts.add('Search: $_activeSearch');
    return parts.join(' | ');
  }

  // Flag to prevent concurrent report generation
  bool _isGeneratingReport = false;

  // ── Generate & show purchase report ──
  Future<void> _generatePurchaseReport() async {
    debugPrint(
      '[PurchaseReport] Button tapped! _isGeneratingReport=$_isGeneratingReport',
    );

    // Prevent concurrent generation
    if (_isGeneratingReport) {
      debugPrint('[PurchaseReport] Already generating, skipping');
      return;
    }

    final filtered = _filteredPurchases;
    debugPrint('[PurchaseReport] Filtered purchases: ${filtered.length}');

    if (filtered.isEmpty) {
      debugPrint('[PurchaseReport] No data - showing snackbar');
      if (mounted) {
        GlassyToast.show(context, 'No purchase data to generate report', kind: GlassyToastKind.warning);
      }
      return;
    }

    _isGeneratingReport = true;

    // Show loading indicator
    if (mounted) {
      GlassyToast.show(context, 'Generating PDF report...', kind: GlassyToastKind.primary);
    }

    try {
      debugPrint(
        '[PurchaseReport] Generating PDF for ${filtered.length} entries...',
      );

      final pdfBytes = await PurchaseReportPdfGenerator.generate(
        purchases: filtered,
        filterDescription: _buildFilterDescription(),
        invoiceTotalsByBatchId: _invoiceTotalsByBatchId,
      );

      debugPrint('[PurchaseReport] PDF generated: ${pdfBytes.length} bytes');

      if (kIsWeb) {
        if (mounted) GlassyToast.dismiss();
        if (!mounted) return;
        await FilePreviewPage.open(
          context,
          isReport: true,
          bytes: pdfBytes,
          fileName: 'Purchase Report',
          fileType: FilePreviewType.pdf,
          subtitle:
              '${filtered.length} entries • ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
          details: FilePreviewDetails(
            title: 'Report preview',
            documentNo: 'Purchase Report',
            dateLabel: DateFormat('dd MMM yyyy').format(DateTime.now()),
            itemsQty: '${filtered.length} entries',
          ),
        );
        return;
      }

      // Save to temporary file for preview
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final tempFile = File('${tempDir.path}/purchase_report_$timestamp.pdf');
      await tempFile.writeAsBytes(pdfBytes);

      // Dismiss loading snackbar
      if (mounted) {
        GlassyToast.dismiss();
      }

      if (!mounted) {
        _isGeneratingReport = false;
        return;
      }

      // Navigate to file preview page
      await FilePreviewPage.open(
        context,
        isReport: true,
        file: tempFile,
        fileName: 'Purchase Report',
        fileType: FilePreviewType.pdf,
        subtitle:
            '${filtered.length} entries • ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
        details: FilePreviewDetails(
          title: 'Report preview',
          documentNo: 'Purchase Report',
          dateLabel: DateFormat('dd MMM yyyy').format(DateTime.now()),
          itemsQty: '${filtered.length} entries',
        ),
      );

      _isGeneratingReport = false;
    } catch (e, stack) {
      debugPrint('[PurchaseReport] Error: $e');
      debugPrint('[PurchaseReport] Stack: $stack');
      if (mounted) {
        GlassyToast.dismiss();
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e, fallback: 'Failed to generate report'), isError: true);
      }
    } finally {
      _isGeneratingReport = false;
    }
  }

  Widget _buildHeader() {
    return SlideTransition(
      position: _offsetAnimation,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: AppTopBar(
          title: _localizations.purchase,
          subtitle: _localizations.trackPurchases,
          actions: [
            if (InvoiceScannerPage.entryVisible)
              AppTopBar.action(
                icon: Icons.document_scanner_rounded,
                onTap: () async {
                  final result =
                      await showAppPage(context, const InvoiceScannerPage());
                  if (result == true && mounted) {
                    setState(() {});
                  }
                },
              ),
            AppTopBar.action(
              icon: Icons.description_rounded,
              onTap: _generatePurchaseReport,
            ),
            PopupMenuButton<String>(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (value) async {
                if (value == 'purchase_settings') {
                  await showAppPage(context, const PurchaseSettingsPage());
                  setState(() {});
                } else if (value == 'report_settings') {
                  await showAppPage(
                    context,
                    const PurchaseReportSettingsPage(),
                  );
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'purchase_settings',
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        color: AppTheme.grey700,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Purchase Settings',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'report_settings',
                  child: Row(
                    children: [
                      Icon(
                        Icons.view_column_rounded,
                        color: AppTheme.grey700,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Report Settings',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              child: Builder(
                builder: (context) => AppTopBar.actionFace(
                  context,
                  icon: Icons.settings_rounded,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Purchase details body (header/footer come from AppFormSheetScaffold)
class _PurchaseDetailsBody extends StatefulWidget {
  final PurchaseBatchEntity purchase;
  final double? invoiceTotalAmount;

  const _PurchaseDetailsBody({
    required this.purchase,
    this.invoiceTotalAmount,
  });

  @override
  State<_PurchaseDetailsBody> createState() => _PurchaseDetailsBodyState();
}

class _PurchaseDetailsBodyState extends State<_PurchaseDetailsBody> {
  late final AppLocalizations _localizations = AppLocalizations.of(
    LanguageService.instance.currentLanguage,
  );

  double get totalAmount => PurchaseTotalsMath.displayLineTotal(
        quantityPurchased: widget.purchase.quantityPurchased,
        purchasePrice: widget.purchase.purchasePrice,
        invoiceTotalAmount: widget.invoiceTotalAmount,
      );

  double get unitPrice => PurchaseTotalsMath.displayUnitPrice(
        quantityPurchased: widget.purchase.quantityPurchased,
        purchasePrice: widget.purchase.purchasePrice,
        invoiceTotalAmount: widget.invoiceTotalAmount,
      );

  Future<Map<String, dynamic>> _loadProductCustomFields() async {
    try {
      final product = await ProductOfflineController.instance
          .getProductByServerId(widget.purchase.productId);
      if (product != null &&
          product.customFieldsJson != null &&
          product.customFieldsJson!.isNotEmpty) {
        return jsonDecode(product.customFieldsJson!) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error loading product custom fields: $e');
    }
    return {};
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final timeFormat = DateFormat('hh:mm a');
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final cardBg = AppColors.isDark(context)
        ? AppColors.card(context)
        : AppTheme.white;
    final purchase = widget.purchase;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFormSectionCard(
          background: cardBg,
          title: _localizations.quantity,
          children: [
            _buildDetailRow(
              _localizations.quantity,
              '${Qty.formatDisplay(purchase.quantityPurchased)} ${purchase.unit}',
            ),
            _buildDetailRow(
              _localizations.purchasePrice,
              '${MoneyFormat.rupee(unitPrice)}/${_localizations.perUnit}',
            ),
            _buildDetailRow(
              _localizations.salesPrice,
              '${MoneyFormat.rupee(purchase.sellingPrice)}/${_localizations.perUnit}',
            ),
            _buildDetailRow(
              _localizations.totalAmount,
              MoneyFormat.rupee(totalAmount),
              highlight: true,
            ),
          ],
        ),
        if (purchase.supplierName != null &&
            purchase.supplierName!.isNotEmpty) ...[
          const SizedBox(height: 14),
          AppFormSectionCard(
            background: cardBg,
            title: _localizations.supplier,
            children: [
              _buildDetailRow(_localizations.supplier, purchase.supplierName!),
            ],
          ),
        ],
        const SizedBox(height: 14),
        AppFormSectionCard(
          background: cardBg,
          title: _localizations.purchaseDate,
          children: [
            _buildDetailRow(
              _localizations.purchaseDate,
              dateFormat.format(purchase.purchaseDate),
            ),
            _buildDetailRow(
              'Time',
              timeFormat.format(purchase.purchaseDate),
            ),
            if (purchase.productionDate != null)
              _buildDetailRow(
                _localizations.productionDate,
                dateFormat.format(purchase.productionDate!),
              ),
            if (purchase.expiryDate != null)
              _buildDetailRow(
                _localizations.expiryDate,
                dateFormat.format(purchase.expiryDate!),
              ),
            if (purchase.warrantyMonths != null &&
                purchase.warrantyMonths! > 0)
              _buildDetailRow(
                _localizations.warrantyMonths,
                '${purchase.warrantyMonths} months',
              ),
          ],
        ),
        if (purchase.notes != null && purchase.notes!.isNotEmpty) ...[
          const SizedBox(height: 14),
          AppFormSectionCard(
            background: cardBg,
            title: _localizations.notes,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.chipFill(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  purchase.notes!,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ],
        if (customColumns.isNotEmpty) ...[
          const SizedBox(height: 14),
          AppFormSectionCard(
            background: cardBg,
            // No CUSTOM FIELDS label — field names are the row labels.
            children: [
              FutureBuilder<Map<String, dynamic>>(
                future: _loadProductCustomFields(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.accent(context),
                          ),
                        ),
                      ),
                    );
                  }
                  final fieldValues = snapshot.data ?? {};
                  return Column(
                    children: customColumns.map((column) {
                      final value = fieldValues[column.id];
                      final displayValue =
                          _formatCustomFieldValue(column, value);
                      return _buildDetailRow(column.name, displayValue);
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _formatCustomFieldValue(CustomColumn column, dynamic value) {
    if (value == null) return '-';

    switch (column.type) {
      case CustomColumnType.date:
        if (value.toString().isNotEmpty) {
          try {
            final date = DateTime.parse(value.toString());
            return DateFormat('dd MMM yyyy').format(date);
          } catch (_) {
            return value.toString();
          }
        }
        return '-';
      case CustomColumnType.boolean:
        return value == true || value == 'true'
            ? _localizations.yes
            : _localizations.no;
      default:
        return value.toString().isEmpty ? '-' : value.toString();
    }
  }

  Widget _buildDetailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
              fontSize: 14,
              color: AppColors.mutedText(context),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                fontSize: highlight ? 16 : 14,
                color: highlight
                    ? AppColors.actionBright(context)
                    : AppColors.primaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sticky Edit + Delete footer matching AppFormSheetFooter chrome.
class _PurchaseDetailsFooter extends StatelessWidget {
  final Color cardBg;
  final String editLabel;
  final String deleteLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PurchaseDetailsFooter({
    required this.cardBg,
    required this.editLabel,
    required this.deleteLabel,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(
          top: BorderSide(color: AppColors.border(context)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: Text(
                  editLabel,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.action(context),
                  side: BorderSide(
                    color: AppColors.action(context).withValues(alpha: 0.45),
                  ),
                  backgroundColor: cardBg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(
                  deleteLabel,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.red,
                  side: const BorderSide(color: AppTheme.red),
                  backgroundColor: cardBg,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
