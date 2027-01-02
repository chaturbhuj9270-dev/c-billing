import 'dart:async';
import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/services/purchase_unit_link.dart';
import 'package:c_billing/core/services/gst_mode_resolver.dart';
import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import '../../domain/entities/product.dart';
import '../../data/services/purchase_sync_service.dart';
import '../../data/services/purchase_batch_sync_service.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/data/services/product_sync_service.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../../supplier/offline/entities/supplier_entity.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../../company/offline/entities/company_entity.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../../../core/services/inventory_integration_service.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../domain/utils/purchase_line_total.dart';
import '../../domain/utils/pack_purchase_pricing.dart';
import '../../domain/utils/sale_price_policy.dart';
import '../../domain/utils/purchase_tax_calculator.dart';
import '../../domain/utils/gst_rate_parse.dart';
import '../../domain/utils/purchase_unit_chip_order.dart';
import '../../domain/utils/purchase_product_custom_fields.dart';
import '../../domain/utils/purchase_cart_line.dart';
import '../../../billing/domain/entities/bill_tax_settings.dart';
import '../../../billing/domain/utils/medical_storage_location.dart';
import '../../../billing/domain/utils/pharmacy_stock_policy.dart';
import 'purchase_settings_page.dart';
import 'invoice_scanner_page.dart';
import '../widgets/drug_schedule_field.dart';
import '../widgets/purchase_company_pick_sheet.dart';
import '../widgets/purchase_unit_pick_sheet.dart';
import '../widgets/quick_add_party_sheet.dart';
import '../../domain/utils/quick_add_party_logic.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:uuid/uuid.dart';
import '../widgets/unit_chain_fields.dart';
import 'package:c_billing/core/ui/app_motion.dart';

class PurchasePage extends StatefulWidget {
  final bool isEmbedded;

  /// When true, primary action builds a [PurchaseCartLine] and pops it —
  /// does not call [InventoryIntegrationService.processPurchase].
  final bool cartLineMode;

  /// Locked supplier for cart sessions (id / fullName / optional gstin).
  final Map<String, dynamic>? lockedSupplier;

  const PurchasePage({
    super.key,
    this.isEmbedded = false,
    this.cartLineMode = false,
    this.lockedSupplier,
  });

  @override
  State<PurchasePage> createState() => _PurchasePageState();
}

class _PurchasePageState extends State<PurchasePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;
  late AppLocalizations _localizations;

  // Real-time local stream subscriptions
  StreamSubscription<List<ProductEntity>>? _productStreamSubscription;
  StreamSubscription<List<SupplierEntity>>? _supplierStreamSubscription;
  StreamSubscription<List<CompanyEntity>>? _companyStreamSubscription;

  Product? _selectedProduct;
  Map<String, dynamic>? _selectedSupplier;
  Map<String, dynamic>? _selectedCompany;
  DateTime? _productionDate;
  DateTime? _expiryDate;
  String? _selectedUnit;
  int? _selectedWarranty;

  /// When buying packs (Strip/Bag/Box), convert qty×unitsPerPack into base stock.
  bool _buyAsPack = false;
  /// Non-pack alternate purchase UOM (e.g. Kg when stock is Meter).
  String? _alternatePurchaseUnit;
  double _alternateFactorToStock = 1;

  /// Buy in one unit, sell in another (1.5 Kg of cable = 100 Meter). These sit
  /// on top of the normal form: [_quantityController] stays the quantity in the
  /// sold unit, and the bill is bought quantity × bought price.
  /// Null = bought in the sold unit, i.e. the normal form.
  String? _boughtUnit;
  final _boughtQtyController = TextEditingController();
  final _boughtPriceController = TextEditingController();
  /// Sold units in one bought unit, from last time or a fixed size.
  double? _boughtFactor;
  /// True once the user typed the quantity to sell; it is then left alone.
  bool _soldQtyTyped = false;
  /// Second sale unit (Feet for cable kept in Meter).
  String? _extraSaleUnit;
  final _extraFactorController = TextEditingController();
  final _extraSalePriceController = TextEditingController();

  /// Purchase-time pack label (Strip / Bag / Box). Null = buy in base unit.
  String? _purchasePackUnit;
  /// Empty until the shopkeeper enters items-in-pack (never auto-fill 10/50).
  final _unitsPerPackController = TextEditingController();

  /// Quantities for a nested master (Bunch → Box → Bottle → ml).
  final _chainForm = UnitChainForm();

  /// Nested pack (Box → Bottle → Ltr/ml). Off = single-level Strip→Tablet behaviour.
  bool _useNestedPack = false;
  String _innerUnit = 'Bottle';
  final _innerUnitsPerPackController = TextEditingController();
  /// '500ml' | '1ltr' | 'custom'
  String _bottleSizeChip = '1ltr';
  final _customBottleSizeController = TextEditingController();
  String _customBottleSizeUnit = 'ml';

  /// Per-unit (tablet) sale price when buying packs — independent of pack sale price.
  final _unitSalesPriceController = TextEditingController();

  /// Purchase cost per pack (Strip/Bag/Box). Synced with [_priceController]
  /// (per base unit). Only [_priceController] is persisted to FIFO.
  final _packPurchasePriceController = TextEditingController();

  /// Prevents recursive updates while linking pack ↔ base purchase cost.
  bool _syncingPurchaseCost = false;

  // Purchase GST / ITC (rates seeded from product; mode resolves product > shop).
  bool _applyGst = false;
  bool _isInterstate = false;
  /// Claim ITC on this purchase (default on = prior behaviour).
  bool _claimItc = true;
  GstMode _purchaseGstMode = GstMode.excludeGst;
  double _purchaseCgstPercent = 0;
  double _purchaseSgstPercent = 0;
  String? _purchaseHsnCode;
  final _cgstPercentController = TextEditingController();
  final _sgstPercentController = TextEditingController();
  final _igstPercentController = TextEditingController();
  /// Avoid recursive CGST↔SGST mirroring while the user types.
  bool _syncingGstRateFields = false;

  /// Buy-as chips — only units the store enabled in Settings.
  /// Selected pack/base unit is ordered first so it is visible without scrolling.
  List<String> get _purchaseUnitChipOptions {
    final units = List<String>.from(
      PurchaseSettingsService.instance.availableUnits,
    );
    // Keep current selection visible when editing older stock / custom units.
    final current = (_buyAsPack ? _purchasePackUnit : _selectedUnit)?.trim();
    if (current != null &&
        current.isNotEmpty &&
        !units.any((u) => u.toLowerCase() == current.toLowerCase())) {
      units.add(current);
    }
    return orderUnitsWithSelectedFirst(units, selected: current);
  }

  /// Stock unit inside a pack — settings units only (never pack containers).
  /// Selected stock unit is ordered first when present.
  List<String> get _baseStockUnitOptions {
    final settings = PurchaseSettingsService.instance;
    final preferred = <String>[];
    final pack = _purchasePackUnit;
    final suggested = PackUnitConversion.suggestedBaseUnitForPack(pack);
    if (suggested != null && settings.isUnitAvailable(suggested)) {
      preferred.add(suggested);
    }
    for (final u in settings.availableUnits) {
      if (!PackUnitConversion.isKnownPackUnit(u) &&
          !preferred.any((p) => p.toLowerCase() == u.toLowerCase())) {
        preferred.add(u);
      }
    }
    final current = _selectedUnit?.trim();
    if (current != null &&
        current.isNotEmpty &&
        !PackUnitConversion.isKnownPackUnit(current) &&
        !preferred.any((u) => u.toLowerCase() == current.toLowerCase())) {
      preferred.insert(0, current);
    }
    if (preferred.isEmpty && suggested != null) preferred.add(suggested);
    if (preferred.isEmpty) preferred.add(settings.defaultUnit);
    return orderUnitsWithSelectedFirst(preferred, selected: current);
  }

  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _salesPriceController = TextEditingController();
  final _notesController = TextEditingController();
  final _productSearchController = TextEditingController();
  final _supplierSearchController = TextEditingController();
  final _productionDateController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _batchNumberController = TextEditingController();
  /// Medical shops: compartment / rack where the medicine is stored.
  final _storageLocationController = TextEditingController();

  /// Medical shops also choose the drug schedule of the medicine.
  bool _isPharmacy = false;

  /// Chosen here for one product; null while nothing was changed.
  ({String productId, String? schedule})? _drugScheduleChoice;

  bool _isLoading = false;
  List<Product> _products = [];
  List<Product> _filteredProducts = [];
  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _filteredSuppliers = [];
  List<Map<String, dynamic>> _companies = [];

  // Scroll tracking for bottom button
  final ScrollController _scrollController = ScrollController();
  bool _hasScrolledToBottom = false;

  /// Optional dates / company / warranty / notes — collapsed by default so
  /// shopkeepers can record a purchase in a few taps.
  bool _moreDetailsExpanded = false;

  /// Product custom fields (Brand / Color / Serial…) editable on Add Purchase.
  final Map<String, TextEditingController> _customTextControllers = {};
  final Map<String, dynamic> _customFieldValues = {};

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );

    // Listen for language changes
    LanguageService.instance.addListener(_onLanguageChanged);

    // Listen for purchase settings changes
    PurchaseSettingsService.instance.addListener(_onPurchaseSettingsChanged);

    final locked = widget.lockedSupplier;
    if (locked != null &&
        (locked['id']?.toString().trim().isNotEmpty ?? false)) {
      _selectedSupplier = Map<String, dynamic>.from(locked);
    }

    // Initialize selected unit with default
    _selectedUnit = PurchaseSettingsService.instance.defaultUnit;

    // Initialize selected warranty with default
    _selectedWarranty = PurchaseSettingsService.instance.defaultWarranty;

    // Seed purchase GST mode from synced shop default
    _purchaseGstMode = GstModeResolver.resolvePurchaseMode(
      productInclusive: null,
      shopDefaultInclusive:
          GstSettingsService.instance.defaultPurchaseTaxInclusive,
    );
    GstSettingsService.instance.init().then((_) {
      if (!mounted) return;
      if (_selectedProduct == null) {
        setState(() {
          _purchaseGstMode = GstModeResolver.resolvePurchaseMode(
            productInclusive: null,
            shopDefaultInclusive:
                GstSettingsService.instance.defaultPurchaseTaxInclusive,
          );
        });
      }
    });

    // Initialize animations
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeIn));
    Future.delayed(
      const Duration(milliseconds: 150),
      () => _animController.forward(),
    );

    // Setup real-time local streams for instant UI updates
    _setupProductStream();
    _setupSupplierStream();
    _setupCompanyStream();

    // Setup scroll listener to track when user scrolls to bottom
    _scrollController.addListener(_onScroll);

    _loadPharmacyFlag();
  }

  Future<void> _loadPharmacyFlag() async {
    try {
      // Touch shop details so tenant prefs are warm; compartment is for all shops.
      final shop = await ShopRepository().getShopDetails();
      if (!mounted) return;
      setState(() => _isPharmacy = shop.isPharmacy);
      // Re-seed if the user already picked a product before shop load finished.
      if (_selectedProduct != null) {
        setState(() => _seedStorageLocationFromProduct(_selectedProduct));
      }
    } catch (_) {
      // Purchase still works without shop details.
    }
  }

  void _seedStorageLocationFromProduct(Product? product) {
    _storageLocationController.text = MedicalStorageLocation.seedForPurchase(
      productStorageLocation: product?.storageLocation,
    );
  }

  String? _drugScheduleOf(Product product) {
    final choice = _drugScheduleChoice;
    return choice != null && choice.productId == product.id
        ? choice.schedule
        : product.drugSchedule;
  }

  /// The schedule belongs to the medicine, not to this purchase, so it is
  /// saved on the product, and only when it was changed here.
  Future<void> _saveDrugSchedule(Product product) async {
    final choice = _drugScheduleChoice;
    if (!_isPharmacy || choice == null || choice.productId != product.id) {
      return;
    }
    final schedule = choice.schedule;
    try {
      final controller = ProductOfflineController.instance;
      final localId = parseLocalProductId(product.id);
      final saved = localId != null
          ? await controller.getProductById(localId)
          : await controller.getProductByServerId(product.id);
      if (saved == null ||
          PharmacyStockPolicy.normalizeSchedule(saved.drugSchedule) ==
              schedule) {
        return;
      }
      await controller.updateProduct(
        id: saved.id,
        drugSchedule: schedule,
        updateDrugSchedule: true,
      );
    } catch (e) {
      debugPrint('[Purchase] Drug schedule not saved: $e');
    }
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.offset;
      // Consider "scrolled to bottom" when within 50 pixels of the end
      final isAtBottom = currentScroll >= maxScroll - 50;
      if (isAtBottom != _hasScrolledToBottom) {
        setState(() {
          _hasScrolledToBottom = isAtBottom;
        });
      }
    }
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

  void _onPurchaseSettingsChanged() {
    if (mounted) {
      setState(() {
        // Always update to the new default unit when settings change This ensures immediate effect when user changes default unit in settings
        _selectedUnit = PurchaseSettingsService.instance.defaultUnit;

        if (PurchaseSettingsService.instance.differentSaleUnit) {
          final product = _selectedProduct;
          final own = product?.unit?.trim() ?? '';
          if (own.isNotEmpty) _selectedUnit = own;
          // Just switched on: the saved purchase unit moves to its own box.
          if (product != null && _alternatePurchaseUnit != null) {
            _applyProductPackDefaults(product);
            _fillPricesForSelectedProduct(product);
            _loadSavedSplitUnits(product);
          }
        } else {
          _clearSplitUnits();
        }

        // Always update to the new default warranty when settings change
        _selectedWarranty = PurchaseSettingsService.instance.defaultWarranty;

        // Drop stale lot text when batch entry is turned off in settings.
        if (!PurchaseSettingsService.instance.showBatchNumber) {
          _batchNumberController.clear();
        }
      });
    }
  }

  // Setup real-time product stream from the local database
  void _setupProductStream() {
    _productStreamSubscription = ProductOfflineController.instance
        .watchAllProducts()
        .listen((entities) {
          if (!mounted) return;
          final products = entities
              .map((entity) => Product.fromProductEntity(entity))
              .toList();
          setState(() {
            _products = products;
            _filteredProducts = products;
          });
          debugPrint('[Purchase] Product stream: ${products.length} products');
        }, onError: (e) => debugPrint('[ERROR] Product stream error: $e'));
  }

  // Setup real-time supplier stream from the local database
  void _setupSupplierStream() {
    _supplierStreamSubscription = SupplierOfflineController.instance
        .watchAllSuppliers()
        .listen((entities) {
          if (!mounted) return;
          final suppliers = entities
              .map(
                (entity) => supplierPickerMap(
                  id: purchaseSupplierPickerId(
                    serverId: entity.serverId,
                    localId: entity.id,
                  ),
                  firstName: entity.firstName,
                  lastName: entity.lastName,
                  gstNumber: entity.gstNumber,
                ),
              )
              .toList();
          setState(() {
            _suppliers = suppliers;
            _filteredSuppliers = suppliers;
          });
          debugPrint(
            '[Purchase] Supplier stream: ${suppliers.length} suppliers',
          );
        }, onError: (e) => debugPrint('[ERROR] Supplier stream error: $e'));
  }

  // Setup real-time company stream from the local database
  void _setupCompanyStream() {
    _companyStreamSubscription = CompanyOfflineController.instance
        .watchAllCompanies()
        .listen((entities) {
          if (!mounted) return;
          final companies = entities
              .map(
                (entity) => <String, dynamic>{
                  'id': entity.serverId ?? entity.id.toString(),
                  'companyName': entity.companyName,
                },
              )
              .toList();
          setState(() {
            _companies = companies;
          });
          debugPrint(
            '[Purchase] Company stream: ${companies.length} companies',
          );
        }, onError: (e) => debugPrint('[ERROR] Company stream error: $e'));
  }

  Future<void> _addNewProduct() async {
    final nameController = TextEditingController();
    // Purchase / sales price and GST are entered on the purchase form itself
    // (and stamped onto the product by processPurchase) — not during add.
    Map<String, dynamic>? sheetSelectedCompany;
    Map<String, dynamic>? sheetSelectedSupplier;
    String? drugSchedule;

    // Custom fields controllers and values
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final Map<String, TextEditingController> customTextControllers = {};
    final Map<String, dynamic> customFieldValues = {};

    // Initialize controllers for custom fields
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

    showAppFormSheet(
      context: context,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (sheetContext, controller) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final cardBg = AppColors.isDark(sheetContext)
              ? AppColors.card(sheetContext)
              : AppTheme.white;

          return AppFormSheetScaffold(
            scrollController: controller,
            icon: Icons.inventory_2_rounded,
            title: _localizations.addNewProduct,
            subtitle: _localizations.createNewProductRecord,
            onClose: () => Navigator.pop(sheetContext),
            footer: AppFormSheetFooter(
              cancelLabel: _localizations.cancel,
              onCancel: () => Navigator.pop(sheetContext),
              primaryLabel: _localizations.addProduct,
              primaryIcon: Icons.add_rounded,
              onPrimary: nameController.text.trim().isEmpty
                  ? null
                  : () => _saveNewProduct(
                      sheetContext,
                      nameController,
                      sheetSelectedCompany,
                      _supplierLocked
                          ? _selectedSupplier
                          : sheetSelectedSupplier,
                      customColumns,
                      customTextControllers,
                      customFieldValues,
                      drugSchedule,
                    ),
            ),
            body: Column(
              children: [
                AppFormSectionCard(
                  background: cardBg,
                  title: 'BASIC DETAILS',
                  children: [
                    _buildAddProductTextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      label: _localizations.productName,
                      hint: _localizations.enterProductName,
                      icon: Icons.inventory_2_outlined,
                      isRequired: true,
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _localizations.productPricesGstSetOnPurchaseHint,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.mutedText(sheetContext),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildAddProductPickerRow(
                      label: _localizations.company,
                      value: sheetSelectedCompany?['companyName']?.toString(),
                      placeholder: _localizations.selectCompany,
                      icon: Icons.apartment_outlined,
                      onSelect: () async {
                        final company = await _showInlineCompanyPicker(
                          sheetContext,
                        );
                        if (company != null) {
                          setSheetState(
                            () => sheetSelectedCompany = company,
                          );
                        }
                      },
                      onAdd: () async {
                        final added =
                            await QuickAddPartySheet.company(sheetContext);
                        if (added != null) {
                          setSheetState(
                            () => sheetSelectedCompany = added.pickerItem,
                          );
                        }
                      },
                    ),
                    // Cart session already locked a supplier — do not show picker.
                    if (!_supplierLocked) ...[
                      const SizedBox(height: 14),
                      _buildAddProductPickerRow(
                        label: _localizations.supplier,
                        value: sheetSelectedSupplier?['fullName']?.toString(),
                        placeholder: _localizations.selectSupplier,
                        icon: Icons.person_outline_rounded,
                        onSelect: () async {
                          final supplier = await _showInlineSupplierPicker(
                            sheetContext,
                          );
                          if (supplier != null) {
                            setSheetState(
                              () => sheetSelectedSupplier = supplier,
                            );
                          }
                        },
                        onAdd: () async {
                          final added = await _quickAddAndSelectSupplier(
                            sheetContext,
                          );
                          if (added != null) {
                            setSheetState(
                              () => sheetSelectedSupplier = added,
                            );
                          }
                        },
                      ),
                    ],
                    if (_isPharmacy) ...[
                      const SizedBox(height: 14),
                      DrugScheduleField(
                        value: drugSchedule,
                        localizations: _localizations,
                        onChanged: (value) =>
                            setSheetState(() => drugSchedule = value),
                      ),
                    ],
                    // Custom fields sit as normal inputs — no "CUSTOM FIELDS" label.
                    for (final column in customColumns) ...[
                      const SizedBox(height: 14),
                      _buildCustomFieldWidgetForPurchase(
                        column,
                        customTextControllers[column.id],
                        customFieldValues,
                        setSheetState,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAddProductTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool isRequired = false,
    TextInputType keyboardType = TextInputType.text,
    int? maxLength,
    Function(String)? onChanged,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: AppTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText(context),
                fontFamily: 'Poppins',
              ),
            ),
            if (isRequired)
              const Text(' *', style: TextStyle(color: AppTheme.red)),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          textCapitalization: textCapitalization,
          inputFormatters: AppTextCase.formatters(textCapitalization),
          keyboardType: keyboardType,
          maxLength: maxLength,
          onChanged: onChanged,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w500,
            color: AppColors.primaryText(context),
          ),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            hintStyle: AppTextStyle(
              color: AppColors.mutedText(context),
              fontFamily: 'Poppins',
            ),
            prefixIcon: Icon(icon, color: AppColors.actionBright(context), size: 20),
            filled: true,
            fillColor: AppColors.inputFill(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.action(context),
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAddProductPickerRow({
    required String label,
    required String? value,
    required String placeholder,
    required IconData icon,
    required VoidCallback onSelect,
    required VoidCallback onAdd,
  }) {
    final hasValue = value != null && value.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Material(
                color: AppColors.inputFill(context),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: onSelect,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, size: 18, color: AppColors.actionBright(context)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            hasValue ? value : placeholder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: hasValue
                                  ? AppColors.primaryText(context)
                                  : AppColors.mutedText(context),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.expand_more_rounded,
                          color: AppColors.mutedText(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: AppColors.isDark(context)
                  ? AppColors.card(context)
                  : const Color(0xFFE8F6EE),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 48,
                  height: 48,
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
          ],
        ),
      ],
    );
  }

  // Save new product from bottom sheet
  Future<void> _saveNewProduct(
    BuildContext sheetContext,
    TextEditingController nameController,
    Map<String, dynamic>? selectedCompany,
    Map<String, dynamic>? selectedSupplier,
    List<CustomColumn> customColumns,
    Map<String, TextEditingController> customTextControllers,
    Map<String, dynamic> customFieldValues,
    String? drugSchedule,
  ) async {
    try {
      final textValues = <String, String>{
        for (final e in customTextControllers.entries) e.key: e.value.text,
      };
      final customFieldsJson = PurchaseProductCustomFields.encodeJsonOrNull(
        PurchaseProductCustomFields.collect(
          columns: customColumns,
          textValues: textValues,
          fieldValues: customFieldValues,
        ),
      );

      // Use offline controller for consistent offline-first behavior
      final productOfflineController = ProductOfflineController.instance;

      // Zero prices/GST: purchase form + processPurchase stamp the master.
      final newProduct = await productOfflineController.addProduct(
        name: nameController.text.trim(),
        companyName: selectedCompany?['companyName'] ?? '',
        category: '', // No category required
        purchasePrice: 0.0,
        salesPrice: 0.0,
        currentStock: 0,
        defaultSupplierId: selectedSupplier?['id'],
        defaultSupplierName: selectedSupplier?['fullName'],
        cgstPercent: 0.0,
        sgstPercent: 0.0,
        hsnCode: null,
        drugSchedule: drugSchedule,
        customFieldsJson: customFieldsJson,
      );

      // Notify other screens about the product change
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.product,
      );

      // Trigger background sync if online
      ProductSyncService.instance.syncNow();

      if (mounted) {
        if (sheetContext.mounted) {
          Navigator.pop(sheetContext);
        }
        // Select exactly the product that was just created (not "the last
        // one in the list": the stream order / timing is not guaranteed).
        final created = Product.fromProductEntity(newProduct);
        setState(() {
          _selectNewlyAddedProduct(
            created,
            company: selectedCompany,
            supplier: selectedSupplier,
          );
        });
        if (mounted) {
          GlassyToast.show(context, '#${newProduct.indexNo}');
        }
      }
    } catch (e) {
      if (mounted && sheetContext.mounted) {
        GlassyToast.show(
          sheetContext,
          '${_localizations.error}: $e',
          isError: true,
        );
      }
    }
  }

  // Build a custom field widget based on column type (for purchase page)
  Widget _buildCustomFieldWidgetForPurchase(
    CustomColumn column,
    TextEditingController? textController,
    Map<String, dynamic> fieldValues,
    StateSetter setDialogState,
  ) {
    final primaryColor = AppColors.action(context);

    switch (column.type) {
      case CustomColumnType.text:
        return TextField(
          controller: textController,
          decoration: InputDecoration(
            labelText: column.name + (column.isRequired ? ' *' : ''),
            hintText:
                column.placeholder ?? 'Enter ${column.name.toLowerCase()}',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            prefixIcon: const Icon(Icons.text_fields_rounded, size: 20),
          ),
        );

      case CustomColumnType.number:
        return TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: column.name + (column.isRequired ? ' *' : ''),
            hintText:
                column.placeholder ?? 'Enter ${column.name.toLowerCase()}',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            prefixIcon: const Icon(Icons.numbers_rounded, size: 20),
          ),
        );

      case CustomColumnType.decimal:
        return TextField(
          controller: textController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: column.name + (column.isRequired ? ' *' : ''),
            hintText:
                column.placeholder ?? 'Enter ${column.name.toLowerCase()}',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: primaryColor, width: 2),
            ),
            prefixIcon: const Icon(Icons.percent_rounded, size: 20),
          ),
        );

      case CustomColumnType.date:
        final currentValue = fieldValues[column.id] as String?;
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
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: ColorScheme.light(primary: primaryColor),
                  ),
                  child: child!,
                );
              },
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
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            decoration: BoxDecoration(
              border: Border.all(
                color: currentValue != null ? primaryColor : AppTheme.grey400,
                width: currentValue != null ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  color: currentValue != null ? AppColors.actionBright(context) : AppColors.mutedText(context),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    currentValue ??
                        column.placeholder ??
                        'Select ${column.name.toLowerCase()}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: currentValue != null
                          ? AppColors.primaryText(context)
                          : AppColors.mutedText(context),
                      fontSize: 14,
                    ),
                  ),
                ),
                Text(
                  column.name + (column.isRequired ? ' *' : ''),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );

      case CustomColumnType.dropdown:
        final currentValue = fieldValues[column.id] as String?;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: currentValue != null && currentValue.isNotEmpty
                  ? primaryColor
                  : AppTheme.grey400,
              width: currentValue != null && currentValue.isNotEmpty ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentValue,
              hint: Text(
                column.placeholder ?? 'Select ${column.name.toLowerCase()}',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                  fontSize: 14,
                ),
              ),
              isExpanded: true,
              icon: Icon(Icons.arrow_drop_down, color: AppColors.mutedText(context)),
              items: (column.dropdownOptions ?? []).map((option) {
                return DropdownMenuItem<String>(
                  value: option,
                  child: Text(
                    option,
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                setDialogState(() {
                  fieldValues[column.id] = value;
                });
              },
            ),
          ),
        );

      case CustomColumnType.boolean:
        final currentValue = fieldValues[column.id] as bool? ?? false;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(
              color: currentValue ? primaryColor : AppTheme.grey400,
              width: currentValue ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.toggle_on_rounded,
                color: currentValue ? AppColors.actionBright(context) : AppColors.mutedText(context),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  column.name + (column.isRequired ? ' *' : ''),
                  style: const AppTextStyle(fontFamily: 'Poppins', fontSize: 14),
                ),
              ),
              Switch(
                value: currentValue,
                onChanged: (value) {
                  setDialogState(() {
                    fieldValues[column.id] = value;
                  });
                },
              ),
            ],
          ),
        );
    }
  }

  // Company picker drawer (AppFormSheet) — used from quick-add + form field.
  Future<Map<String, dynamic>?> _showInlineCompanyPicker(
    BuildContext parentContext,
  ) {
    return PurchaseCompanyPickSheet.show(
      parentContext,
      companies: _companies,
      selectedId: _selectedCompany?['id']?.toString(),
    );
  }

  // Inline supplier picker for use inside dialogs
  Future<Map<String, dynamic>?> _showInlineSupplierPicker(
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
                      hintText: _localizations.searchBySupplier,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      isDense: true,
                    ),
                    onChanged: (q) {
                      setPickerState(() {
                        filtered = _suppliers
                            .where(
                              (s) => (s['fullName'] as String? ?? '')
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
                                color: AppColors.mutedText(context),
                                fontFamily: 'Poppins',
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final supplier = filtered[index];
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.person,
                                  color: AppColors.accent(context),
                                  size: 20,
                                ),
                                title: Text(
                                  supplier['fullName'] ?? '',
                                  style: const AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                  ),
                                ),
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

  void _filterProducts(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredProducts = _products;
      } else {
        _filteredProducts = _products
            .where(
              (product) =>
                  product.name.toLowerCase().contains(query.toLowerCase()) ||
                  product.companyName.toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  product.category.toLowerCase().contains(query.toLowerCase()),
            )
            .toList();
      }
    });
  }

  void _filterSuppliers(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredSuppliers = _suppliers;
      } else {
        _filteredSuppliers = _suppliers
            .where(
              (supplier) =>
                  supplier['fullName'].toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  supplier['firstName'].toLowerCase().contains(
                    query.toLowerCase(),
                  ) ||
                  supplier['lastName'].toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList();
      }
    });
  }

  void _showProductSelectionBottomSheet() {
    _productSearchController.clear();
    _filteredProducts = _products;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, controller) => StatefulBuilder(
          builder: (context, setModalState) => Column(
            children: [
              AppFormSheetHeader(
                icon: Icons.inventory_2_rounded,
                title: _localizations.selectProduct,
                subtitle: '${_products.length} products available',
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 16),
              // Search bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextField(
                    controller: _productSearchController,
                    decoration: InputDecoration(
                      hintText: _localizations.searchByProduct,
                      hintStyle: AppTextStyle(
                        color: AppColors.mutedText(context),
                        fontFamily: 'Poppins',
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppTheme.grey400,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    onChanged: (query) {
                      _filterProducts(query);
                      setModalState(() {});
                    },
                  ),
                ),
              ),
              SizedBox(height: 16),
              // Divider
              Container(height: 1, color: AppColors.border(context)),
              // Product list
              Expanded(
                child: _filteredProducts.isEmpty
                    ? ListView(
                        controller: controller,
                        children: [
                          const SizedBox(height: 64),
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 64,
                                  color: AppTheme.grey300,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _productSearchController.text.isEmpty
                                      ? _localizations.noProductsAvailable
                                      : _localizations.noProductsFound,
                                  style: AppTextStyle(
                                    color: AppColors.mutedText(context),
                                    fontSize: 15,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount: _filteredProducts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final product = _filteredProducts[index];
                          final isSelected = _selectedProduct?.id == product.id;
                          return Material(
                            color: AppTheme.transparent,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedProduct = product;
                                  _applyProductPackDefaults(product);
                                  _fillPricesForSelectedProduct(product);
                                  _loadSavedSplitUnits(product);
                                  _seedPurchaseGstFromProduct(product);
                                  _seedCustomFieldsFromProduct(product);
                                  _seedStorageLocationFromProduct(product);

                                  // Auto-populate company from product
                                  if (product.companyName.isNotEmpty) {
                                    final matchingCompany = _companies
                                        .firstWhere(
                                          (c) =>
                                              (c['companyName'] as String?)
                                                  ?.toLowerCase() ==
                                              product.companyName.toLowerCase(),
                                          orElse: () => <String, dynamic>{},
                                        );
                                    if (matchingCompany.isNotEmpty) {
                                      _selectedCompany = matchingCompany;
                                    }
                                  }

                                  // Auto-populate supplier from product's default
                                  // supplier — never override a locked cart supplier.
                                  if (!_supplierLocked &&
                                      product.defaultSupplierId != null &&
                                      product.defaultSupplierId!.isNotEmpty) {
                                    final matchingSupplier = _suppliers
                                        .firstWhere(
                                          (s) =>
                                              s['id'] ==
                                              product.defaultSupplierId,
                                          orElse: () => <String, dynamic>{},
                                        );
                                    if (matchingSupplier.isNotEmpty) {
                                      _selectedSupplier = matchingSupplier;
                                    }
                                  }
                                });
                                Navigator.pop(context);
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.action(
                                          context,
                                        ).withValues(alpha: 0.08)
                                      : AppColors.scaffold(context),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.action(context)
                                        : AppColors.border(context),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppColors.action(
                                          context,
                                        ).withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        Icons.inventory_2_rounded,
                                        color: AppColors.accent(context),
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            product.name,
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              if (product
                                                  .companyName
                                                  .isNotEmpty)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.blue
                                                        .withValues(alpha: 0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    product.companyName,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: AppTheme.blue,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              if (product
                                                  .companyName
                                                  .isNotEmpty)
                                                const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      product.currentStock > 0
                                                      ? AppTheme.green
                                                            .withValues(
                                                              alpha: 0.1,
                                                            )
                                                      : AppTheme.red.withValues(
                                                          alpha: 0.1,
                                                        ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '${_localizations.stock}: ${product.currentStock}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        product.currentStock > 0
                                                        ? AppTheme.green700
                                                        : AppTheme.red700,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          MoneyFormat.rupee(product.purchasePrice),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.accent(context),
                                            fontSize: 16,
                                          ),
                                        ),
                                        Text(
                                          _localizations.perUnit,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.mutedText(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isSelected) ...[
                                      SizedBox(width: 8),
                                      Icon(
                                        Icons.check_circle,
                                        color: AppColors.accent(context),
                                        size: 22,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSupplierSelectionBottomSheet() {
    _supplierSearchController.clear();
    _filteredSuppliers = _suppliers;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, controller) => StatefulBuilder(
          builder: (context, setModalState) => Column(
            children: [
              const GlassSheetHandle(),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.headerDarkStart,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.person_rounded,
                        color: AppTheme.white,
                        size: 22,
                      ),
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _localizations.selectSupplier,
                            style: AppTextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                              color: AppColors.accent(context),
                            ),
                          ),
                          Text(
                            '${_suppliers.length} suppliers available',
                            style: AppTextStyle(
                              fontSize: 13,
                              color: AppColors.mutedText(context),
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Container(
                        padding: EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.chipFill(context),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          size: 20,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Search bar
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextField(
                    controller: _supplierSearchController,
                    decoration: InputDecoration(
                      hintText: _localizations.searchBySupplier,
                      hintStyle: AppTextStyle(
                        color: AppColors.mutedText(context),
                        fontFamily: 'Poppins',
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppTheme.grey400,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    onChanged: (query) {
                      _filterSuppliers(query);
                      setModalState(() {});
                    },
                  ),
                ),
              ),
              SizedBox(height: 16),
              // Divider
              Container(height: 1, color: AppColors.border(context)),
              // Supplier list
              Expanded(
                child: _filteredSuppliers.isEmpty
                    ? ListView(
                        controller: controller,
                        children: [
                          const SizedBox(height: 64),
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.person_off_outlined,
                                  size: 64,
                                  color: AppTheme.grey300,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _supplierSearchController.text.isEmpty
                                      ? _localizations.noSuppliersAvailable
                                      : _localizations.noSuppliersFound,
                                  style: AppTextStyle(
                                    color: AppColors.mutedText(context),
                                    fontSize: 15,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        itemCount: _filteredSuppliers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final supplier = _filteredSuppliers[index];
                          final isSelected =
                              _selectedSupplier?['id'] == supplier['id'];
                          return Material(
                            color: AppTheme.transparent,
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedSupplier = supplier;
                                });
                                Navigator.pop(context);
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.action(
                                          context,
                                        ).withValues(alpha: 0.08)
                                      : AppColors.scaffold(context),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.action(context)
                                        : AppColors.border(context),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppColors.action(
                                          context,
                                        ).withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: Text(
                                          (supplier['fullName'] as String)
                                                  .isNotEmpty
                                              ? (supplier['fullName'] as String)
                                                    .substring(0, 1)
                                                    .toUpperCase()
                                              : 'S',
                                          style: TextStyle(
                                            color: AppColors.actionBright(context),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        supplier['fullName'],
                                        style: const AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle,
                                        color: AppColors.actionBright(context),
                                        size: 22,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCompanySelectionBottomSheet() async {
    final company = await PurchaseCompanyPickSheet.show(
      context,
      companies: _companies,
      selectedId: _selectedCompany?['id']?.toString(),
    );
    if (company != null && mounted) {
      setState(() => _selectedCompany = company);
    }
  }

  void _calculateTotal() {
    // Total is calculated and displayed in the UI
    setState(() {});
  }

  /// Whole units inside one pack (50 Kg/Bag, 10 Tablet/Strip).
  /// Nested: bottles × base per bottle → effective base per outer pack.
  int _parseUnitsPerPack() {
    if (_chainForm.isActive) return _chainForm.fields?.unitsPerPack ?? 1;
    if (_useNestedPack) {
      final nested = _nestedPackFactors();
      if (nested != null) {
        return PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: nested.innerCount,
          baseQtyPerInner: nested.basePerInner,
        );
      }
    }
    final raw = _unitsPerPackController.text.trim();
    final asDouble = double.tryParse(raw);
    if (asDouble != null && asDouble >= 1) {
      return asDouble.round().clamp(1, 999999);
    }
    return int.tryParse(raw) ?? 1;
  }

  /// Parsed nested factors when toggle is on and fields are valid.
  ({int innerCount, double basePerInner, String sizeLabel})? _nestedPackFactors() {
    if (!_useNestedPack) return null;
    final count = int.tryParse(_innerUnitsPerPackController.text.trim()) ?? 0;
    if (count < 1) return null;
    final size = _resolvedBottleSize();
    if (size == null || size.value <= 0) return null;
    final basePerInner = PackUnitConversion.baseQtyPerInnerFromSize(
      sizeValue: size.value,
      sizeUnit: size.unit,
      stockUnit: _selectedUnit,
    );
    if (basePerInner <= 0) return null;
    return (
      innerCount: count,
      basePerInner: basePerInner,
      sizeLabel: size.label,
    );
  }

  ({double value, String unit, String label})? _resolvedBottleSize() {
    switch (_bottleSizeChip) {
      case '500ml':
        return (value: 500, unit: 'ml', label: '500 ml');
      case '1ltr':
        return (value: 1, unit: 'Ltr', label: '1 Ltr');
      case 'custom':
        final v = double.tryParse(_customBottleSizeController.text.trim());
        if (v == null || v <= 0) return null;
        final unit = _customBottleSizeUnit;
        final q = v == v.roundToDouble() ? v.toInt().toString() : '$v';
        return (value: v, unit: unit, label: '$q $unit');
      default:
        return null;
    }
  }

  List<UnitChainStep>? _savedChain(Product? product, String? packUnit) {
    if (product == null ||
        !PurchaseSettingsService.unitNamesMatch(
          product.packUnit ?? '',
          packUnit ?? '',
        )) {
      return null;
    }
    return UnitChain.fromProduct(
      stockUnit: product.unit,
      packUnit: product.packUnit,
      unitsPerPack: product.unitsPerPack,
      innerUnit: product.innerUnit,
      innerUnitsPerPack: product.innerUnitsPerPack,
      baseQtyPerInner: product.baseQtyPerInner,
      uomConversionsJson: product.uomConversionsJson,
      catalogChildren: UnitCatalogService.instance.childrenOf(packUnit),
    );
  }

  /// Stock already counted in one unit must never be re-read in another.
  bool _chainFitsStock(Product? product, List<UnitChainStep> chain) {
    final stockUnit = product?.unit?.trim() ?? '';
    return product == null ||
        product.currentStock <= 0 ||
        stockUnit.isEmpty ||
        PurchaseSettingsService.unitNamesMatch(stockUnit, chain.last.unit);
  }

  void _useChain(List<UnitChainStep> chain) {
    _clearNestedPackFields();
    _unitsPerPackController.clear();
    _chainForm.load(chain);
    _selectedUnit = chain.last.unit;
  }

  void _clearNestedPackFields() {
    _chainForm.clear();
    _useNestedPack = false;
    _innerUnit = 'Bottle';
    _innerUnitsPerPackController.clear();
    _bottleSizeChip = '1ltr';
    _customBottleSizeController.clear();
    _customBottleSizeUnit = 'ml';
  }

  void _applyNestedFromProduct(Product product) {
    if (product.hasNestedPack) {
      _useNestedPack = true;
      _innerUnit = product.innerUnit!.trim();
      _innerUnitsPerPackController.text = '${product.innerUnitsPerPack}';
      final qty = product.baseQtyPerInner!;
      final stock = (product.unit ?? _selectedUnit ?? '').trim().toLowerCase();
      // Prefer chips when stock is volume.
      if ((stock == 'ltr' || stock == 'l') && (qty - 1).abs() < 1e-9) {
        _bottleSizeChip = '1ltr';
      } else if ((stock == 'ltr' || stock == 'l') && (qty - 0.5).abs() < 1e-9) {
        _bottleSizeChip = '500ml';
      } else if (stock == 'ml' && (qty - 500).abs() < 1e-9) {
        _bottleSizeChip = '500ml';
      } else if (stock == 'ml' && (qty - 1000).abs() < 1e-9) {
        _bottleSizeChip = '1ltr';
      } else {
        _bottleSizeChip = 'custom';
        _customBottleSizeController.text =
            qty == qty.roundToDouble() ? qty.toInt().toString() : '$qty';
        _customBottleSizeUnit =
            (stock == 'ml' || stock == 'ltr') ? (stock == 'ml' ? 'ml' : 'Ltr') : 'Ltr';
      }
    } else {
      _clearNestedPackFields();
    }
  }

  void _disposeCustomFieldEditors() {
    for (final c in _customTextControllers.values) {
      c.dispose();
    }
    _customTextControllers.clear();
    _customFieldValues.clear();
  }

  /// Rebuild custom-field editors from the selected product's stored JSON.
  void _seedCustomFieldsFromProduct(Product? product) {
    _disposeCustomFieldEditors();
    if (product == null) return;
    final existing =
        PurchaseProductCustomFields.parseJson(product.customFieldsJson);
    _seedCustomFields(existing);
  }

  /// Settings can add a field, or switch one on, while this form is open. Only
  /// the missing editors are filled; typed values stay.
  Future<void> _openPurchaseSettings() async {
    await showAppPage(context, const PurchaseSettingsPage());
    if (!mounted) return;
    setState(() {
      final product = _selectedProduct;
      if (product == null) return;
      _seedCustomFields(
        PurchaseProductCustomFields.parseJson(product.customFieldsJson),
      );
    });
  }

  void _seedCustomFields(Map<String, dynamic> existing) {
    for (final column in ProductSettingsService.instance.activeCustomColumns) {
      if (_customTextControllers.containsKey(column.id) ||
          _customFieldValues.containsKey(column.id)) {
        continue;
      }
      if (column.type == CustomColumnType.text ||
          column.type == CustomColumnType.number ||
          column.type == CustomColumnType.decimal) {
        _customTextControllers[column.id] = TextEditingController(
          text: PurchaseProductCustomFields.textSeed(
            column: column,
            existing: existing,
          ),
        );
      } else {
        _customFieldValues[column.id] = PurchaseProductCustomFields.fieldSeed(
          column: column,
          existing: existing,
        );
      }
    }
  }

  /// Auto-selects a product that was just created from this screen, applying
  /// the same defaults as picking it from the product list (pack defaults,
  /// prices, GST, company, supplier). Call inside setState.
  void _selectNewlyAddedProduct(
    Product product, {
    Map<String, dynamic>? company,
    Map<String, dynamic>? supplier,
  }) {
    // The local-db stream may not have delivered the new row yet; make sure
    // the list (and the picker) already contains it.
    if (!_products.any((p) => p.id == product.id)) {
      _products = [product, ..._products];
      _filteredProducts = _products;
    }

    _selectedProduct = product;
    _applyProductPackDefaults(product);
    _fillPricesForSelectedProduct(product);
    _loadSavedSplitUnits(product);
    _seedPurchaseGstFromProduct(product);
    _seedCustomFieldsFromProduct(product);
    _seedStorageLocationFromProduct(product);

    // Company: the one chosen while creating, else match by name.
    if (company != null && company.isNotEmpty) {
      _selectedCompany = company;
    } else if (product.companyName.isNotEmpty) {
      final match = _companies.firstWhere(
        (c) =>
            (c['companyName'] as String?)?.toLowerCase() ==
            product.companyName.toLowerCase(),
        orElse: () => <String, dynamic>{},
      );
      if (match.isNotEmpty) _selectedCompany = match;
    }

    // Supplier: locked cart supplier wins; else chosen-on-create; else default.
    if (_supplierLocked) {
      if (_selectedSupplier == null && widget.lockedSupplier != null) {
        _selectedSupplier = Map<String, dynamic>.from(widget.lockedSupplier!);
      } else if (supplier != null && supplier.isNotEmpty) {
        _selectedSupplier = supplier;
      }
    } else if (supplier != null && supplier.isNotEmpty) {
      _selectedSupplier = supplier;
    } else if (product.defaultSupplierId != null &&
        product.defaultSupplierId!.isNotEmpty) {
      final match = _suppliers.firstWhere(
        (s) => s['id'] == product.defaultSupplierId,
        orElse: () => <String, dynamic>{},
      );
      if (match.isNotEmpty) _selectedSupplier = match;
    }
  }

  void _seedPurchaseGstFromProduct(Product product) {
    final hasProductRates =
        product.cgstPercent > 0 || product.sgstPercent > 0;
    final autoApply = GstSettingsService.instance.autoApplyGst;
    if (hasProductRates) {
      _purchaseCgstPercent = product.cgstPercent;
      _purchaseSgstPercent = product.sgstPercent;
      _purchaseHsnCode = product.hsnCode;
      _applyGst = true;
    } else if (autoApply) {
      _purchaseCgstPercent = GstSettingsService.instance.defaultCgstPercent;
      _purchaseSgstPercent = GstSettingsService.instance.defaultSgstPercent;
      _purchaseHsnCode = product.hsnCode;
      _applyGst = true;
    } else {
      _purchaseCgstPercent = product.cgstPercent;
      _purchaseSgstPercent = product.sgstPercent;
      _purchaseHsnCode = product.hsnCode;
      _applyGst = false;
    }
    _purchaseGstMode = _buyAsPack
        ? PackPurchasePricing.defaultGstModeForPackBuy()
        : GstModeResolver.resolvePurchaseMode(
            productInclusive: product.purchaseTaxInclusive,
            shopDefaultInclusive:
                GstSettingsService.instance.defaultPurchaseTaxInclusive,
          );
    // Keep interstate as user preference across product picks unless rates are zero.
    if (!_applyGst) _isInterstate = false;
    _syncPurchaseGstRateControllers();
  }

  void _syncPurchaseGstRateControllers() {
    _syncingGstRateFields = true;
    final cgstText = formatGstPercent(_purchaseCgstPercent);
    final sgstText = formatGstPercent(_purchaseSgstPercent);
    final igstText = formatGstPercent(
      _purchaseCgstPercent + _purchaseSgstPercent,
    );
    if (_cgstPercentController.text != cgstText) {
      _cgstPercentController.text = cgstText;
    }
    if (_sgstPercentController.text != sgstText) {
      _sgstPercentController.text = sgstText;
    }
    if (_igstPercentController.text != igstText) {
      _igstPercentController.text = igstText;
    }
    _syncingGstRateFields = false;
  }

  void _onCgstPercentEdited(String value) {
    if (_syncingGstRateFields) return;
    final parsed = parseGstPercent(value);
    setState(() {
      _purchaseCgstPercent = parsed;
      // Mirror CGST → SGST like product edit (typical equal dual rates).
      _syncingGstRateFields = true;
      _purchaseSgstPercent = parsed;
      _sgstPercentController.text = formatGstPercent(parsed);
      _igstPercentController.text = formatGstPercent(parsed * 2);
      _syncingGstRateFields = false;
    });
    _calculateTotal();
  }

  void _onSgstPercentEdited(String value) {
    if (_syncingGstRateFields) return;
    final parsed = parseGstPercent(value);
    setState(() {
      _purchaseSgstPercent = parsed;
      _syncingGstRateFields = true;
      _purchaseCgstPercent = parsed;
      _cgstPercentController.text = formatGstPercent(parsed);
      _igstPercentController.text = formatGstPercent(parsed * 2);
      _syncingGstRateFields = false;
    });
    _calculateTotal();
  }

  void _onIgstPercentEdited(String value) {
    if (_syncingGstRateFields) return;
    final split = splitIgstPercent(parseGstPercent(value));
    setState(() {
      _purchaseCgstPercent = split.cgst;
      _purchaseSgstPercent = split.sgst;
      _syncingGstRateFields = true;
      _cgstPercentController.text = formatGstPercent(split.cgst);
      _sgstPercentController.text = formatGstPercent(split.sgst);
      _syncingGstRateFields = false;
    });
    _calculateTotal();
  }

  PurchaseTaxResult _currentPurchaseTax({
    required double quantity,
    required double purchasePrice,
  }) {
    return PurchaseTaxCalculator.calculate(
      quantity: quantity,
      purchasePrice: purchasePrice,
      cgstPercent: _purchaseCgstPercent,
      sgstPercent: _purchaseSgstPercent,
      isInterstate: _isInterstate,
      isGstApplied: _applyGst,
      gstMode: _purchaseGstMode,
      hsnCode: _purchaseHsnCode,
    );
  }

  bool get _splitUnitsOn => PurchaseSettingsService.instance.differentSaleUnit;

  bool get _hasBoughtUnit => _splitUnitsOn && _boughtUnit != null;

  /// Unit [_quantityController] counts.
  String get _soldUnitName =>
      ((_buyAsPack ? _purchasePackUnit : null) ??
              _alternatePurchaseUnit ??
              _selectedUnit ??
              PurchaseSettingsService.instance.defaultUnit)
          .trim();

  /// A second sale unit only makes sense for a loose product.
  bool get _canSellInExtraUnit =>
      _splitUnitsOn && !_buyAsPack && _alternatePurchaseUnit == null;

  double? get _boughtQty => Qty.tryParse(_boughtQtyController.text);
  double? get _boughtPrice =>
      double.tryParse(_boughtPriceController.text.trim());

  /// Cost of one sold unit: what was paid ÷ what can be sold (not rounded).
  double? get _splitCost {
    if (!_hasBoughtUnit) return null;
    final qty = _boughtQty;
    final price = _boughtPrice;
    final sold = Qty.tryParse(_quantityController.text);
    if (qty == null || price == null || sold == null || sold <= 0) return null;
    return qty * price / sold;
  }

  /// The supplier's bill is always bought quantity × bought price, whatever
  /// the split into sold units is.
  PurchaseTaxResult? get _splitTax => _hasBoughtUnit
      ? _currentPurchaseTax(
          quantity: _boughtQty ?? 0,
          purchasePrice: _boughtPrice ?? 0,
        )
      : null;

  /// Fills the quantity to sell and the automatic cost.
  void _syncSplitUnits() {
    if (!_hasBoughtUnit) return;
    if (!_soldQtyTyped) {
      final qty = _boughtQty ?? 0;
      final factor = _boughtFactor;
      _quantityController.text = factor != null && qty > 0
          ? PurchaseUnitLink.trimNumber(qty * factor, 3)
          : '';
    }
    final cost = _splitCost;
    final text = cost == null ? '' : MoneyFormat.amount(cost);
    if (_buyAsPack) {
      _packPurchasePriceController.text = text;
      _syncBasePurchaseFromPack();
    } else {
      _priceController.text = text;
    }
  }

  void _clearSplitUnits() {
    _boughtUnit = null;
    _boughtQtyController.clear();
    _boughtPriceController.clear();
    _boughtFactor = null;
    _soldQtyTyped = false;
    _setExtraSaleUnit(null);
  }

  /// Sold units in one [bought] unit: from the last purchase, else a fixed size.
  double? _knownBoughtFactor(String bought) {
    final product = _selectedProduct;
    if (product != null &&
        PurchaseSettingsService.unitNamesMatch(
          product.unit ?? '',
          _selectedUnit ?? '',
        )) {
      final perSold = _buyAsPack
          ? _currentUnitsPerPack().toDouble()
          : _alternateFactorToStock;
      for (final c in ProductUomConversion.decode(product.uomConversionsJson)) {
        if (!c.isLevel &&
            PurchaseSettingsService.unitNamesMatch(c.unit, bought)) {
          return c.factorToStock / perSold;
        }
      }
    }
    return PurchaseUnitLink.knownFactor(bought, _soldUnitName);
  }

  /// Moves between "one unit" and "two units" without losing what was typed.
  /// Call inside setState, after the sold unit is final.
  void _setBoughtUnit(String bought) {
    final wasSplit = _boughtUnit != null;
    final split =
        !PurchaseSettingsService.unitNamesMatch(bought, _soldUnitName);
    if (split) {
      if (!wasSplit) _boughtQtyController.text = _quantityController.text;
      // A price per one unit is not a price per another.
      if (!PurchaseSettingsService.unitNamesMatch(_boughtUnit ?? '', bought)) {
        _boughtPriceController.clear();
      }
      _boughtUnit = bought;
      _boughtFactor = _knownBoughtFactor(bought);
      _soldQtyTyped = false;
      _syncSplitUnits();
    } else if (wasSplit) {
      _boughtUnit = null;
      _quantityController.text = _boughtQtyController.text;
      (_buyAsPack ? _packPurchasePriceController : _priceController).text =
          _boughtPriceController.text;
      if (_buyAsPack) _syncBasePurchaseFromPack();
      _boughtQtyController.clear();
      _boughtPriceController.clear();
      _boughtFactor = null;
      _soldQtyTyped = false;
    }
  }

  void _onSoldUnitSelected(String unit) {
    final before = _soldUnitName;
    if (PurchaseSettingsService.unitNamesMatch(before, unit)) return;
    final bought = _boughtUnit ?? before;
    _onPurchaseUnitSelected(unit);
    // A nested master can be refused while old stock is left.
    if (PurchaseSettingsService.unitNamesMatch(before, _soldUnitName)) return;
    setState(() {
      _setExtraSaleUnit(null);
      final product = _selectedProduct;
      if (!_buyAsPack && product != null) {
        // The saved sale price belongs to the product's own unit only.
        _salesPriceController.text =
            PurchaseSettingsService.unitNamesMatch(
              product.unit ?? '',
              _selectedUnit ?? '',
            )
            ? MoneyFormat.amount(product.salesPrice)
            : '';
      }
      // Bought by weight, sold by the box: the box holds pieces, not Kg.
      if (_buyAsPack &&
          !_chainForm.isActive &&
          (product == null || product.currentStock <= Qty.epsilon) &&
          PurchaseSettingsService.unitNamesMatch(_selectedUnit ?? '', bought)) {
        _selectedUnit =
            PackUnitConversion.suggestedBaseUnitForPack(_purchasePackUnit) ??
            _selectedUnit;
      }
      _setBoughtUnit(bought);
    });
  }

  void _setExtraSaleUnit(String? unit) {
    _extraSaleUnit = unit;
    _extraSalePriceController.clear();
    final known = unit == null
        ? null
        : PurchaseUnitLink.knownFactor(_soldUnitName, unit);
    _extraFactorController.text =
        known == null ? '' : PurchaseUnitLink.trimNumber(known);
  }

  /// Stock units in one [_extraSaleUnit]; null until the user filled it.
  double? get _extraFactorToStock {
    final unit = _extraSaleUnit;
    final typed = double.tryParse(_extraFactorController.text.trim());
    if (unit == null || typed == null || typed <= 0) return null;
    // Untouched fixed sizes keep their exact value (1 Feet = 0.3048 Meter).
    final known = PurchaseUnitLink.knownFactor(unit, _soldUnitName);
    if (known != null &&
        _extraFactorController.text.trim() ==
            PurchaseUnitLink.trimNumber(1 / known)) {
      return known;
    }
    return 1 / typed;
  }

  /// Units this product was last bought and sold in.
  void _loadSavedSplitUnits(Product product) {
    if (!_splitUnitsOn) return;
    final link = _savedPurchaseUnit(product);
    if (link != null &&
        !PurchaseSettingsService.unitNamesMatch(link.unit, _soldUnitName)) {
      _boughtUnit = link.unit;
      _boughtFactor = _knownBoughtFactor(link.unit);
      final price = link.purchasePrice ?? 0;
      _boughtPriceController.text = price > 0 ? MoneyFormat.amount(price) : '';
      _boughtQtyController.text = _quantityController.text;
      _syncSplitUnits();
    }
    final extras = product.linkedSaleUnits;
    if (_canSellInExtraUnit && extras.isNotEmpty) {
      final extra = extras.first;
      _setExtraSaleUnit(extra.unit);
      _extraFactorController.text = PurchaseUnitLink.trimNumber(
        1 / extra.factorToStock,
      );
      final price = extra.salesPrice ?? 0;
      if (price > 0) _extraSalePriceController.text = MoneyFormat.amount(price);
    }
  }

  ProductUomConversion? _savedPurchaseUnit(Product product) {
    final unit = product.defaultPurchaseUnit?.trim() ?? '';
    if (unit.isEmpty) return null;
    for (final c in ProductUomConversion.decode(product.uomConversionsJson)) {
      if (!c.isLevel &&
          PurchaseSettingsService.unitNamesMatch(c.unit, unit) &&
          !PurchaseSettingsService.unitNamesMatch(c.unit, product.unit ?? '')) {
        return c;
      }
    }
    return null;
  }

  /// Old stock counted in another unit; it must never be re-read as [_selectedUnit].
  bool get _soldUnitMismatch {
    final product = _selectedProduct;
    final own = product?.unit?.trim() ?? '';
    return _splitUnitsOn &&
        product != null &&
        product.currentStock > Qty.epsilon &&
        own.isNotEmpty &&
        !PurchaseSettingsService.unitNamesMatch(own, _selectedUnit ?? '');
  }

  String get _soldUnitMismatchText => _localizations.soldUnitStockMismatch(
    Qty.formatDisplay(_selectedProduct!.currentStock),
    _selectedProduct!.unit!.trim(),
    _selectedUnit ?? '',
  );

  /// What this purchase should remember on the product; null = nothing new.
  PurchaseUnitLink? _purchaseUnitLink({
    required Product product,
    required double stockQuantity,
  }) {
    if (!_splitUnitsOn) return null;
    final extraFactor = _extraFactorToStock;
    final ProductUomConversion? sale;
    if (!_canSellInExtraUnit) {
      // Not asked on this form, so keep what is saved.
      sale = product.linkedSaleUnits.firstOrNull;
    } else if (extraFactor == null) {
      sale = null;
    } else {
      final price =
          double.tryParse(_extraSalePriceController.text.trim()) ?? 0;
      sale = ProductUomConversion(
        unit: _extraSaleUnit!,
        factorToStock: extraFactor,
        salesPrice: price > 0 ? price : null,
        isSaleUnit: true,
      );
    }
    final boughtQty = _boughtQty ?? 0;
    final split = _hasBoughtUnit && boughtQty > 0;
    final newUnit =
        !_buyAsPack &&
        !PurchaseSettingsService.unitNamesMatch(
          product.unit ?? '',
          _selectedUnit ?? '',
        );
    if (!split && !newUnit && sale == null && product.linkedSaleUnits.isEmpty) {
      return null;
    }
    return PurchaseUnitLink(
      purchaseUnit: split ? _boughtUnit : null,
      factorToStock: split ? stockQuantity / boughtQty : 1,
      purchasePrice: split ? _boughtPrice : null,
      saleUnit: sale,
    );
  }

  void _applyProductPackDefaults(Product product) {
    // The typed quantity was for the unit bought, not the last product's unit.
    if (_hasBoughtUnit) _quantityController.text = _boughtQtyController.text;
    _clearSplitUnits();
    _alternatePurchaseUnit = null;
    _alternateFactorToStock = 1;
    final stockUnit = product.unit?.trim();
    if (stockUnit != null && stockUnit.isNotEmpty) {
      _selectedUnit = stockUnit;
    }
    final conversions = ProductUomConversion.decode(product.uomConversionsJson);
    final preferred = PackUnitConversion.resolveDefaultPurchaseUnit(
      // With separate units on, the saved purchase unit fills the
      // Purchase Unit box and the form below stays in the sold unit.
      defaultPurchaseUnit:
          _splitUnitsOn && _savedPurchaseUnit(product) != null
          ? null
          : product.defaultPurchaseUnit,
      stockUnit: product.unit,
      packUnit: product.packUnit,
      unitsPerPack: product.unitsPerPack,
    );
    final packUnit = product.packUnit?.trim();
    final packAvailable = packUnit != null &&
        packUnit.isNotEmpty &&
        PurchaseSettingsService.instance.isUnitAvailable(packUnit);
    final fallbackStock = PurchaseSettingsService.instance.defaultUnit;

    // Nested pack (Box→Bottle→base) when product already has inner factors.
    final nestedConfigured = PackUnitConversion.hasNestedPack(
      innerUnit: product.innerUnit,
      innerUnitsPerPack: product.innerUnitsPerPack,
      baseQtyPerInner: product.baseQtyPerInner,
    );
    final savedChain = _savedChain(product, packUnit);
    if (savedChain != null &&
        preferred.toLowerCase() == packUnit!.toLowerCase()) {
      _buyAsPack = true;
      _purchasePackUnit = packUnit;
      _useChain(savedChain);
      return;
    }
    if (product.hasPackSell &&
        packUnit != null &&
        packUnit.isNotEmpty &&
        preferred.toLowerCase() == packUnit.toLowerCase() &&
        nestedConfigured) {
      _buyAsPack = true;
      _purchasePackUnit = packUnit;
      _applyNestedFromProduct(product);
      _unitsPerPackController.clear();
      if (product.unit != null && product.unit!.trim().isNotEmpty) {
        _selectedUnit = product.unit!.trim();
      } else {
        _selectedUnit =
            PackUnitConversion.suggestedBaseUnitForPack(_purchasePackUnit) ??
            fallbackStock;
      }
      return;
    }

    final packSel = PackPurchasePricing.resolvePackBuySelection(
      stockUnit: product.unit,
      packUnit: product.packUnit,
      unitsPerPack: product.unitsPerPack,
      preferredPurchaseUnit: preferred,
      packUnitAvailable: packAvailable,
      isPackContainer: PackUnitConversion.isKnownPackUnit,
      suggestedBaseUnit: PackUnitConversion.suggestedBaseUnitForPack,
      fallbackStockUnit: fallbackStock,
    );
    if (packSel != null) {
      _buyAsPack = true;
      _purchasePackUnit = packSel.purchasePackUnit;
      _selectedUnit = packSel.stockUnit;
      _applyNestedFromProduct(product);
      if (_useNestedPack) {
        _unitsPerPackController.clear();
      } else {
        _unitsPerPackController.text = packSel.unitsPerPackText;
      }
      // Product created directly in a nested master, never purchased yet.
      final chain = UnitCatalogService.instance.childrenOf(_purchasePackUnit);
      if (!product.hasPackSell &&
          chain.length > 1 &&
          _chainFitsStock(product, chain)) {
        _useChain(chain);
      }
      return;
    }

    _buyAsPack = false;
    _purchasePackUnit = null;
    _unitsPerPackController.clear();
    _clearNestedPackFields();

    // Alternate UOM (e.g. buy Kg, stock Meter) — not a pack container.
    ProductUomConversion? alt;
    for (final c in conversions) {
      if (c.unit.toLowerCase() == preferred.toLowerCase()) {
        alt = c;
        break;
      }
    }
    if (alt != null &&
        stockUnit != null &&
        preferred.toLowerCase() != stockUnit.toLowerCase()) {
      _alternatePurchaseUnit = alt.unit;
      _alternateFactorToStock = alt.factorToStock;
      if (alt.purchasePrice != null && alt.purchasePrice! > 0) {
        _priceController.text = MoneyFormat.amount(alt.purchasePrice!);
      }
    }
  }

  void _fillPricesForSelectedProduct(Product product) {
    // Pack buy: user enters pack purchase + items-in-pack; base auto-derives.
    // Sale prices stay empty (never from purchase cost).
    if (PackPurchasePricing.shouldLeaveSalePricesEmpty(buyAsPack: _buyAsPack)) {
      _priceController.clear();
      _packPurchasePriceController.clear();
      _salesPriceController.clear();
      _unitSalesPriceController.clear();
      return;
    }
    // Base-unit buy: purchase price is per stock unit; sale from product master.
    _priceController.text = MoneyFormat.amount(product.purchasePrice);
    _salesPriceController.text = MoneyFormat.amount(product.salesPrice);
    _unitSalesPriceController.clear();
  }

  int _currentUnitsPerPack() => PackUnitConversion.normalizeUnitsPerPack(
        _parseUnitsPerPack(),
      );

  /// Pack (strip) cost → base (tablet) cost for FIFO.
  /// Keeps full precision so packs × base reconstitutes ₹/pack (not ₹699.60).
  void _syncBasePurchaseFromPack() {
    if (_syncingPurchaseCost) return;
    final n = _currentUnitsPerPack();
    final pack =
        _enteredPackPurchasePrice() ??
        double.tryParse(_packPurchasePriceController.text.trim()) ??
        0;
    _syncingPurchaseCost = true;
    final base = PackPurchasePricing.basePurchaseFromPack(
      packPurchasePrice: pack,
      unitsPerPack: n,
    );
    _priceController.text = PackPurchasePricing.formatBasePurchasePrice(base);
    _syncingPurchaseCost = false;
  }

  /// ₹/pack when buying packs; null otherwise.
  double? _enteredPackPurchasePrice() {
    if (!_buyAsPack) return null;
    final pack = _purchasePackUnit?.trim();
    if (pack == null || pack.isEmpty) return null;
    final n = _currentUnitsPerPack();
    if (n <= 1) return null;
    if (_hasBoughtUnit) return _splitCost;
    return double.tryParse(_packPurchasePriceController.text.trim());
  }

  void _applyPackBuyGstDefault() {
    _purchaseGstMode = PackPurchasePricing.defaultGstModeForPackBuy();
  }

  void _restoreNonPackGstMode(Product? product) {
    _purchaseGstMode = GstModeResolver.resolvePurchaseMode(
      productInclusive: product?.purchaseTaxInclusive,
      shopDefaultInclusive:
          GstSettingsService.instance.defaultPurchaseTaxInclusive,
    );
  }

  void _onPurchaseUnitSelected(String unit) {
    _alternatePurchaseUnit = null;
    _alternateFactorToStock = 1;
    // Buying one level of a saved chain (3 Box of a Bunch product): convert to
    // stock units and leave the product's own chain untouched.
    final product = _selectedProduct;
    final level = product == null
        ? null
        : UnitChain.levelFor(product.midUnitLevels, unit);
    if (level != null) {
      _selectPurchasePackUnit(null);
      setState(() {
        _selectedUnit = product!.unit;
        _alternatePurchaseUnit = level.unit;
        _alternateFactorToStock = level.factor.toDouble();
        _priceController.text = product.purchasePrice > 0
            ? MoneyFormat.amount(product.purchasePrice * level.factor)
            : '';
      });
      return;
    }
    if (PackUnitConversion.isKnownPackUnit(unit)) {
      _selectPurchasePackUnit(unit);
      return;
    }
    // Plain unit (Item/Kg/Tablet…) — buy 1:1 into stock.
    _selectPurchasePackUnit(null);
    setState(() => _selectedUnit = unit);
  }

  void _selectPurchasePackUnit(String? packUnit) {
    // Choosing the same nested master again keeps the typed quantities.
    if (_buyAsPack &&
        _chainForm.isActive &&
        PurchaseSettingsService.unitNamesMatch(
          packUnit ?? '',
          _purchasePackUnit ?? '',
        )) {
      return;
    }
    final product = _selectedProduct;
    final previousBuyAsPack = _buyAsPack;
    final chain = packUnit == null
        ? const <UnitChainStep>[]
        : (_savedChain(product, packUnit) ??
              UnitCatalogService.instance.childrenOf(packUnit));
    if (chain.length > 1 && !_chainFitsStock(product, chain)) {
      GlassyToast.show(
        context,
        _localizations.unitChainStockMismatch(
          product!.unit!.trim(),
          chain.last.unit,
        ),
        kind: GlassyToastKind.warning,
      );
      return;
    }

    setState(() {
      if (packUnit == null) {
        _buyAsPack = false;
        _purchasePackUnit = null;
        _unitsPerPackController.clear();
        _clearNestedPackFields();
      } else {
        _buyAsPack = true;
        _purchasePackUnit = packUnit;
        // Leave items-in-pack empty for the user to fill (do not auto 10/50).
        final typed = int.tryParse(_unitsPerPackController.text.trim());
        if (typed == null || typed <= 1) {
          _unitsPerPackController.clear();
        }
        // Align stock unit with pack type (Bag→Kg, Strip→Tablet) when empty
        // or still on an unrelated default.
        final suggested = PackUnitConversion.suggestedBaseUnitForPack(packUnit);
        final current = _selectedUnit?.trim();
        final needsSuggest =
            current == null ||
            current.isEmpty ||
            PackUnitConversion.isKnownPackUnit(current) ||
            (packUnit == 'Bag' &&
                !['Kg', 'Grams', 'gm', 'kg'].contains(current)) ||
            (packUnit == 'Strip' &&
                !['Tablet', 'Pcs', 'Item', 'Qty'].contains(current));
        if (suggested != null && needsSuggest) {
          // Prefer suggested only when that unit is enabled in settings.
          if (PurchaseSettingsService.instance.isUnitAvailable(suggested) ||
              current == null ||
              current.isEmpty ||
              PackUnitConversion.isKnownPackUnit(current)) {
            _selectedUnit = suggested;
          }
        }
        if (chain.length > 1) {
          _useChain(chain);
        } else {
          // Bottle fields belong only to a product already saved that way.
          final ownPack =
              product != null &&
              PurchaseSettingsService.unitNamesMatch(
                product.packUnit ?? '',
                packUnit,
              );
          if (ownPack && product.hasNestedPack) {
            _chainForm.clear();
            _applyNestedFromProduct(product);
            _selectedUnit = product.unit?.trim() ?? _selectedUnit;
          } else {
            _clearNestedPackFields();
          }
          // Shop's usual count for a one-level custom master.
          final usual = chain.isEmpty ? null : chain.single.qty;
          if (usual != null &&
              _unitsPerPackController.text.isEmpty &&
              PurchaseSettingsService.unitNamesMatch(
                chain.single.unit,
                _selectedUnit ?? '',
              )) {
            _unitsPerPackController.text = '$usual';
          }
        }
      }

      if (_buyAsPack) {
        // Pack price is primary; derive base. Sale prices stay empty.
        _applyPackBuyGstDefault();
        _salesPriceController.clear();
        _unitSalesPriceController.clear();
        if (previousBuyAsPack) {
          _syncBasePurchaseFromPack();
        } else {
          // Fresh pack buy: user enters pack price + items-in-pack.
          _packPurchasePriceController.clear();
          _priceController.clear();
        }
      } else if (previousBuyAsPack) {
        _restoreNonPackGstMode(product);
        if (product != null) {
          final unitSale =
              double.tryParse(_unitSalesPriceController.text) ??
              product.salesPrice;
          _salesPriceController.text = unitSale > 0
              ? MoneyFormat.amount(unitSale)
              : MoneyFormat.amount(product.salesPrice);
        }
      }
    });
  }

  /// Billing opens on the last child unit for masters added with children.
  String? _chainSalesUnit(String? packUnit, String stockUnit) =>
      _chainForm.isActive ||
          UnitCatalogService.instance.childrenOf(packUnit).isNotEmpty
      ? stockUnit
      : null;

  Future<void> _processPurchase() async {
    if (_selectedProduct == null) {
      GlassyToast.show(context, _localizations.pleaseSelectProduct, kind: GlassyToastKind.warning);
      return;
    }

    if (_selectedSupplier == null && widget.lockedSupplier == null) {
      GlassyToast.show(context, _localizations.pleaseSelectSupplier, kind: GlassyToastKind.warning);
      return;
    }
    if (_selectedSupplier == null && widget.lockedSupplier != null) {
      _selectedSupplier = Map<String, dynamic>.from(widget.lockedSupplier!);
    }
    if (_selectedSupplier == null) {
      GlassyToast.show(context, _localizations.pleaseSelectSupplier, kind: GlassyToastKind.warning);
      return;
    }

    // Company is optional - no validation required

    // Validate expiry date is after production date only if both are provided
    if (_productionDate != null &&
        _expiryDate != null &&
        _expiryDate!.isBefore(_productionDate!)) {
      GlassyToast.show(context, _localizations.expiryDateAfterProduction, kind: GlassyToastKind.warning);
      return;
    }

    if (_soldUnitMismatch) {
      GlassyToast.show(context, _soldUnitMismatchText, kind: GlassyToastKind.warning);
      return;
    }
    if (_hasBoughtUnit && (_boughtQty ?? 0) <= 0) {
      GlassyToast.show(context, _localizations.pleaseEnterValidQuantity, kind: GlassyToastKind.warning);
      return;
    }
    if (_hasBoughtUnit && (_boughtPrice ?? -1) < 0) {
      GlassyToast.show(context, _localizations.pleaseEnterValidPurchasePrice, kind: GlassyToastKind.warning);
      return;
    }
    if (_canSellInExtraUnit &&
        _extraSaleUnit != null &&
        _extraFactorToStock == null) {
      GlassyToast.show(
        context,
        _localizations.enterUnitsInOne(_extraSaleUnit!, _soldUnitName),
        kind: GlassyToastKind.warning,
      );
      return;
    }

    final enteredQty = Qty.tryParse(_quantityController.text);
    final enteredPackOrUnitSales = double.tryParse(_salesPriceController.text);

    if (enteredQty == null || enteredQty <= 0) {
      GlassyToast.show(context, _localizations.pleaseEnterValidQuantity, kind: GlassyToastKind.warning);
      return;
    }

    // Pack↔base: stock/FIFO store base units. Purchase rate is always per
    // base unit (₹/Kg, ₹/Tablet). Total = packs × unitsPerPack × rate
    // e.g. 2 Bag × 50 Kg × ₹40 = ₹4000 → stock 100 Kg @ ₹40/Kg.
    final product = _selectedProduct!;
    final purchasePackUnit = _purchasePackUnit?.trim();
    final unitsPerPackRaw = _unitsPerPackController.text.trim();
    final unitsPerPack = PackUnitConversion.normalizeUnitsPerPack(
      _parseUnitsPerPack(),
    );
    final chainFields = _buyAsPack ? _chainForm.fields : null;
    final nestedOk = !_useNestedPack || _nestedPackFactors() != null;
    final singleLevelMissing = !_useNestedPack &&
        !_chainForm.isActive &&
        (unitsPerPackRaw.isEmpty || unitsPerPack <= 1);
    if (_buyAsPack &&
        purchasePackUnit != null &&
        purchasePackUnit.isNotEmpty &&
        (!nestedOk || singleLevelMissing || unitsPerPack <= 1)) {
      GlassyToast.show(
        context,
        _chainForm.isActive
            ? _localizations.unitChainEnterAll
            : _useNestedPack
            ? _localizations.nestedPackEnterHint(
                packLabel: purchasePackUnit,
                innerUnit: _innerUnit,
              )
            : _localizations.enterUnitsPerPackHint(
                unitLabel: _selectedUnit ?? 'unit',
                packLabel: purchasePackUnit,
              ),
        kind: GlassyToastKind.warning,
      );
      return;
    }
    final buyingAsPack =
        _buyAsPack &&
        purchasePackUnit != null &&
        purchasePackUnit.isNotEmpty &&
        unitsPerPack > 1;
    final packPurchasePrice = buyingAsPack
        ? _enteredPackPurchasePrice()
        : null;
    if (buyingAsPack &&
        (packPurchasePrice == null || packPurchasePrice < 0)) {
      GlassyToast.show(context, _localizations.pleaseEnterValidPurchasePrice, kind: GlassyToastKind.warning);
      return;
    }
    // Sync base from pack with full precision before reading ₹/unit.
    if (buyingAsPack) {
      _syncBasePurchaseFromPack();
    }
    final enteredPrice = buyingAsPack && packPurchasePrice != null
        ? PackUnitConversion.toBaseUnitPrice(packPurchasePrice, unitsPerPack)
        : (_splitCost ?? double.tryParse(_priceController.text));
    if (enteredPrice == null || enteredPrice < 0) {
      GlassyToast.show(context, _localizations.pleaseEnterValidPurchasePrice, kind: GlassyToastKind.warning);
      return;
    }

    if (enteredPackOrUnitSales == null || enteredPackOrUnitSales < 0) {
      GlassyToast.show(context, _localizations.pleaseEnterValidSalesPrice, kind: GlassyToastKind.warning);
      return;
    }

    double? enteredUnitSales;
    if (buyingAsPack) {
      enteredUnitSales =
          double.tryParse(_unitSalesPriceController.text.trim());
      if (enteredUnitSales == null || enteredUnitSales < 0) {
        GlassyToast.show(context, _localizations.pleaseEnterValidSalesPrice, kind: GlassyToastKind.warning);
        return;
      }
      // Same-unit gate: Sale/master > Purchase/master; Sale/subunit > auto base.
      if (!SalePricePolicy.isPackBuySalesAboveCost(
            packSale: enteredPackOrUnitSales,
            packPurchase: packPurchasePrice!,
            unitSale: enteredUnitSales,
            unitPurchase: enteredPrice,
          ) ||
          !SalePricePolicy.areLevelSalesAboveCost(
            levels: chainFields?.levels ?? const [],
            unitPurchase: enteredPrice,
          )) {
        GlassyToast.warning(
          context,
          _localizations.salePriceMustExceedPurchasePrice,
        );
        return;
      }
    }
    final buyingAsAlternate =
        !buyingAsPack &&
        _alternatePurchaseUnit != null &&
        _alternatePurchaseUnit!.trim().isNotEmpty &&
        _alternateFactorToStock > 0 &&
        _alternateFactorToStock != 1;
    final quantity = buyingAsPack
        ? PackUnitConversion.toBaseQuantity(enteredQty, unitsPerPack).toDouble()
        : buyingAsAlternate
        ? enteredQty * _alternateFactorToStock
        : enteredQty;
    // Pack: ₹/stock from pack÷items (full precision). Alternate: convert UOM.
    final price = buyingAsAlternate
        ? PackUnitConversion.toStockUnitPrice(
            pricePerTransactionUnit: enteredPrice,
            transactionUnit: _alternatePurchaseUnit,
            stockUnit: (_selectedUnit != null && _selectedUnit!.trim().isNotEmpty)
                ? _selectedUnit!.trim()
                : product.unit,
            conversions: [
              ProductUomConversion(
                unit: _alternatePurchaseUnit!,
                factorToStock: _alternateFactorToStock,
              ),
            ],
          )
        : enteredPrice;
    // Flat / alternate: sale and purchase in stock-unit terms after conversion.
    if (!buyingAsPack &&
        !SalePricePolicy.isFlatSaleAboveCost(
          sale: enteredPackOrUnitSales,
          purchase: price,
        )) {
      GlassyToast.warning(
        context,
        _localizations.salePriceMustExceedPurchasePrice,
      );
      return;
    }
    final unitLink = _purchaseUnitLink(
      product: product,
      stockQuantity: quantity,
    );
    final extraSale = _canSellInExtraUnit ? unitLink?.saleUnit : null;
    if (extraSale?.salesPrice != null &&
        !SalePricePolicy.isFlatSaleAboveCost(
          sale: extraSale!.salesPrice!,
          purchase: price * extraSale.factorToStock,
        )) {
      GlassyToast.warning(
        context,
        _localizations.salePriceMustExceedPurchasePrice,
      );
      return;
    }
    // Tax on packs × ₹/pack when pack buy so invoice matches what was typed.
    final splitTax = _splitTax;
    final taxSnapshot = splitTax ??
        (buyingAsPack && packPurchasePrice != null
        ? PurchaseLineTotal.invoiceTotal(
            enteredQty: enteredQty,
            enteredUnitPrice: price,
            buyAsPack: true,
            packUnit: purchasePackUnit,
            unitsPerPack: unitsPerPack,
            packPurchasePrice: packPurchasePrice,
            cgstPercent: _purchaseCgstPercent,
            sgstPercent: _purchaseSgstPercent,
            isInterstate: _isInterstate,
            isGstApplied: _applyGst,
            gstMode: _purchaseGstMode,
            hsnCode: _purchaseHsnCode,
          )
        : _currentPurchaseTax(
            quantity: quantity,
            purchasePrice: price,
          ));
    final double? packSalesPrice = buyingAsPack ? enteredPackOrUnitSales : null;
    final double salesPrice = buyingAsPack
        ? double.parse(_unitSalesPriceController.text.trim())
        : enteredPackOrUnitSales;
    final stockUnit =
        (_selectedUnit != null && _selectedUnit!.trim().isNotEmpty)
        ? _selectedUnit!.trim()
        : (product.unit != null && product.unit!.trim().isNotEmpty
              ? product.unit!.trim()
              : PurchaseSettingsService.instance.defaultUnit);
    final packLineTotal = buyingAsPack && packPurchasePrice != null
        ? PackPurchasePricing.packInvoiceLineTotal(
            packQty: enteredQty,
            packPurchasePrice: packPurchasePrice,
          )
        : quantity * price;
    final packNote = _hasBoughtUnit
        ? 'Bought ${Qty.formatDisplay(_boughtQty!)} $_boughtUnit'
              ' @ ${MoneyFormat.rupee(_boughtPrice)}/$_boughtUnit'
              ' = ${Qty.formatDisplay(enteredQty)} $_soldUnitName'
              '${buyingAsPack || buyingAsAlternate ? ' = ${Qty.formatDisplay(quantity)} $stockUnit' : ''}'
              ' (cost ${MoneyFormat.rupee(price)}/$stockUnit)'
        : buyingAsPack
        ? 'Bought $enteredQty $purchasePackUnit × $unitsPerPack $stockUnit'
              ' = ${Qty.formatDisplay(quantity)} $stockUnit'
              ' @ ${MoneyFormat.rupee(price)}/$stockUnit'
              ' (total ${MoneyFormat.rupee(packLineTotal)};'
              ' pack sale ${MoneyFormat.rupee(enteredPackOrUnitSales)},'
              ' loose sale ${MoneyFormat.rupee(salesPrice)}/$stockUnit)'
        : buyingAsAlternate
        ? 'Bought $enteredQty $_alternatePurchaseUnit'
              ' × $_alternateFactorToStock $stockUnit'
              ' = ${Qty.formatDisplay(quantity)} $stockUnit'
              ' @ ${MoneyFormat.rupee(price)}/$stockUnit'
        : null;

    final notes = () {
      final userNotes = _notesController.text.trim();
      if (packNote != null && userNotes.isNotEmpty) {
        return '$packNote; $userNotes';
      }
      if (packNote != null) return packNote;
      return userNotes.isNotEmpty ? userNotes : null;
    }();
    final batchNumber =
        PurchaseSettingsService.instance.showBatchNumber &&
                _batchNumberController.text.trim().isNotEmpty
            ? _batchNumberController.text.trim()
            : null;

    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    final customFieldsJson = customColumns.isEmpty
        ? null
        : PurchaseProductCustomFields.encodeJsonForUpdate(
            PurchaseProductCustomFields.collect(
              columns: customColumns,
              textValues: {
                for (final e in _customTextControllers.entries)
                  e.key: e.value.text,
              },
              fieldValues: _customFieldValues,
            ),
          );
    final locationTrimmed = _storageLocationController.text.trim();
    final locationValue = locationTrimmed.isEmpty ? null : locationTrimmed;
    final nested = buyingAsPack ? _nestedPackFactors() : null;
    final lineTotal = taxSnapshot.totalAmount;

    // Cart session: return a line DTO — do not write stock / ledger yet.
    if (widget.cartLineMode) {
      final line = PurchaseCartLine(
        id: const Uuid().v4(),
        productId: product.id,
        productName: product.name,
        companyId: _selectedCompany?['id']?.toString(),
        companyName: _selectedCompany?['companyName']?.toString(),
        modelName: '',
        category: product.category,
        quantity: quantity,
        unit: stockUnit,
        displayQty: _hasBoughtUnit ? _boughtQty! : enteredQty,
        displayUnit: _hasBoughtUnit
            ? _boughtUnit!
            : buyingAsPack
            ? purchasePackUnit
            : (buyingAsAlternate ? _alternatePurchaseUnit! : stockUnit),
        purchasePrice: price,
        salesPrice: salesPrice,
        packSalesPrice: packSalesPrice,
        batchNumber: batchNumber,
        productionDate: _productionDate,
        expiryDate: _expiryDate,
        warrantyMonths: _selectedWarranty ?? 0,
        notes: notes,
        isGstApplied: taxSnapshot.isGstApplied,
        isInterstate: taxSnapshot.isInterstate,
        cgstPercent: _purchaseCgstPercent,
        sgstPercent: _purchaseSgstPercent,
        gstMode: _purchaseGstMode,
        hsnCode: _purchaseHsnCode,
        claimItc: _claimItc,
        taxSnapshot: taxSnapshot,
        lineTotal: lineTotal,
        unitsPerPack: buyingAsPack ? unitsPerPack : null,
        packUnit: buyingAsPack ? purchasePackUnit : null,
        storageLocation: locationValue,
        customFieldsJson: customFieldsJson,
        innerUnit: nested != null ? _innerUnit : chainFields?.innerUnit,
        innerUnitsPerPack: nested?.innerCount ?? chainFields?.innerUnitsPerPack,
        baseQtyPerInner: nested?.basePerInner ?? chainFields?.baseQtyPerInner,
        unitLevels: chainFields?.levels ?? const [],
        defaultSalesUnit: _chainSalesUnit(purchasePackUnit, stockUnit),
        purchaseLink: unitLink,
      );
      unawaited(_saveDrugSchedule(product));
      if (mounted) Navigator.of(context).pop(line);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Use InventoryIntegrationService for unified processing: Creates PurchaseEntity + PurchaseBatch (FIFO) + StockLedger + updates Product stock/prices
      final integrationResult = await InventoryIntegrationService.instance
          .processPurchase(
            productId: product.id,
            productName: product.name,
            supplierId: _selectedSupplier!['id'],
            supplierName: _selectedSupplier!['fullName'],
            companyId: _selectedCompany?['id'],
            companyName: _selectedCompany?['companyName'],
            quantity: quantity,
            unit: stockUnit,
            purchasePrice: price,
            salesPrice: salesPrice,
            batchNumber: batchNumber,
            productionDate: _productionDate,
            expiryDate: _expiryDate,
            warrantyMonths: _selectedWarranty ?? 0,
            notes: notes,
            isGstApplied: taxSnapshot.isGstApplied,
            isInterstate: taxSnapshot.isInterstate,
            cgstPercent: _purchaseCgstPercent,
            sgstPercent: _purchaseSgstPercent,
            gstMode: _purchaseGstMode,
            hsnCode: _purchaseHsnCode,
            claimItc: _claimItc,
            taxSnapshot: taxSnapshot,
          );

      if (!integrationResult.success) {
        throw Exception(
          integrationResult.errorMessage ??
              _localizations.purchaseProcessingFailed,
        );
      }

      await _saveDrugSchedule(product);
      debugPrint(
        '[DEBUG] Purchase fully processed: PurchaseEntity + PurchaseBatch + StockLedger + Product stock updated',
      );

      // Persist pack config + custom fields + medical compartment on product.
      final customColumns =
          ProductSettingsService.instance.activeCustomColumns;
      final customFieldsJson = customColumns.isEmpty
          ? null
          : PurchaseProductCustomFields.encodeJsonForUpdate(
              PurchaseProductCustomFields.collect(
                columns: customColumns,
                textValues: {
                  for (final e in _customTextControllers.entries)
                    e.key: e.value.text,
                },
                fieldValues: _customFieldValues,
              ),
            );
      final locationTrimmed = _storageLocationController.text.trim();
      final locationValue =
          locationTrimmed.isEmpty ? null : locationTrimmed;
      // Persist compartment for every shop type; also pack / custom fields.
      try {
        final localId = parseLocalProductId(product.id);
        final existing = localId != null
            ? await ProductOfflineController.instance.getProductById(localId)
            : await ProductOfflineController.instance.getProductByServerId(
                product.id,
              );
        if (existing != null) {
          if (buyingAsPack) {
            final nested = _nestedPackFactors();
            await ProductOfflineController.instance.updateProduct(
              id: existing.id,
              purchasePrice: price,
              salesPrice: salesPrice,
              unit: stockUnit,
              packUnit: purchasePackUnit,
              unitsPerPack: unitsPerPack,
              packSalesPrice: packSalesPrice,
              innerUnit: nested != null ? _innerUnit : chainFields?.innerUnit,
              innerUnitsPerPack:
                  nested?.innerCount ?? chainFields?.innerUnitsPerPack,
              baseQtyPerInner:
                  nested?.basePerInner ?? chainFields?.baseQtyPerInner,
              unitLevels: chainFields?.levels ?? const [],
              defaultSalesUnit: _chainSalesUnit(purchasePackUnit, stockUnit),
              purchaseLink: unitLink,
              storageLocation: locationValue,
              customFieldsJson: customFieldsJson,
              updateVariantFields: true,
              packFieldsOnly: true,
              updateStorageLocation: true,
            );
          } else {
            await ProductOfflineController.instance.updateProduct(
              id: existing.id,
              unit: unitLink == null ? null : stockUnit,
              // A price per old unit means nothing in the new one.
              salesPrice:
                  unitLink != null &&
                      !PurchaseSettingsService.unitNamesMatch(
                        existing.unit ?? '',
                        stockUnit,
                      )
                  ? salesPrice
                  : null,
              purchaseLink: unitLink,
              customFieldsJson: customFieldsJson,
              storageLocation: locationValue,
              updateStorageLocation: true,
            );
          }
        }
      } catch (e) {
        debugPrint(
          '[Purchase] Could not save pack/custom/location on product: $e',
        );
      }

      // Stock/prices already written locally via InventoryIntegrationService +
      // ProductOfflineController; ProductSyncService pushes under TenantContext
      // owner. Do not dual-write Firestore with auth.uid (breaks employees).

      // Trigger background sync for both PurchaseEntity and PurchaseBatchEntity
      PurchaseSyncService.instance.syncNow();
      PurchaseBatchSyncService.instance.syncNow();
      ProductSyncService.instance.syncNow();

      if (mounted) {
        GlassyToast.show(context, _localizations.purchaseRecorded);

        // Notify dashboard to refresh (purchase affects product stock)
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.purchase,
        );
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.product,
        );

        // Reset form
        setState(() {
          _selectedProduct = null;
          _selectedSupplier = null;
          _selectedCompany = null;
          _productionDate = null;
          _expiryDate = null;
          _selectedUnit = PurchaseSettingsService.instance.defaultUnit;
          _selectedWarranty = PurchaseSettingsService.instance.defaultWarranty;
          _quantityController.clear();
          _priceController.clear();
          _packPurchasePriceController.clear();
          _salesPriceController.clear();
          _notesController.clear();
          _productionDateController.clear();
          _expiryDateController.clear();
          _batchNumberController.clear();
          _storageLocationController.clear();
          _drugScheduleChoice = null;
          _clearSplitUnits();
          _buyAsPack = false;
          _purchasePackUnit = null;
          _alternatePurchaseUnit = null;
          _alternateFactorToStock = 1;
          _unitsPerPackController.clear();
          _clearNestedPackFields();
          _unitSalesPriceController.clear();
          _applyGst = false;
          _isInterstate = false;
          _claimItc = true;
          _purchaseGstMode = GstModeResolver.resolvePurchaseMode(
            productInclusive: null,
            shopDefaultInclusive:
                GstSettingsService.instance.defaultPurchaseTaxInclusive,
          );
          _purchaseCgstPercent = 0;
          _purchaseSgstPercent = 0;
          _purchaseHsnCode = null;
          _syncPurchaseGstRateControllers();
          _seedCustomFieldsFromProduct(null);
        });

        // Reload products to show updated stock - stream auto-handles this
      }
    } catch (e) {
      debugPrint('[ERROR] Failed to process purchase: $e');
      if (mounted) {
        GlassyToast.show(context, '${_localizations.error}: ${GlassyToastStyle.userFacingMessage(e)}', isError: true);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _productStreamSubscription?.cancel();
    _supplierStreamSubscription?.cancel();
    _companyStreamSubscription?.cancel();
    LanguageService.instance.removeListener(_onLanguageChanged);
    PurchaseSettingsService.instance.removeListener(_onPurchaseSettingsChanged);
    _animController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _packPurchasePriceController.dispose();
    _boughtQtyController.dispose();
    _boughtPriceController.dispose();
    _extraFactorController.dispose();
    _extraSalePriceController.dispose();
    _salesPriceController.dispose();
    _notesController.dispose();
    _productSearchController.dispose();
    _supplierSearchController.dispose();
    _productionDateController.dispose();
    _expiryDateController.dispose();
    _batchNumberController.dispose();
    _storageLocationController.dispose();
    _unitsPerPackController.dispose();
    _chainForm.clear();
    _innerUnitsPerPackController.dispose();
    _customBottleSizeController.dispose();
    _unitSalesPriceController.dispose();
    _cgstPercentController.dispose();
    _sgstPercentController.dispose();
    _igstPercentController.dispose();
    _disposeCustomFieldEditors();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// Quick-add supplier via AppFormSheet; auto-selects on the purchase form.
  Future<Map<String, dynamic>?> _quickAddAndSelectSupplier([
    BuildContext? hostContext,
  ]) async {
    final result = await QuickAddPartySheet.supplier(hostContext ?? context);
    if (result == null || !mounted) return null;
    final item = Map<String, dynamic>.from(result.pickerItem);
    setState(() {
      addPickerItemIfAbsent(_suppliers, item);
      _filteredSuppliers = List<Map<String, dynamic>>.from(_suppliers);
      _selectedSupplier = item;
    });
    return item;
  }

  /// Same basis as the pricing "Invoice total" card: pack qty → stock qty,
  /// then GST via [PurchaseTaxCalculator]. Never qty × per-item when qty is packs.
  /// Pack buys pass ₹/pack so 10 × ₹70 = ₹700 (no 2dp base round-trip loss).
  PurchaseTaxResult get _purchasePreviewTax {
    final enteredQty = Qty.tryParse(_quantityController.text) ?? 0;
    final unitsPerPack = PackUnitConversion.normalizeUnitsPerPack(
      _parseUnitsPerPack(),
    );
    final packPrice = _enteredPackPurchasePrice();
    final enteredPrice = packPrice != null
        ? PackUnitConversion.toBaseUnitPrice(packPrice, unitsPerPack)
        : (double.tryParse(_priceController.text) ?? 0);
    return _splitTax ?? PurchaseLineTotal.invoiceTotal(
      enteredQty: enteredQty,
      enteredUnitPrice: enteredPrice,
      buyAsPack: _buyAsPack,
      packUnit: _purchasePackUnit,
      unitsPerPack: unitsPerPack,
      packPurchasePrice: packPrice,
      alternatePurchaseUnit: _alternatePurchaseUnit,
      alternateFactorToStock: _alternateFactorToStock,
      cgstPercent: _purchaseCgstPercent,
      sgstPercent: _purchaseSgstPercent,
      isInterstate: _isInterstate,
      isGstApplied: _applyGst,
      gstMode: _purchaseGstMode,
      hsnCode: _purchaseHsnCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = DesktopCanvas.wide(context);
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: SafeArea(
        top: false,
        bottom: !DesktopCanvas.isDesktopPlatform,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  if (!widget.isEmbedded)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StickyHeaderDelegate(
                        child: _buildHeader(),
                        height: DesktopCanvas.isDesktopPlatform
                            ? 56
                            : MediaQuery.paddingOf(context).top + 74,
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: RepaintBoundary(child: SlideTransition(
                      position: _offsetAnimation,
                      child: FadeTransition(
                        opacity: _opacityAnimation,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            wide ? 24 : 16,
                            8,
                            wide ? 24 : 16,
                            20,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: wide ? 1100 : double.infinity,
                              ),
                              child: wide
                                  ? _buildDesktopPurchaseForm()
                                  : _buildMobilePurchaseForm(),
                            ),
                          ),
                        ),
                      ),
                    )),
                  ),
                ],
              ),
            ),
            _buildStickyBottomButton(),
          ],
        ),
      ),
    );
  }

  bool get _supplierLocked =>
      widget.cartLineMode || widget.lockedSupplier != null;

  Widget _buildMobilePurchaseForm() {
    return Column(
      children: [
        _buildProductHeroCard(),
        const SizedBox(height: 14),
        _buildStockEntryCard(),
        const SizedBox(height: 14),
        _buildPricingSection(),
        if (!_supplierLocked) ...[
          const SizedBox(height: 14),
          _buildSupplierCard(),
        ],
        const SizedBox(height: 14),
        _buildMoreDetailsSection(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildDesktopPurchaseForm() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 11,
          child: Column(
            children: [
              _buildProductHeroCard(),
              const SizedBox(height: 14),
              _buildStockEntryCard(),
              const SizedBox(height: 14),
              _buildPricingSection(),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 9,
          child: Column(
            children: [
              if (!_supplierLocked) ...[
                _buildSupplierCard(),
                const SizedBox(height: 14),
              ],
              _buildMoreDetailsSection(),
            ],
          ),
        ),
      ],
    );
  }

  /// Sticky CTA with live purchase total — always visible while recording.
  Widget _buildStickyBottomButton() {
    final tax = _purchasePreviewTax;
    final total = tax.totalAmount;
    final enteredQty = Qty.tryParse(_quantityController.text) ?? 0;
    final unitsPerPack = PackUnitConversion.normalizeUnitsPerPack(
      _parseUnitsPerPack(),
    );
    final packPrice = _enteredPackPurchasePrice();
    final enteredPrice = packPrice != null
        ? PackUnitConversion.toBaseUnitPrice(packPrice, unitsPerPack)
        : (double.tryParse(_priceController.text) ?? 0);
    final buyingAsPack =
        _buyAsPack &&
        _purchasePackUnit != null &&
        _purchasePackUnit!.trim().isNotEmpty &&
        unitsPerPack > 1;
    final packLabel = _purchasePackUnit ?? 'pack';
    final isDark = AppColors.isDark(context);
    String? breakdown;
    if (_hasBoughtUnit) {
      if ((_boughtQty ?? 0) > 0 && (_boughtPrice ?? 0) > 0) {
        breakdown =
            '${Qty.formatDisplay(_boughtQty!)} $_boughtUnit × ${MoneyFormat.rupee(_boughtPrice)}'
            '${tax.isGstApplied ? ' + GST' : ''}';
      }
    } else if (enteredQty > 0 && (packPrice != null || enteredPrice > 0)) {
      if (buyingAsPack && packPrice != null && packPrice > 0) {
        breakdown =
            '${_formatQty(enteredQty)} $packLabel × ${MoneyFormat.rupee(packPrice)}'
            '${tax.isGstApplied ? ' + GST' : ''}';
      } else if (enteredPrice > 0) {
        breakdown =
            '${_formatQty(enteredQty)} × ${MoneyFormat.rupee(enteredPrice)}'
            '${tax.isGstApplied ? ' + GST' : ''}';
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.scaffold(context),
        border: Border(top: BorderSide(color: AppColors.border(context))),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tax.isGstApplied
                        ? 'Invoice total'
                        : _localizations.totalAmount,
                    style: AppTextStyle(
                      fontSize: 12,
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  Text(
                    MoneyFormat.rupee(total),
                    style: AppTextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  if (breakdown != null)
                    Text(
                      breakdown,
                      style: AppTextStyle(
                        fontSize: 11,
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: AppPillButton(
                label: widget.cartLineMode
                    ? _localizations.addToCart
                    : _localizations.recordPurchase,
                icon: widget.cartLineMode
                    ? Icons.add_shopping_cart_rounded
                    : Icons.check_circle_rounded,
                expanded: true,
                loading: _isLoading,
                onPressed: _isLoading ? null : _processPurchase,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final cartMode = widget.cartLineMode;
    final lockedName = _selectedSupplier?['fullName']?.toString();
    return AppTopBar(
      title: cartMode
          ? _localizations.addProductToCart
          : _localizations.addPurchase,
      subtitle: cartMode && lockedName != null && lockedName.isNotEmpty
          ? lockedName
          : _localizations.recordNewInventoryPurchase,
      actions: [
        if (!cartMode && InvoiceScannerPage.entryVisible)
          AppTopBar.action(
            icon: Icons.barcode_reader,
            onTap: () async {
              final result = await showAppPage(
                context,
                const InvoiceScannerPage(),
              );
              if (result == true && mounted) {
                setState(() {});
              }
            },
          ),
        if (!cartMode)
          AppTopBar.action(
            icon: Icons.settings_rounded,
            onTap: _openPurchaseSettings,
          ),
      ],
    );
  }

  BoxDecoration _formCardDecoration() {
    final isDark = AppColors.isDark(context);
    return BoxDecoration(
      color: isDark ? AppColors.card(context) : AppTheme.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: isDark ? AppTheme.darkBorder : AppColors.border(context),
      ),
    );
  }

  Widget _sectionHeading(IconData icon, String title) {
    final isDark = AppColors.isDark(context);
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.action(
              context,
            ).withValues(alpha: isDark ? 0.22 : 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.actionBright(context), size: 18),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: AppTextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFamily: 'Poppins',
            color: AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }

  /// Step 1 — pick what you bought (largest action on the screen).
  Widget _buildProductHeroCard() {
    final selected = _selectedProduct != null;
    final isDark = AppColors.isDark(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.inventory_2_rounded,
            _localizations.productText,
          ),
          const SizedBox(height: 6),
          Text(
            'Tap to choose from stock, or add a new item',
            style: AppTextStyle(
              fontSize: 12,
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 14),
          Material(
            color: selected
                ? AppColors.action(
                    context,
                  ).withValues(alpha: isDark ? 0.18 : 0.08)
                : (isDark ? AppColors.inputFill(context) : AppTheme.grey100),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: _showProductSelectionBottomSheet,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.action(
                          context,
                        ).withValues(alpha: isDark ? 0.28 : 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        selected
                            ? Icons.check_rounded
                            : Icons.inventory_2_outlined,
                        color: AppColors.actionBright(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: selected
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedProduct!.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Poppins',
                                    color: AppColors.primaryText(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'In stock: ${_selectedProduct!.currentStock}'
                                  '${_selectedProduct!.companyName.isNotEmpty ? ' • ${_selectedProduct!.companyName}' : ''}',
                                  style: AppTextStyle(
                                    fontSize: 12,
                                    fontFamily: 'Poppins',
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'Select product',
                              style: AppTextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Poppins',
                                color: AppColors.mutedText(context),
                              ),
                            ),
                    ),
                    IconButton(
                      tooltip: 'Add product',
                      onPressed: _addNewProduct,
                      icon: Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.actionBright(context),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.mutedText(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Step 2 — quantity + unit + prices (the money block users care about).
  Widget _buildStockEntryCard() {
    final quantity = Qty.parseOrZero(_quantityController.text.trim());
    const quickQty = [1, 5, 10, 20, 50];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.shopping_bag_rounded, _localizations.purchase),
          const SizedBox(height: 14),
          if (PurchaseSettingsService.instance.showBatchNumber) ...[
            _buildTextField(
              controller: _batchNumberController,
              label: 'Batch / Lot No.',
              hint: 'Manufacturer batch or lot number',
              icon: Icons.barcode_reader,
            ),
            const SizedBox(height: 14),
          ],
          _buildTextField(
            controller: _storageLocationController,
            textCapitalization: TextCapitalization.words,
            label: _localizations.medicineCompartment,
            hint: _localizations.medicineCompartmentHint,
            icon: Icons.grid_view_rounded,
          ),
          const SizedBox(height: 14),
          if (_isPharmacy && _selectedProduct != null) ...[
            DrugScheduleField(
              value: _drugScheduleOf(_selectedProduct!),
              localizations: _localizations,
              onChanged: (value) => setState(
                () => _drugScheduleChoice = (
                  productId: _selectedProduct!.id,
                  schedule: value,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_splitUnitsOn) ..._buildSplitUnitFields(),
          if (!_hasBoughtUnit) ...[
            _buildTextField(
              controller: _quantityController,
              label: _buyAsPack && _purchasePackUnit != null
                  ? 'Quantity ($_purchasePackUnit)'
                  : (_alternatePurchaseUnit != null
                        ? 'Quantity ($_alternatePurchaseUnit)'
                        : _localizations.purchaseQuantity),
              hint: _localizations.enterQuantity,
              icon: Icons.shopping_cart_rounded,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _calculateTotal(),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final q in quickQty)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('$q'),
                        selected: quantity == q,
                        onSelected: (_) {
                          setState(() {
                            _quantityController.text = '$q';
                            _calculateTotal();
                          });
                        },
                        selectedColor: AppColors.action(context),
                        labelStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: quantity == q
                              ? AppTheme.white
                              : AppColors.primaryText(context),
                        ),
                        backgroundColor: AppColors.inputFill(context),
                        side: BorderSide(color: AppColors.border(context)),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (!_splitUnitsOn) ...[
            const SizedBox(height: 14),
            // Master unit (pack) or flat subunit from Settings → available units.
            // Dropdown opens a unit drawer; selection still goes through
            // _onPurchaseUnitSelected so pack conversion and totals stay the same.
            _buildUnitDropdown(
              label: _buyAsPack
                  ? _localizations.masterUnitPurchaseLabel
                  : _localizations.measurementUnit,
              options: _purchaseUnitChipOptions,
              selectedValue: _buyAsPack
                  ? _purchasePackUnit
                  : (_alternatePurchaseUnit ?? _selectedUnit),
              onSelected: _onPurchaseUnitSelected,
              icon: Icons.straighten_rounded,
            ),
            if (_buyAsPack && !_chainForm.isActive) ...[
              const SizedBox(height: 12),
              _buildSubunitDropdown(),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSubunitDropdown() => _buildUnitDropdown(
    label: _localizations.subunitPurchaseLabel(_purchasePackUnit ?? 'pack'),
    options: _baseStockUnitOptions,
    selectedValue: _selectedUnit,
    onSelected: (unit) => setState(() {
      _selectedUnit = unit;
      _calculateTotal();
    }),
    icon: Icons.inventory_2_outlined,
  );

  /// The shop's units first, then every built-in one, so Meter or Feet can be
  /// picked without opening Settings.
  List<String> _splitUnitOptions(String? selected, {bool packs = true}) {
    final units = PurchaseSettingsService.dedupeUnits([
      ?selected,
      ...PurchaseSettingsService.instance.availableUnits,
      ...PurchaseSettingsService.builtInUnits,
    ]);
    return [
      for (final u in units)
        if (packs || !PackUnitConversion.isKnownPackUnit(u)) u,
    ];
  }

  Widget _splitPair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(child: left),
      const SizedBox(width: 12),
      Expanded(child: right),
    ],
  );

  Widget _fieldHint(String text, {bool warning = false}) => Text(
    text,
    style: AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 12,
      fontWeight: warning ? FontWeight.w600 : FontWeight.w400,
      color: warning ? AppTheme.coral : AppColors.mutedText(context),
    ),
  );

  /// Purchase Unit / Sold Unit, and both quantities when they differ.
  List<Widget> _buildSplitUnitFields() {
    final sold = _soldUnitName;
    final bought = _boughtUnit ?? sold;
    final boughtQty = _boughtQty ?? 0;
    final soldQty = Qty.tryParse(_quantityController.text) ?? 0;
    return [
      _splitPair(
        _buildUnitDropdown(
          label: _localizations.buyingUnitLabel,
          options: _splitUnitOptions(bought),
          selectedValue: bought,
          onSelected: (unit) => setState(() => _setBoughtUnit(unit)),
          icon: Icons.local_shipping_outlined,
        ),
        _buildUnitDropdown(
          label: _localizations.soldUnitLabel,
          options: _splitUnitOptions(sold),
          selectedValue: sold,
          onSelected: _onSoldUnitSelected,
          icon: Icons.sell_outlined,
        ),
      ),
      if (_buyAsPack && !_chainForm.isActive) ...[
        const SizedBox(height: 12),
        _buildSubunitDropdown(),
      ],
      if (_soldUnitMismatch) ...[
        const SizedBox(height: 8),
        _fieldHint(_soldUnitMismatchText, warning: true),
      ],
      const SizedBox(height: 14),
      if (_hasBoughtUnit) ...[
        _splitPair(
          _buildTextField(
            controller: _boughtQtyController,
            label: _localizations.quantityBoughtLabel(bought),
            hint: '0',
            icon: Icons.shopping_cart_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(_syncSplitUnits),
          ),
          _buildTextField(
            controller: _quantityController,
            label: _localizations.quantityToSellLabel(sold),
            hint: '0',
            icon: Icons.straighten_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (text) => setState(() {
              _soldQtyTyped = text.trim().isNotEmpty;
              if (_soldQtyTyped) _syncSplitUnits();
            }),
          ),
        ),
        if (boughtQty > 0 && soldQty > 0) ...[
          const SizedBox(height: 8),
          _fieldHint(
            _localizations.unitLinkHint(
              bought,
              PurchaseUnitLink.trimNumber(soldQty / boughtQty, 3),
              sold,
              _selectedUnit ?? sold,
            ),
          ),
        ],
      ],
    ];
  }

  /// "Also Sell In": a second unit billing offers for this product.
  List<Widget> _buildExtraSaleUnitFields() {
    final unit = _extraSaleUnit;
    final sold = _soldUnitName;
    final none = _localizations.alsoSellInNone;
    final factor = _extraFactorToStock;
    final salePrice = double.tryParse(_salesPriceController.text.trim()) ?? 0;
    return [
      const SizedBox(height: 14),
      _buildUnitDropdown(
        label: _localizations.alsoSellInLabel,
        options: [
          none,
          for (final u in _splitUnitOptions(unit, packs: false))
            if (!PurchaseSettingsService.unitNamesMatch(u, sold)) u,
        ],
        selectedValue: unit ?? none,
        onSelected: (picked) => setState(
          () => _setExtraSaleUnit(picked == none ? null : picked),
        ),
        icon: Icons.add_circle_outline_rounded,
      ),
      if (unit != null) ...[
        const SizedBox(height: 12),
        _splitPair(
          _buildTextField(
            controller: _extraFactorController,
            label: _localizations.unitsInOneLabel(unit, sold),
            hint: '0',
            icon: Icons.straighten_rounded,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _calculateTotal(),
          ),
          _buildPriceField(
            controller: _extraSalePriceController,
            label: _localizations.salePricePerUnit(unit),
            hint: MoneyFormat.amount(salePrice * (factor ?? 0)),
          ),
        ),
        const SizedBox(height: 8),
        _fieldHint(_localizations.linkedUnitPriceHint(sold)),
      ],
    ];
  }

  /// Step 3 — supplier (drives ledger linkage).
  Widget _buildSupplierCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.local_shipping_rounded,
            _localizations.supplier,
          ),
          const SizedBox(height: 6),
          Text(
            'Required for supplier ledger & stock batches',
            style: AppTextStyle(
              fontSize: 12,
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 14),
          _buildPickerRow(
            label: _localizations.supplier,
            placeholder: 'Select supplier',
            value: _selectedSupplier?['fullName']?.toString(),
            icon: Icons.person_outline_rounded,
            onSelect: _showSupplierSelectionBottomSheet,
            onAdd: () {
              _quickAddAndSelectSupplier();
            },
          ),
        ],
      ),
    );
  }

  /// Optional extras — company, dates, warranty, notes.
  Widget _buildMoreDetailsSection() {
    final showDates =
        PurchaseSettingsService.instance.showManufacturingDate ||
        PurchaseSettingsService.instance.showExpiryDate;

    return Container(
      decoration: _formCardDecoration(),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _moreDetailsExpanded = !_moreDetailsExpanded),
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: _sectionHeading(Icons.tune_rounded, 'More details'),
                  ),
                  Text(
                    '(${_localizations.optional})',
                    style: AppTextStyle(
                      fontSize: 12,
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _moreDetailsExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.mutedText(context),
                  ),
                ],
              ),
            ),
          ),
          if (_moreDetailsExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPickerRow(
                    label: _localizations.company,
                    placeholder: 'Select company',
                    value: _selectedCompany?['companyName']?.toString(),
                    icon: Icons.badge_outlined,
                    onSelect: _showCompanySelectionBottomSheet,
                    onAdd: () async {
                      final added = await QuickAddPartySheet.company(context);
                      if (added != null && mounted) {
                        setState(() => _selectedCompany = added.pickerItem);
                      }
                    },
                  ),
                  if (showDates) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (PurchaseSettingsService
                            .instance
                            .showManufacturingDate)
                          Expanded(
                            child: _buildDateField(
                              label: _localizations.mfgDate,
                              value: _productionDate,
                              onTap: () => _selectDate(isProduction: true),
                            ),
                          ),
                        if (PurchaseSettingsService
                                .instance
                                .showManufacturingDate &&
                            PurchaseSettingsService.instance.showExpiryDate)
                          const SizedBox(width: 12),
                        if (PurchaseSettingsService.instance.showExpiryDate)
                          Expanded(
                            child: _buildDateField(
                              label: _localizations.expiryDate,
                              value: _expiryDate,
                              onTap: () => _selectDate(isProduction: false),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (PurchaseSettingsService.instance.showWarranty) ...[
                    const SizedBox(height: 14),
                    _buildChipSelector<int>(
                      label: _localizations.warrantyPeriod,
                      options: PurchaseSettingsService.instance.warrantyOptions,
                      selectedValue: _selectedWarranty,
                      onSelected: (warranty) =>
                          setState(() => _selectedWarranty = warranty),
                      color: AppTheme.purple,
                      icon: Icons.verified_user_rounded,
                      labelBuilder: (value) => PurchaseSettingsService.instance
                          .getWarrantyLabel(value),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    _localizations.notes,
                    style: AppTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesController,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: AppTextCase.formatters(
                      TextCapitalization.sentences,
                    ),
                    maxLines: 3,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.inputFill(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppColors.border(context),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: AppColors.action(context),
                          width: 1.4,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                  // Product custom fields — same inputs as Notes, no section label.
                  if (_selectedProduct != null)
                    for (final column
                        in ProductSettingsService.instance.activeCustomColumns) ...[
                      const SizedBox(height: 14),
                      _buildCustomFieldWidgetForPurchase(
                        column,
                        _customTextControllers[column.id],
                        _customFieldValues,
                        setState,
                      ),
                    ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPickerRow({
    required String label,
    required String placeholder,
    String? value,
    String? subtitle,
    required IconData icon,
    required VoidCallback onSelect,
    required VoidCallback onAdd,
  }) {
    final isDark = AppColors.isDark(context);
    final hasValue = value != null && value.isNotEmpty;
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
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Material(
                color: isDark ? AppColors.inputFill(context) : AppTheme.grey100,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: onSelect,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          size: 18,
                          color: AppColors.mutedText(context),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasValue ? value : placeholder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: hasValue
                                      ? AppColors.primaryText(context)
                                      : AppColors.mutedText(context),
                                ),
                              ),
                              if (subtitle != null)
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppColors.mutedText(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: isDark ? AppColors.card(context) : AppTheme.white,
              shape: CircleBorder(
                side: BorderSide(
                  color: AppColors.action(context).withValues(alpha: 0.85),
                  width: 1.4,
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onAdd,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Icons.add,
                    color: AppColors.actionBright(context),
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Date field widget
  Widget _buildDateField({
    required String label,
    DateTime? value,
    required VoidCallback onTap,
  }) {
    final hasValue = value != null;
    final dateStr = hasValue
        ? '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}'
        : _localizations.selectText;

    final isDark = AppColors.isDark(context);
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
        const SizedBox(height: 8),
        Material(
          color: isDark ? AppTheme.darkScaffold : AppTheme.grey100,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Poppins',
                        color: hasValue
                            ? AppColors.primaryText(context)
                            : AppColors.mutedText(context),
                      ),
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

  // Date picker helper
  Future<void> _selectDate({required bool isProduction}) async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: isProduction
          ? (_productionDate ?? DateTime.now())
          : (_expiryDate ?? DateTime.now().add(const Duration(days: 30))),
      firstDate: isProduction ? DateTime(2000) : DateTime.now(),
      lastDate: isProduction ? DateTime.now() : DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: AppColors.pickerScheme(context),
          ),
          child: child!,
        );
      },
    );
    if (selectedDate != null) {
      setState(() {
        if (isProduction) {
          _productionDate = selectedDate;
          _productionDateController.text =
              '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';
        } else {
          _expiryDate = selectedDate;
          _expiryDateController.text =
              '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}/${selectedDate.year}';
        }
      });
    }
  }

  // Text field widget
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    Function(String)? onChanged,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    final isDark = AppColors.isDark(context);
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
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          textCapitalization: textCapitalization,
          inputFormatters: AppTextCase.formatters(textCapitalization),
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w500,
            fontSize: 14,
            color: AppColors.primaryText(context),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTextStyle(
              color: AppColors.mutedText(context),
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
            ),
            prefixIcon: Icon(
              icon,
              color: AppColors.mutedText(context),
              size: 18,
            ),
            filled: true,
            fillColor: isDark ? AppTheme.darkScaffold : AppTheme.grey100,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.action(context),
                width: 1.4,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }

  // Chip selector widget
  Widget _buildUnitDropdown({
    required String label,
    required List<String> options,
    required String? selectedValue,
    required ValueChanged<String> onSelected,
    required IconData icon,
  }) {
    final selected = selectedValue?.trim() ?? '';
    final hasValue = selected.isNotEmpty;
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
        const SizedBox(height: 8),
        Material(
          color: AppColors.isDark(context)
              ? AppColors.inputFill(context)
              : AppTheme.grey100,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () async {
              final picked = await PurchaseUnitPickSheet.show(
                context,
                title: label,
                units: options,
                selected: hasValue ? selected : null,
              );
              if (picked == null || !mounted) return;
              onSelected(picked);
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.mutedText(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasValue ? selected : _localizations.selectUnit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: hasValue
                            ? AppColors.fieldText(context)
                            : AppColors.fieldHint(context),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.secondaryText(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChipSelector<T>({
    required String label,
    required List<T> options,
    required T? selectedValue,
    required Function(T) onSelected,
    required Color color,
    required IconData icon,
    String Function(T)? labelBuilder,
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
              final isSelected = selectedValue == option;
              final displayLabel = labelBuilder != null
                  ? labelBuilder(option)
                  : option.toString();
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => onSelected(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          displayLabel,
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

  // Pricing section
  Widget _buildPricingSection() {
    final enteredQty = double.tryParse(_quantityController.text.trim()) ?? 0;
    final unitsPerPack = PackUnitConversion.normalizeUnitsPerPack(
      _parseUnitsPerPack(),
    );
    final packPrice = _enteredPackPurchasePrice();
    final enteredPrice = packPrice != null
        ? PackUnitConversion.toBaseUnitPrice(packPrice, unitsPerPack)
        : (_splitCost ?? double.tryParse(_priceController.text) ?? 0);
    final basis = PurchaseLineTotal.resolve(
      enteredQty: enteredQty,
      enteredUnitPrice: enteredPrice,
      buyAsPack: _buyAsPack,
      packUnit: _purchasePackUnit,
      unitsPerPack: unitsPerPack,
      packPurchasePrice: packPrice,
      alternatePurchaseUnit: _alternatePurchaseUnit,
      alternateFactorToStock: _alternateFactorToStock,
    );
    // Show pack pricing whenever pack unit is selected — even if items-in-pack
    // is empty/being typed. Math uses [buyingAsPack] (requires unitsPerPack > 1).
    final showPackPricing = _buyAsPack &&
        (_purchasePackUnit?.trim().isNotEmpty ?? false);
    final buyingAsPack = basis.buyingAsPack;
    final baseQty = basis.baseQty;
    final tax = _splitTax ?? PurchaseLineTotal.invoiceTotal(
      enteredQty: enteredQty,
      enteredUnitPrice: enteredPrice,
      buyAsPack: _buyAsPack,
      packUnit: _purchasePackUnit,
      unitsPerPack: unitsPerPack,
      packPurchasePrice: packPrice,
      alternatePurchaseUnit: _alternatePurchaseUnit,
      alternateFactorToStock: _alternateFactorToStock,
      cgstPercent: _purchaseCgstPercent,
      sgstPercent: _purchaseSgstPercent,
      isInterstate: _isInterstate,
      isGstApplied: _applyGst,
      gstMode: _purchaseGstMode,
      hsnCode: _purchaseHsnCode,
    );
    final packLabel = _purchasePackUnit ?? 'pack';
    final unitLabel = _selectedUnit ?? 'unit';
    final hasProductRates =
        _purchaseCgstPercent > 0 || _purchaseSgstPercent > 0;
    // Keep GST section visible while Apply GST is on even if user clears rates.
    final showGstSection =
        _selectedProduct != null && (_applyGst || hasProductRates);
    final packCost = packPrice ??
        (buyingAsPack
            ? PackUnitConversion.toPackUnitPrice(enteredPrice, unitsPerPack)
            : enteredPrice);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.currency_rupee_rounded, _localizations.pricing),
          const SizedBox(height: 16),
          if (showPackPricing) ...[
            // Master/subunit flow: units-per-master → ₹/master → auto ₹/subunit
            // → sale master + sale subunit.
            Text(
              _localizations.packPricingStepsHint(
                packLabel: packLabel,
                unitLabel: unitLabel,
              ),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 12),
            if (_chainForm.isActive) ...[
              UnitChainFieldsView(
                master: packLabel,
                form: _chainForm,
                localizations: _localizations,
                onChanged: () {
                  _syncBasePurchaseFromPack();
                  _calculateTotal();
                },
              ),
            ] else if (_useNestedPack) ...[
              const SizedBox(height: 8),
              _buildTextField(
                controller: _innerUnitsPerPackController,
                label: _localizations.bottlesPerPackLabel(packLabel),
                hint: '12',
                icon: Icons.grid_view_rounded,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                ),
                onChanged: (_) {
                  _syncBasePurchaseFromPack();
                  _calculateTotal();
                },
              ),
              const SizedBox(height: 12),
              Text(
                _localizations.bottleSizeLabel,
                style: AppTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                  color: AppColors.secondaryText(context),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final opt in const [
                    ('500ml', null),
                    ('1ltr', null),
                    ('custom', null),
                  ])
                    ChoiceChip(
                      label: Text(
                        opt.$1 == '500ml'
                            ? _localizations.bottleSize500ml
                            : opt.$1 == '1ltr'
                                ? _localizations.bottleSize1Ltr
                                : _localizations.bottleSizeCustom,
                      ),
                      selected: _bottleSizeChip == opt.$1,
                      onSelected: (_) {
                        setState(() => _bottleSizeChip = opt.$1);
                        _syncBasePurchaseFromPack();
                        _calculateTotal();
                      },
                      selectedColor: AppColors.action(context),
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                        color: _bottleSizeChip == opt.$1
                            ? AppTheme.white
                            : AppColors.primaryText(context),
                      ),
                      backgroundColor: AppColors.inputFill(context),
                      side: BorderSide(color: AppColors.border(context)),
                    ),
                ],
              ),
              if (_bottleSizeChip == 'custom') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: _buildTextField(
                        controller: _customBottleSizeController,
                        label: _localizations.bottleSizeCustom,
                        hint: '500',
                        icon: Icons.straighten_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) {
                          _syncBasePurchaseFromPack();
                          _calculateTotal();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildChipSelector<String>(
                        label: 'Unit',
                        options: const ['ml', 'Ltr'],
                        selectedValue: _customBottleSizeUnit,
                        onSelected: (u) {
                          setState(() => _customBottleSizeUnit = u);
                          _syncBasePurchaseFromPack();
                          _calculateTotal();
                        },
                        color: AppTheme.toneCyan,
                        icon: Icons.water_drop_outlined,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                () {
                  final nested = _nestedPackFactors();
                  if (nested == null) {
                    return _localizations.nestedPackEnterHint(
                      packLabel: packLabel,
                      innerUnit: _innerUnit,
                    );
                  }
                  return PackUnitConversion.nestedPackHint(
                    packUnit: packLabel,
                    innerUnit: _innerUnit,
                    innerUnitsPerPack: nested.innerCount,
                    baseQtyPerInner: nested.basePerInner,
                    baseUnit: unitLabel,
                    bottleSizeLabel: nested.sizeLabel,
                  );
                }(),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                ),
              ),
            ] else ...[
              _buildTextField(
                controller: _unitsPerPackController,
                label: _localizations.unitsPerPackLabel(
                  unitLabel: unitLabel,
                  packLabel: packLabel,
                  example: PackUnitConversion.unitsPerPackExample(
                    packUnit: _purchasePackUnit,
                    baseUnit: _selectedUnit,
                  ),
                ),
                hint: _localizations.enterUnitsPerPackHint(
                  unitLabel: unitLabel,
                  packLabel: packLabel,
                ),
                icon: Icons.grid_view_rounded,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  _syncBasePurchaseFromPack();
                  _calculateTotal();
                },
              ),
            ],
            const SizedBox(height: 12),
            if (_hasBoughtUnit) ...[
              _buildBoughtPriceField(),
              const SizedBox(height: 12),
            ],
            _buildPriceField(
              controller: _packPurchasePriceController,
              label: _hasBoughtUnit
                  ? _localizations.purchasePricePerUnitAuto(packLabel)
                  : _localizations.purchasePricePerPack(packLabel),
              hint: '0.00',
              readOnly: _hasBoughtUnit,
              onChanged: (_) {
                _syncBasePurchaseFromPack();
                _calculateTotal();
              },
            ),
            const SizedBox(height: 12),
            _buildPriceField(
              controller: _priceController,
              label: _localizations.purchasePricePerUnitAuto(unitLabel),
              hint: '0.00',
              readOnly: true,
            ),
            const SizedBox(height: 8),
            Text(
              buyingAsPack
                  ? _localizations.packBasePurchaseAutoHint(
                      packLabel: packLabel,
                      unitLabel: unitLabel,
                      unitsPerPack: unitsPerPack,
                      packCost: packCost,
                      unitCost: enteredPrice,
                    )
                  : _chainForm.isActive
                  ? _localizations.unitChainEnterAll
                  : (_useNestedPack
                      ? _localizations.nestedPackEnterHint(
                          packLabel: packLabel,
                          innerUnit: _innerUnit,
                        )
                      : _localizations.enterUnitsPerPackHint(
                          unitLabel: unitLabel,
                          packLabel: packLabel,
                        )),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 12),
            PriceFieldGrid(
              children: [
                _buildPriceField(
                  controller: _salesPriceController,
                  label: _localizations.salePricePerPack(packLabel),
                  hint: '0.00',
                ),
                for (final m in _chainForm.middlePrices)
                  _buildPriceField(
                    controller: m.price,
                    label: _localizations.salePricePerPack(m.unit),
                    hint: _chainForm.autoPrice(
                      m.unit,
                      _unitSalesPriceController.text,
                    ),
                  ),
                _buildPriceField(
                  controller: _unitSalesPriceController,
                  label: _localizations.salePricePerUnitLoose(unitLabel),
                  hint: '0.00',
                  onChanged: _chainForm.isActive
                      ? (_) => setState(() {})
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _chainForm.isActive
                  ? _localizations.unitChainSalePriceHint(unitLabel)
                  : _localizations.packSalePricesEnterHint,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ] else ...[
            if (_hasBoughtUnit) ...[
              _splitPair(
                _buildBoughtPriceField(),
                _buildPriceField(
                  controller: _priceController,
                  label: _localizations.purchasePricePerUnitAuto(_soldUnitName),
                  hint: '0.00',
                  readOnly: true,
                ),
              ),
              const SizedBox(height: 12),
              _buildFlatSalePriceField(unitLabel),
            ] else
              Row(
                children: [
                  Expanded(
                    child: _buildPriceField(
                      controller: _priceController,
                      label: _localizations.purchasePricePerUnit(
                        _alternatePurchaseUnit ?? unitLabel,
                      ),
                      hint: '0.00',
                      onChanged: (_) => _calculateTotal(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _buildFlatSalePriceField(unitLabel)),
                ],
              ),
            if (_canSellInExtraUnit) ..._buildExtraSaleUnitFields(),
            if (_alternatePurchaseUnit != null &&
                _alternateFactorToStock > 0) ...[
              const SizedBox(height: 8),
              Text(
                _localizations.alternatePurchaseHint(
                  purchaseUnit: _alternatePurchaseUnit!,
                  stockUnit: unitLabel,
                  factor: _alternateFactorToStock,
                ),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                ),
              ),
            ],
          ],
          if (showGstSection) ...[
            const SizedBox(height: 16),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _localizations.applyGst,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                _purchaseHsnCode != null && _purchaseHsnCode!.isNotEmpty
                    ? 'HSN $_purchaseHsnCode'
                    : _localizations.applyGstHint,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                ),
              ),
              value: _applyGst,
              onChanged: (v) => setState(() {
                _applyGst = v;
                if (!v) _isInterstate = false;
              }),
            ),
            if (_applyGst) ...[
              const SizedBox(height: 8),
              if (showPackPricing) ...[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _localizations.excludeGstToggle,
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    _localizations.excludeGstToggleHint,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  value: PackPurchasePricing.excludeToggleFromGstMode(
                    _purchaseGstMode,
                  ),
                  onChanged: (exclude) {
                    _purchaseGstMode =
                        PackPurchasePricing.gstModeFromExcludeToggle(exclude);
                    _calculateTotal();
                  },
                ),
                Text(
                  _purchaseGstMode == GstMode.includeGst
                      ? _localizations.includingGstPurchaseHint
                      : _localizations.excludingGstPurchaseHint,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ] else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(
                        _localizations.excludingGst,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: _purchaseGstMode == GstMode.excludeGst
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _purchaseGstMode == GstMode.excludeGst,
                      onSelected: (_) => setState(
                        () => _purchaseGstMode = GstMode.excludeGst,
                      ),
                    ),
                    ChoiceChip(
                      label: Text(
                        _localizations.includingGst,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: _purchaseGstMode == GstMode.includeGst
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      selected: _purchaseGstMode == GstMode.includeGst,
                      onSelected: (_) => setState(
                        () => _purchaseGstMode = GstMode.includeGst,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _purchaseGstMode == GstMode.includeGst
                      ? _localizations.includingGstPurchaseHint
                      : _localizations.excludingGstPurchaseHint,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Interstate (IGST)',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: const Text(
                  'Charge combined CGST+SGST as IGST',
                  style: AppTextStyle(fontFamily: 'Poppins', fontSize: 12),
                ),
                value: _isInterstate,
                onChanged: (v) => setState(() {
                  _isInterstate = v;
                  _syncPurchaseGstRateControllers();
                }),
              ),
              if (_isInterstate)
                _buildTextField(
                  controller: _igstPercentController,
                  label: _localizations.igstPercent,
                  hint: '0',
                  icon: Icons.percent_rounded,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _onIgstPercentEdited,
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        controller: _cgstPercentController,
                        label: _localizations.cgstPercent,
                        hint: '0',
                        icon: Icons.percent_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: _onCgstPercentEdited,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildTextField(
                        controller: _sgstPercentController,
                        label: _localizations.sgstPercent,
                        hint: '0',
                        icon: Icons.percent_rounded,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: _onSgstPercentEdited,
                      ),
                    ),
                  ],
                ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _localizations.claimItc,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  _localizations.claimItcHint,
                  style: const AppTextStyle(fontFamily: 'Poppins', fontSize: 12),
                ),
                value: _claimItc,
                onChanged: (v) => setState(() => _claimItc = v),
              ),
            ],
          ],
          const SizedBox(height: 16),
          // Invoice total card (taxable + GST when applied)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.action(context).withValues(alpha: 0.08),
                  AppTheme.green.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.accentSoft(context, 0.2)),
            ),
            child: Column(
              children: [
                if (tax.isGstApplied) ...[
                  _purchaseTaxRow(
                    _localizations.taxableValue,
                    tax.taxableValue,
                  ),
                  if (tax.isInterstate && tax.igstAmount > 0)
                    _purchaseTaxRow(
                      'IGST (${formatGstPercent(tax.igstPercent)}%)',
                      tax.igstAmount,
                    )
                  else ...[
                    if (tax.cgstAmount > 0)
                      _purchaseTaxRow(
                        '${_localizations.cgst} (${formatGstPercent(tax.cgstPercent)}%)',
                        tax.cgstAmount,
                      ),
                    if (tax.sgstAmount > 0)
                      _purchaseTaxRow(
                        '${_localizations.sgst} (${formatGstPercent(tax.sgstPercent)}%)',
                        tax.sgstAmount,
                      ),
                  ],
                  _purchaseTaxRow(_localizations.totalTax, tax.totalTaxAmount),
                  const SizedBox(height: 8),
                  Divider(color: AppColors.border(context)),
                  const SizedBox(height: 8),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.accentSoft(context, 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.receipt_long_rounded,
                            color: AppColors.accent(context),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tax.isGstApplied
                                  ? 'Invoice total'
                                  : _localizations.totalAmount,
                              style: AppTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                fontFamily: 'Poppins',
                                color: AppColors.mutedText(context),
                              ),
                            ),
                            Text(
                              _hasBoughtUnit
                                  ? '${Qty.formatDisplay(_boughtQty ?? 0)} $_boughtUnit × ${MoneyFormat.rupee(_boughtPrice)}/$_boughtUnit'
                                        '\n= ${Qty.formatDisplay(baseQty)} $unitLabel stock'
                                  : buyingAsPack
                                  ? '${_formatQty(enteredQty)} $packLabel × $unitsPerPack $unitLabel × ${MoneyFormat.rupee(enteredPrice)}/$unitLabel'
                                        '\n= ${_formatQty(baseQty)} $unitLabel stock'
                                  : '${_formatQty(enteredQty)} ${_alternatePurchaseUnit ?? unitLabel} × ${MoneyFormat.rupee(enteredPrice)}/${_alternatePurchaseUnit ?? unitLabel}',
                              style: AppTextStyle(
                                fontSize: 11,
                                fontFamily: 'Poppins',
                                color: AppColors.mutedText(context),
                              ),
                            ),
                          ],
                        )),
                      ],
                    )),
                    const SizedBox(width: 8),
                    Text(
                      MoneyFormat.rupee(tax.totalAmount),
                      style: AppTextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Poppins',
                        color: AppColors.accent(context),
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

  Widget _buildBoughtPriceField() => _buildPriceField(
    controller: _boughtPriceController,
    label: _localizations.purchasePricePerUnit(_boughtUnit!),
    hint: '0.00',
    onChanged: (_) => setState(_syncSplitUnits),
  );

  Widget _buildFlatSalePriceField(String unitLabel) => _buildPriceField(
    controller: _salesPriceController,
    label: _localizations.salePricePerUnit(unitLabel),
    hint: '0.00',
    // The second unit shows this price for its own size.
    onChanged: _extraSaleUnit == null ? null : (_) => _calculateTotal(),
  );

  Widget _purchaseTaxRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
            MoneyFormat.rupee(amount),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(context),
            ),
          ),
        ],
      ),
    );
  }

  String _formatQty(double qty) {
    if (qty == qty.roundToDouble()) return qty.toInt().toString();
    return qty.toStringAsFixed(2);
  }

  // Price field widget
  Widget _buildPriceField({
    required TextEditingController controller,
    required String label,
    required String hint,
    Function(String)? onChanged,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: readOnly ? null : onChanged,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            fontSize: 15,
            color: readOnly
                ? AppColors.mutedText(context)
                : AppColors.primaryText(context),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: AppColors.mutedText(context)),
            prefixText: '₹ ',
            prefixStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.secondaryText(context),
              fontSize: 15,
            ),
            filled: true,
            fillColor: readOnly
                ? AppColors.inputFill(context).withValues(alpha: 0.7)
                : AppColors.inputFill(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: AppColors.action(context),
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
          ),
        ),
      ],
    );
  }
}

// Sticky header delegate for pinned sections
class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({required this.child, this.height = 90});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: height, width: double.infinity, child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return child != oldDelegate.child || height != oldDelegate.height;
  }
}
