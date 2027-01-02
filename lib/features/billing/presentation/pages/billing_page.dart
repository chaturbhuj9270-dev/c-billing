import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_scan_sheet.dart';
import 'package:c_billing/features/billing/domain/utils/bill_barcode.dart';
import 'package:c_billing/core/access/app_module.dart';
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/core/database/local_import.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/sync_bootstrap.dart';
import 'package:c_billing/features/billing/data/repositories/firebase_bill_repository.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/billing/domain/entities/employee_token_settings.dart';
import 'package:c_billing/features/billing/domain/utils/billing_product_ranking.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/domain/utils/sale_price_policy.dart';
import 'package:c_billing/core/printing/printing.dart';
import 'package:c_billing/core/gst/gst_utils.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/customer/data/repositories/customer_repository.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/billing/presentation/pages/bill_settings_page.dart';
import 'package:c_billing/features/billing/presentation/pages/bill_report_settings_page.dart';
import 'package:c_billing/core/services/gst_mode_resolver.dart';
import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/customer/data/services/customer_sync_service.dart';
import 'package:c_billing/features/customer/data/services/customer_transaction_sync_service.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:c_billing/features/product/data/services/product_sync_service.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/core/services/barcode_service.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/features/employee/data/repositories/employee_repository.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/entities/customer_entity.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/dashboard/data/repositories/dashboard_offline_repository.dart';
import 'package:c_billing/features/billing/presentation/pages/bills_list_page.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/enhanced_product_page.dart';
import 'package:c_billing/features/supplier/presentation/pages/enhanced_supplier_page.dart';
import 'package:c_billing/features/company/presentation/pages/enhanced_company_page.dart';
import 'package:c_billing/features/purchase_return/presentation/pages/purchase_return_screen.dart';
import 'package:c_billing/features/event_order/presentation/pages/event_order_list_page.dart';
import 'package:c_billing/features/dashboard/data/models/dashboard_data.dart';
import 'package:c_billing/core/printing/bill_pdf_source.dart';
import 'package:c_billing/features/billing/presentation/bill_pdf_preview.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/barcode_generator_page.dart';
import 'package:c_billing/features/customer/presentation/pages/enhanced_customer_page.dart';
import 'package:c_billing/features/quotation/presentation/pages/quotation_list_page.dart';
import 'package:c_billing/features/dashboard/presentation/pages/web_shell.dart';
import 'package:c_billing/features/billing/presentation/widgets/barcode_scanner_sheet.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_add_items_widgets.dart';
import 'package:c_billing/features/billing/domain/utils/billing_stock_availability.dart';
import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:c_billing/features/billing/domain/utils/bill_processable_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_replacement.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_replacement_summary.dart';
import 'package:c_billing/features/billing/domain/utils/pharmacy_stock_policy.dart';
import 'package:c_billing/features/billing/domain/utils/medical_storage_location.dart';
import 'package:c_billing/core/printing/pharmacy_print_columns.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_items_desktop_table.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:c_billing/features/billing/offline/held_bill_store.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/web_page_heading.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/app_motion.dart';

class BillingPage extends StatefulWidget {
  final bool isEmbedded;

  /// Products coming back while new ones are billed (opened from an invoice).
  final BillReplacement? replacement;

  /// Buttons beside the page title in the web and desktop app.
  final List<Widget> Function()? headingTools;

  const BillingPage({
    super.key,
    this.isEmbedded = false,
    this.replacement,
    this.headingTools,
  });

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  late FirebaseFirestore _firestore;
  late ShopRepository _shopRepository;
  late FirebaseCustomerRepository _customerRepository;
  late AppLocalizations _localizations;

  // Real-time local stream subscriptions
  StreamSubscription<void>? _productStreamSubscription;
  StreamSubscription<List<CustomerEntity>>? _customerStreamSubscription;
  StreamSubscription<List<EventOrderEntity>>? _eventPendingSubscription;
  StreamSubscription<void>? _billSettingsSubscription;
  List<CustomerEntity> _watchedCustomers = [];
  Map<String, double> _eventPendingByCustomer = {};

  // Printing services
  final _printerService = PosPrinterService();

  final _customerNameController = TextEditingController();
  final _customerContactController = TextEditingController();
  final _notesController = TextEditingController();
  final _discountController = TextEditingController();
  final _receivedAmountController = TextEditingController();

  final List<BillItem> _billItems = [];

  /// Other service charges (description + amount) — not inventory items.
  final List<BillServiceCharge> _serviceCharges = [];
  List<Product> _products = [];
  List<Product> _allProducts =
      []; // All products including zero-stock (for code lookup)
  bool _isLoading = false;
  bool _isSavingBill = false;
  bool _productsLoadInFlight = false;
  bool _productsReloadQueued = false;

  // Discount state
  bool _isPercentageDiscount = true;
  double _discountValue = 0.0;

  // Extra charges (labour / service / etc.)
  bool _extraChargesEnabled = false;
  final List<_ExtraChargeDraft> _extraChargeDrafts = [];

  // Payment state
  double _receivedAmount = 0.0;
  // True while the typed received amount was above the bill total (it is capped)
  bool _receivedExceedsTotal = false;
  bool _isFullPayment = true;
  PaymentMode _billPaymentMode = PaymentMode.cash;

  /// Mobile layout: customer starts expanded; collapses once items are on the bill.
  bool _customerSectionExpanded = true;

  /// Mobile layout: charges / discount / GST / payment details stay collapsed by default.
  bool _billOptionsExpanded = false;

  Map<String, dynamic>? _selectedCustomer;
  List<Map<String, dynamic>> _customers = [];

  // Quick add by index number / barcode (USB wedge scanners type into this field)
  final _indexNoController = TextEditingController();
  final _indexNoFocusNode = FocusNode();
  final _receivedAmountFocusNode = FocusNode();
  final _receivedInputsKey = GlobalKey();
  bool _addItemsSearchHovered = false;

  // Desktop: cash handed over. Only shows the change, never saved.
  final _cashTenderedController = TextEditingController();
  bool _desktopDiscountOpen = false;
  Timer? _debounceTimer;
  Map<int, Product> _productByIndexNo = {};
  Map<String, Product> _productByBarcode = {};
  bool _isResolvingScan = false;

  // FIFO batch data for billing
  List<PurchaseBatchEntity> _availableBatches = [];

  /// Recent bills per product name: best sellers lead the search.
  Map<String, int> _productBillCounts = const {};

  // Customer loading state
  bool _isLoadingCustomers = false;

  // Customer phone search debounce
  Timer? _phoneSearchDebounceTimer;
  bool _isSearchingCustomer = false;
  String? _autoFoundCustomerName;
  bool _hasPhoneText = false;
  bool _showAddCustomerPrompt = false;

  // Bill settings
  bool _showCustomerOnBill = true;
  bool _generateBillViaContact = false;
  bool _enableEmployeeToken = false;
  double _employeeTokenAmount = EmployeeTokenSettings.defaults.amount;
  double _employeeTokenQty = EmployeeTokenSettings.defaults.tokenQty;
  bool _enableHoldBill = false;
  int _heldBillCount = 0;

  /// Replacement being billed; null for a normal bill.
  BillReplacement? _replacement;
  bool _replacementReturnSaved = false;
  double _returnCredit = 0;
  final _employeeRepo = EmployeeRepository();
  // Per-line employee token inputs (keyed by bill item productId).
  final Map<String, TextEditingController> _itemTokenControllers = {};
  final Map<String, FocusNode> _itemTokenFocusNodes = {};
  final Map<String, String?> _itemTokenNames = {};

  // Quick Stats data
  final DashboardOfflineRepository _dashboardRepo =
      DashboardOfflineRepository.instance;
  DashboardData? _quickStatsData;
  bool _isLoadingQuickStats = false;
  bool _showQuickStats = false;

  // GST/Tax settings
  BillTaxSettings _taxSettings = BillTaxSettings.defaultSettings;
  GstMode _gstMode = GstMode.noGst;
  bool _userOverrodeGstMode = false;

  // Product master tax present on any line that still has GST applied
  bool get _hasItemLevelTax => _billItems.any(
    (i) => i.effectiveCgstPercent > 0 || i.effectiveSgstPercent > 0,
  );

  // GST / Other charges only when turned on in Bill Settings.
  bool get _showGstOnBill => _taxSettings.gstFeatureEnabled;
  bool get _showExtraChargesOnBill => _taxSettings.enableExtraCharges;

  /// Shop GSTIN for place-of-supply / interstate detection (loaded with shop).
  String? _shopGstin;

  /// Composition dealers file CMP-08 — never charge GST on billing invoices.
  bool _isCompositionDealer = false;

  /// Medical shop mode (Shop Details). Default false → general-shop behaviour.
  bool _isPharmacy = false;
  final _patientNameController = TextEditingController();
  final _doctorNameController = TextEditingController();
  final _rxNumberController = TextEditingController();

  bool get _isInterstateSupply {
    if (_taxSettings.enableIgst) return true;
    final customerGstin =
        (_selectedCustomer?['gstin'] as String?) ??
        (_selectedCustomer?['gst'] as String?);
    return GstUtils.isInterstate(
          shopGstin: _shopGstin,
          customerGstin: customerGstin,
        ) ==
        true;
  }

  // Prefer per-product rates from purchase; fall back to flat Bill Settings rates.
  // Never apply GST unless Bill Settings has GST enabled.
  // Composition shops: force zero GST on the bill (no full CMP-08 engine here).
  TaxBreakdown? get _taxBreakdown {
    if (_isCompositionDealer) return null;
    if (!_showGstOnBill || _gstMode == GstMode.noGst) return null;
    final interstate = _isInterstateSupply;

    if (_hasItemLevelTax) {
      final breakdown = BillTaxSettings.fromItemTaxes(
        items: _billItems
            .map(
              (i) => (
                subtotal: i.subtotal,
                cgstPercent: i.effectiveCgstPercent,
                sgstPercent: i.effectiveSgstPercent,
              ),
            )
            .toList(),
        discountAmount: _discountAmount,
        gstMode: _gstMode,
        forceIgst: interstate,
        otherTaxPercent: _taxSettings.enableOtherTax
            ? _taxSettings.otherTaxPercent
            : 0,
        otherTaxName: _taxSettings.otherTaxName,
      );
      return breakdown.hasAnyTax ? breakdown : null;
    }

    // Tax on post-discount taxable value (matches item-level + final amount).
    final taxableBase = (_totalAmount - _discountAmount).clamp(
      0.0,
      double.infinity,
    );

    // Flat rates: for interstate, treat settings as IGST (cgst+sgst or igst %)
    if (interstate) {
      final igstRate = _taxSettings.enableIgst
          ? _taxSettings.effectiveIgstPercent
          : (_taxSettings.cgstPercent + _taxSettings.sgstPercent);
      if (igstRate <= 0 && !_taxSettings.enableOtherTax) return null;
      final interstateSettings = BillTaxSettings(
        enableIgst: igstRate > 0,
        igstPercent: igstRate,
        enableOtherTax: _taxSettings.enableOtherTax,
        otherTaxName: _taxSettings.otherTaxName,
        otherTaxPercent: _taxSettings.otherTaxPercent,
        defaultIncludeTax: _taxSettings.defaultIncludeTax,
      );
      if (!interstateSettings.hasAnyTaxEnabled) return null;
      return interstateSettings.calculateTax(
        subtotal: taxableBase,
        gstMode: _gstMode,
      );
    }

    if (!_taxSettings.hasAnyTaxEnabled) return null;
    return _taxSettings.calculateTax(subtotal: taxableBase, gstMode: _gstMode);
  }

  // When a purchased product carries CGST/SGST, auto-enable sale tax only if GST is on in Bill Settings.
  // Precedence: manual bill toggle > product override > shop default.
  void _ensureGstModeForProductTax({
    required double cgstPercent,
    required double sgstPercent,
    bool? saleTaxInclusive,
  }) {
    if (_isCompositionDealer) return;
    if (!_showGstOnBill) return;
    if (_userOverrodeGstMode) return;
    if (cgstPercent <= 0 && sgstPercent <= 0) return;
    if (_gstMode != GstMode.noGst && saleTaxInclusive == null) return;
    _gstMode = GstModeResolver.resolveSaleMode(
      productInclusive: saleTaxInclusive,
      shopDefaultInclusive: _taxSettings.defaultIncludeTax,
    );
  }

  @override
  void initState() {
    super.initState();
    _firestore = FirebaseFirestore.instance;
    _shopRepository = ShopRepository(firestore: _firestore);
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );

    // Listen for language changes
    LanguageService.instance.addListener(_onLanguageChanged);

    // Initialize customer repository (used for contact lookup)
    _customerRepository = FirebaseCustomerRepository(firestore: _firestore);

    _startReplacement();

    // Listen for customer phone number changes
    _customerContactController.addListener(_onPhoneNumberChanged);
    _indexNoFocusNode.addListener(_onAddItemsFocusChanged);

    // Setup real-time local streams for instant data updates
    _setupProductStream();
    _setupCustomerStream();

    // Listen for bill settings changes from settings page
    _billSettingsSubscription = DashboardRefreshService
        .instance
        .onBillSettingsChanged
        .listen((_) {
          if (mounted) _loadBillSettings();
        });

    _loadBillSettings();
  }

  bool _sectionShown = false;

  /// A USB scanner types into the search box as soon as Billing is opened.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_sectionShown && _desktopBill) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent != false) {
          _indexNoFocusNode.requestFocus();
        }
      });
    }
    _sectionShown = shown;
  }

  Future<void> _loadBillSettings() async {
    unawaited(BillPdfSource.warmUp());
    await GstSettingsService.instance.init();
    final prefs = await SharedPreferences.getInstance();
    final taxSettings = (await BillTaxSettings.load()).copyWith(
      defaultIncludeTax: GstSettingsService.instance.defaultSaleTaxInclusive,
    );
    try {
      final shop = await _shopRepository.getShopDetails();
      unawaited(BillPdfSource.warmUp(shop));
      _shopGstin = shop.gstNumber;
      _isCompositionDealer = shop.isCompositionDealer;
      _isPharmacy = shop.isPharmacy;
    } catch (_) {
      // Keep previous shop GSTIN / composition / pharmacy flags if offline
    }
    if (!mounted) return;
    final clearExtra = !taxSettings.enableExtraCharges;
    final tokenSettings = await EmployeeTokenSettings.load();
    final tokenOn = tokenSettings.enabled;
    setState(() {
      _showCustomerOnBill = prefs.getBool('bill_show_customer_details') ?? true;
      _generateBillViaContact =
          prefs.getBool('bill_generate_via_contact') ?? false;
      _enableEmployeeToken = tokenOn;
      _employeeTokenAmount = tokenSettings.amount;
      _employeeTokenQty = tokenSettings.tokenQty;
      // A held cart would lose the return credit.
      _enableHoldBill =
          widget.replacement == null &&
          (prefs.getBool('bill_enable_hold') ?? false);
      _taxSettings = taxSettings;
      _gstMode = _isCompositionDealer
          ? GstMode.noGst
          : (taxSettings.gstFeatureEnabled
                ? taxSettings.defaultGstMode
                : GstMode.noGst);
      if (clearExtra) {
        _extraChargesEnabled = false;
      }
      if (!tokenOn && _billItems.isNotEmpty) {
        for (var i = 0; i < _billItems.length; i++) {
          if (_billItems[i].employeeToken != null) {
            _billItems[i] = _billItems[i].copyWith(employeeToken: null);
          }
        }
        _itemTokenNames.clear();
      }
    });
    if (clearExtra) {
      _disposeExtraChargeDrafts();
    }
    if (!tokenOn) {
      _disposeItemTokenInputs();
    }
    await _refreshHeldBillCount();
  }

  Future<void> _refreshHeldBillCount() async {
    final n = await HeldBillStore.count();
    if (mounted) setState(() => _heldBillCount = n);
  }

  TextEditingController _tokenControllerFor(String productId, int? token) {
    final existing = _itemTokenControllers[productId];
    if (existing != null) return existing;
    final ctrl = TextEditingController(
      text: (token != null && token > 0) ? '$token' : '',
    );
    _itemTokenControllers[productId] = ctrl;
    return ctrl;
  }

  FocusNode _tokenFocusFor(String productId) {
    return _itemTokenFocusNodes.putIfAbsent(productId, FocusNode.new);
  }

  void _disposeItemTokenInputs([String? productId]) {
    if (productId != null) {
      _itemTokenControllers.remove(productId)?.dispose();
      _itemTokenFocusNodes.remove(productId)?.dispose();
      _itemTokenNames.remove(productId);
      return;
    }
    for (final c in _itemTokenControllers.values) {
      c.dispose();
    }
    for (final f in _itemTokenFocusNodes.values) {
      f.dispose();
    }
    _itemTokenControllers.clear();
    _itemTokenFocusNodes.clear();
    _itemTokenNames.clear();
  }

  Future<void> _onItemTokenChanged(int index, String productId) async {
    if (index < 0 || index >= _billItems.length) return;
    final raw = _itemTokenControllers[productId]?.text.trim() ?? '';
    if (raw.isEmpty) {
      setState(() {
        _billItems[index] = _billItems[index].copyWith(
          clearEmployeeToken: true,
        );
        _itemTokenNames[productId] = null;
      });
      return;
    }
    final token = int.tryParse(raw);
    if (token == null || token <= 0) {
      setState(() => _itemTokenNames[productId] = null);
      return;
    }
    setState(() {
      _billItems[index] = _billItems[index].copyWith(employeeToken: token);
    });
    final emp = await _employeeRepo.findByToken(token);
    if (!mounted) return;
    if (_itemTokenControllers[productId]?.text.trim() != raw) return;
    setState(() => _itemTokenNames[productId] = emp?.displayName);
  }

  // After adding a product: focus that line's token if empty (only when enabled in Bill Settings).
  void _focusAfterProductAdded([String? productId]) {
    final id =
        productId ?? (_billItems.isNotEmpty ? _billItems.last.productId : null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || id == null) return;
      if (!_enableEmployeeToken) {
        _indexNoFocusNode.requestFocus();
        return;
      }
      BillItem? item;
      for (final i in _billItems) {
        if (i.productId == id) {
          item = i;
          break;
        }
      }
      if (item == null ||
          item.employeeToken == null ||
          item.employeeToken! <= 0) {
        _tokenFocusFor(id).requestFocus();
      } else {
        _indexNoFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _productStreamSubscription?.cancel();
    _customerStreamSubscription?.cancel();
    _eventPendingSubscription?.cancel();
    _billSettingsSubscription?.cancel();
    LanguageService.instance.removeListener(_onLanguageChanged);
    _debounceTimer?.cancel();
    _phoneSearchDebounceTimer?.cancel();
    _customerContactController.removeListener(_onPhoneNumberChanged);
    _indexNoFocusNode.removeListener(_onAddItemsFocusChanged);
    _disposeItemTokenInputs();
    _indexNoController.dispose();
    _indexNoFocusNode.dispose();
    _receivedAmountFocusNode.dispose();
    _customerNameController.dispose();
    _customerContactController.dispose();
    _patientNameController.dispose();
    _doctorNameController.dispose();
    _rxNumberController.dispose();
    _notesController.dispose();
    _discountController.dispose();
    _receivedAmountController.dispose();
    _cashTenderedController.dispose();
    _disposeExtraChargeDrafts();
    _printerService.dispose();
    super.dispose();
  }

  void _disposeExtraChargeDrafts() {
    for (final draft in _extraChargeDrafts) {
      draft.dispose();
    }
    _extraChargeDrafts.clear();
  }

  List<BillExtraCharge> get _validExtraCharges {
    if (!_showExtraChargesOnBill || !_extraChargesEnabled) return const [];
    return _extraChargeDrafts
        .map((d) => d.toCharge())
        .where((c) => c.isValid)
        .toList();
  }

  double get _extraChargesTotal =>
      _validExtraCharges.fold(0.0, (total, c) => total + c.amount);

  void _addExtraChargeRow() {
    setState(() {
      _extraChargeDrafts.add(_ExtraChargeDraft());
    });
  }

  void _removeExtraChargeRow(String id) {
    setState(() {
      final idx = _extraChargeDrafts.indexWhere((d) => d.id == id);
      if (idx >= 0) {
        _extraChargeDrafts[idx].dispose();
        _extraChargeDrafts.removeAt(idx);
      }
    });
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

  void _onAddItemsFocusChanged() {
    if (mounted) setState(() {});
  }

  // Setup real-time product stream from the local database - auto-refreshes on any product/stock change
  void _setupProductStream() {
    _productStreamSubscription = ProductOfflineController.instance
        .productChanges
        .listen((_) {
          if (!mounted) return;
          _loadProducts(showLoader: false);
        }, onError: (e) => debugPrint('[Billing] Product stream error: $e'));
    // First load; the stream above only tells about later changes.
    // Best sellers only order the product list, so the stock comes first.
    unawaited(_loadProducts().then((_) => _loadProductBillCounts()));
  }

  // Setup real-time customer stream from the local database - auto-refreshes on any customer change
  void _setupCustomerStream() {
    _customerStreamSubscription = CustomerOfflineController.instance
        .watchAllCustomers()
        .listen((entities) {
          _watchedCustomers = entities;
          _publishBillingCustomers();
        }, onError: (e) => debugPrint('[Billing] Customer stream error: $e'));
    _eventPendingSubscription = EventOrderOfflineController.instance
        .watchAllEventOrders()
        .listen(
          (orders) {
            final pending = <String, double>{};
            for (final order in orders) {
              if (order.status == OrderStatus.cancelled.index ||
                  order.status == OrderStatus.convertedToBill.index) {
                continue;
              }
              final customerId = order.customerId;
              if (customerId == null || customerId.isEmpty) continue;
              pending[customerId] =
                  (pending[customerId] ?? 0) + order.remainingAmount;
            }
            _eventPendingByCustomer = pending;
            _publishBillingCustomers();
          },
          onError: (e) =>
              debugPrint('[Billing] Event pending stream error: $e'),
        );
  }

  void _publishBillingCustomers() {
    if (!mounted || _watchedCustomers.isEmpty) return;
    final customers = _watchedCustomers.map((entity) {
      final nameParts = entity.name.split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts.first : '';
      final lastName = nameParts.length > 1
          ? nameParts.sublist(1).join(' ')
          : '';
      final eventDue =
          (_eventPendingByCustomer[entity.serverId ?? ''] ?? 0) +
          (_eventPendingByCustomer['local_${entity.id}'] ?? 0);
      return <String, dynamic>{
        'id': entity.serverId ?? 'local_${entity.id}',
        'localId': entity.id,
        'firstName': firstName,
        'lastName': lastName,
        'contact': entity.mobile,
        'fullName': entity.name,
        'pendingBalance': entity.currentPendingAmount + eventDue,
        'totalPurchases': entity.totalPurchases,
        // Legacy GSTIN (no form UI) so interstate / place-of-supply still works.
        'gstin': entity.gstin ?? '',
      };
    }).toList();
    setState(() {
      _customers = customers;
      _isLoadingCustomers = false;
      final selectedId = _selectedCustomer?['id'];
      if (selectedId != null) {
        for (final customer in customers) {
          if (customer['id'] == selectedId) {
            _selectedCustomer = customer;
            break;
          }
        }
      }
    });
  }

  Future<void> _loadProductBillCounts() async {
    try {
      _productBillCounts = await BillOfflineController.instance
          .getBillCountsByProductName(
            DateTime.now().subtract(BillingProductRanking.window),
          );
    } catch (e) {
      // Only the order of the product list depends on this.
      debugPrint('[BillingPage] Best sellers not loaded: $e');
    }
  }

  Future<void> _loadProducts({bool showLoader = true}) async {
    // Stream + init can call this together; a second call must not leave the
    // first hang with _isLoading stuck true forever.
    if (_productsLoadInFlight) {
      _productsReloadQueued = true;
      return;
    }
    _productsLoadInFlight = true;
    try {
      if (showLoader && mounted) setState(() => _isLoading = true);

      // Use offline-first controller to get products with stock > 0
      var allProducts = await ProductOfflineController.instance
          .getAllProducts()
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              debugPrint('[BillingPage] getAllProducts timed out');
              return <ProductEntity>[];
            },
          );

      // Never block the billing UI on a full Firebase pull. Post-login sync
      // (and the product stream) will refill when data arrives.
      if (allProducts.isEmpty && !SyncBootstrap.isSyncing) {
        debugPrint(
          '[BillingPage] No local products — background sync, UI continues',
        );
        unawaited(
          SyncBootstrap.loadStockAndProducts()
              .timeout(
                const Duration(seconds: 25),
                onTimeout: () {
                  debugPrint('[BillingPage] Background product sync timed out');
                  return ProductSyncResult(
                    success: false,
                    errorMessage: 'timeout',
                    duration: const Duration(seconds: 25),
                  );
                },
              )
              .catchError((e) {
                debugPrint('[BillingPage] Background product sync failed: $e');
                return ProductSyncResult(
                  success: false,
                  errorMessage: e.toString(),
                  duration: Duration.zero,
                );
              }),
        );
      }

      // Map all products (including zero-stock) for product code lookup
      final allMappedProducts = allProducts
          .map((entity) => Product.fromProductEntity(entity))
          .toList();

      // Filter products with available stock for display
      final availableProducts = allMappedProducts
          .where((p) => p.currentStock > 0)
          .toList();

      // Load FIFO batch data for billing
      final batches = await PurchaseBatchOfflineController.instance
          .getAllBatches(includeConsumed: false)
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              debugPrint('[BillingPage] getAllBatches timed out');
              return <PurchaseBatchEntity>[];
            },
          );

      debugPrint(
        '[BillingPage] Total products: ${allProducts.length}, with stock > 0: ${availableProducts.length}, batches: ${batches.length}',
      );

      if (mounted) {
        setState(() {
          _allProducts = allMappedProducts;
          _products = availableProducts;
          _availableBatches =
              batches.where((b) => b.quantityRemaining > 0).toList()..sort(
                (a, b) => a.purchaseDate.compareTo(b.purchaseDate),
              ); // FIFO order
          // Build index + barcode lookup maps from ALL products so code/barcode search works even when currentStock=0 but batches have stock
          _productByIndexNo = {
            for (final product in allMappedProducts)
              if (product.indexNo > 0) product.indexNo: product,
          };
          _productByBarcode = {};
          for (final product in allMappedProducts) {
            final code = (product.barcode ?? '').trim();
            if (code.isEmpty) continue;
            _productByBarcode[code] = product;
            _productByBarcode[code.toLowerCase()] = product;
          }
        });
      }
    } catch (e) {
      debugPrint('[BillingPage] Error loading products: $e');
      if (mounted) {
        _showSnackbar(
          '${_localizations.errorLoadingProducts}: $e',
          isError: true,
        );
      }
    } finally {
      _productsLoadInFlight = false;
      if (mounted && showLoader) {
        setState(() => _isLoading = false);
      }
      if (_productsReloadQueued && mounted) {
        _productsReloadQueued = false;
        unawaited(_loadProducts(showLoader: false));
      }
    }
  }

  Future<void> _loadCustomers() async {
    if (!mounted) return;
    setState(() => _isLoadingCustomers = true);

    try {
      // Step 1: Load from local DB first (instant)
      final localCustomers = await CustomerOfflineController.instance
          .getAllCustomers();
      if (localCustomers.isNotEmpty && mounted) {
        setState(() {
          _customers = localCustomers.map((entity) {
            // Parse name parts from entity.name
            final nameParts = entity.name.split(' ');
            final firstName = nameParts.isNotEmpty ? nameParts.first : '';
            final lastName = nameParts.length > 1
                ? nameParts.sublist(1).join(' ')
                : '';
            return {
              'id': entity.serverId ?? 'local_${entity.id}',
              'localId': entity.id,
              'firstName': firstName,
              'lastName': lastName,
              'contact': entity.mobile,
              'fullName': entity.name,
              'pendingBalance': entity.currentPendingAmount,
              'totalPurchases': entity.totalPurchases,
            };
          }).toList();
        });
        debugPrint(
          '[Billing] Loaded ${localCustomers.length} customers from the local database',
        );
      }

      // Step 2: Only a device without customers asks Firebase. Reading the
      // whole collection is billed per customer, and the sync keeps the local
      // list current.
      if (localCustomers.isNotEmpty) return;
      try {
        final billRepo = FirebaseBillRepository(firestore: _firestore);
        final snapshot = await _firestore
            .collection('users')
            .doc(billRepo.userId)
            .collection('customers')
            .get();

        final firebaseCustomers = snapshot.docs
            .where((doc) {
              final data = doc.data();
              final isActive = data['isActive'];
              return isActive != false;
            })
            .map((doc) {
              final data = doc.data();
              return {
                'id': doc.id,
                'firstName': data['firstName'] ?? '',
                'lastName': data['lastName'] ?? '',
                'contact': data['contact'] ?? '',
                'fullName':
                    '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'
                        .trim(),
                'pendingBalance':
                    ((data['currentPendingAmount'] ??
                                data['pendingBalance'] ??
                                0)
                            as num)
                        .toDouble(),
                'totalPurchases': ((data['totalPurchaseAmount'] ?? 0) as num)
                    .toDouble(),
              };
            })
            .toList();

        if (firebaseCustomers.isNotEmpty && mounted) {
          setState(() {
            _customers = firebaseCustomers;
          });
          debugPrint(
            '[Billing] Loaded ${firebaseCustomers.length} customers from Firebase',
          );
        }
      } catch (e) {
        debugPrint(
          '[Billing] Firebase customer fetch failed (using local): $e',
        );
      }
    } catch (e) {
      debugPrint('[Billing] Error loading customers: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingCustomers = false);
      }
    }
  }

  // Listener for phone number changes - implements debounced search
  void _onPhoneNumberChanged() {
    if (!mounted) return;
    final phoneNumber = _customerContactController.text.trim();

    // Cancel previous timer
    _phoneSearchDebounceTimer?.cancel();

    // Update phone text state
    setState(() {
      _hasPhoneText = phoneNumber.isNotEmpty;
    });

    // Clear auto-found customer name if phone number is cleared
    if (phoneNumber.isEmpty) {
      setState(() {
        _autoFoundCustomerName = null;
        _selectedCustomer = null;
        _showAddCustomerPrompt = false;
      });
      return;
    }

    // Validate phone number length (exactly 10 digits for search)
    if (phoneNumber.length < 10) {
      setState(() {
        _autoFoundCustomerName = null;
        _showAddCustomerPrompt = false;
      });
      return;
    }

    // Start new debounce timer (500ms)
    _phoneSearchDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      _searchCustomerByPhone(phoneNumber);
    });
  }

  /// Latest phone lookup; answers from older or timed-out ones are ignored.
  int _customerSearchId = 0;

  // Search for customer by phone number using local _customers list
  Future<void> _searchCustomerByPhone(String phoneNumber) async {
    if (!mounted) return;
    final searchId = ++_customerSearchId;

    setState(() {
      _isSearchingCustomer = true;
      _autoFoundCustomerName = null;
    });

    try {
      // Normalize phone number - remove spaces, dashes, and country code for comparison
      final normalizedPhone = phoneNumber.replaceAll(
        RegExp(r'[\s\-\(\)\+]'),
        '',
      );
      final last10Digits = normalizedPhone.length >= 10
          ? normalizedPhone.substring(normalizedPhone.length - 10)
          : normalizedPhone;

      // Search through local _customers list (already loaded from Firestore)
      Map<String, dynamic>? foundCustomer;

      for (final c in _customers) {
        final customerContact = (c['contact'] ?? '').toString();

        // Try exact match first
        if (customerContact == phoneNumber) {
          foundCustomer = c;
          break;
        }

        // Try normalized match (last 10 digits)
        final customerNormalized = customerContact.replaceAll(
          RegExp(r'[\s\-\(\)\+]'),
          '',
        );
        if (customerNormalized.length >= 10 && last10Digits.length >= 10) {
          final customerLast10 = customerNormalized.substring(
            customerNormalized.length - 10,
          );
          if (customerLast10 == last10Digits) {
            foundCustomer = c;
            break;
          }
        }
      }

      // If not found locally, try Firestore repository as fallback
      if (foundCustomer == null) {
        try {
          final customer = await _customerRepository.getCustomerByContact(
            phoneNumber,
          );
          if (customer != null) {
            foundCustomer = {
              'id': customer.id,
              'firstName': customer.firstName,
              'lastName': customer.lastName,
              'contact': customer.contact,
              'fullName': '${customer.firstName} ${customer.lastName}'.trim(),
            };
          }
        } catch (e) {
          debugPrint('[DEBUG] Firestore customer search fallback failed: $e');
        }
      }

      if (!mounted || searchId != _customerSearchId) return;
      // The phone was edited or the bill cleared while searching.
      if (_customerContactController.text.trim() != phoneNumber) {
        setState(() => _isSearchingCustomer = false);
        return;
      }

      if (foundCustomer != null) {
        // Ensure fullName is populated
        final fullName =
            foundCustomer['fullName'] ??
            '${foundCustomer['firstName'] ?? ''} ${foundCustomer['lastName'] ?? ''}'
                .trim();

        // Customer found - auto-attach to bill
        setState(() {
          _selectedCustomer = {
            'id': foundCustomer!['id'],
            'firstName': foundCustomer['firstName'] ?? '',
            'lastName': foundCustomer['lastName'] ?? '',
            'contact': foundCustomer['contact'] ?? '',
            'fullName': fullName,
            'gstin': foundCustomer['gstin'] ?? foundCustomer['gst'],
          };
          _autoFoundCustomerName = fullName;
          _customerNameController.text = fullName;
          _isSearchingCustomer = false;
        });

        _showSnackbar('Customer found: $fullName', isError: false);
      } else {
        // Customer not found - show "Add Customer?" prompt (never auto-create)
        setState(() {
          _isSearchingCustomer = false;
          _autoFoundCustomerName = null;
          _showAddCustomerPrompt = true;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSearchingCustomer = false;
        _showAddCustomerPrompt = false;
      });

      debugPrint('[DEBUG] Error searching customer: $e');
    }
  }

  // Show dialog to add new customer with optional phone number
  void _showAddCustomerDialog(String phoneNumber) {
    final firstNameController = TextEditingController();
    final lastNameController = TextEditingController();
    final phoneController = TextEditingController(text: phoneNumber);
    final formKey = GlobalKey<FormState>();

    showAppDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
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
                Icons.person_add,
                color: AppColors.accent(context),
                size: 24,
              ),
            ),
            SizedBox(width: 12),
            Text(
              _localizations.addNewCustomer,
              style: AppTextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: RepaintBoundary(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (phoneNumber.isNotEmpty)
                  Text(
                    '${_localizations.customerNotFoundFor} $phoneNumber',
                    style: AppTextStyle(
                      fontSize: 13,
                      color: AppColors.mutedText(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                if (phoneNumber.isNotEmpty) const SizedBox(height: 20),
                TextFormField(
                  controller: firstNameController,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: AppTextCase.formatters(
                    TextCapitalization.words,
                  ),
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: '${_localizations.firstName} *',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return _localizations.firstNameRequired2;
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: lastNameController,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: AppTextCase.formatters(
                    TextCapitalization.words,
                  ),
                  decoration: InputDecoration(
                    labelText: '${_localizations.lastName} *',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return _localizations.lastNameRequired2;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                    labelText: _localizations.phoneNumberOptional,
                    hintText: '10 digit number',
                    counterText: '',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            )),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
            },
            child: Text(
              _localizations.cancel,
              style: AppTextStyle(color: AppColors.mutedText(context), fontFamily: 'Poppins'),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              // Continue without customer - just keep the phone number
              _showSnackbar(
                _localizations.continuingWithoutCustomer,
                isError: false,
              );
            },
            child: Text(
              _localizations.skip,
              style: AppTextStyle(
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                // Extract values before closing dialog
                final firstName = firstNameController.text.trim();
                final lastName = lastNameController.text.trim();
                final phone = phoneController.text.trim();

                // Close dialog first
                Navigator.pop(ctx);

                // Save customer with extracted values
                await _saveNewCustomer(
                  firstName: firstName,
                  lastName: lastName,
                  phoneNumber: phone,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.action(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              _localizations.saveAndAttach,
              style: const AppTextStyle(
                color: AppTheme.white,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Find or create a customer from typed name/phone so credit bills update the ledger.
  Future<bool> _ensureCustomerForCreditBill() async {
    final name = _customerNameController.text.trim();
    final phone = _customerContactController.text.trim();
    if (name.isEmpty || phone.length < 10) return false;

    try {
      final ctrl = CustomerOfflineController.instance;
      final entity =
          await ctrl.getCustomerByMobile(phone) ??
          await ctrl.addCustomer(name: name, mobile: phone);

      final parts = entity.name.trim().split(RegExp(r'\s+'));
      final firstName = parts.isNotEmpty ? parts.first : entity.name;
      final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
      final id = (entity.serverId != null && entity.serverId!.isNotEmpty)
          ? entity.serverId!
          : 'local_${entity.id}';

      if (!mounted) return true;
      setState(() {
        _selectedCustomer = {
          'id': id,
          'serverId': entity.serverId,
          'localId': entity.id,
          'firstName': firstName,
          'lastName': lastName,
          'contact': entity.mobile,
          'fullName': entity.name,
          'pendingBalance': entity.currentPendingAmount,
          'gstin': entity.gstin,
        };
        _customerNameController.text = entity.name;
        _customerContactController.text = entity.mobile;
        _hasPhoneText = entity.mobile.isNotEmpty;
      });
      return true;
    } catch (e) {
      debugPrint('[Billing] ensureCustomerForCreditBill failed: $e');
      return false;
    }
  }

  // Save new customer and auto-attach to current bill
  Future<void> _saveNewCustomer({
    required String firstName,
    required String lastName,
    required String phoneNumber,
  }) async {
    try {
      // Save to the local database via offline controller - syncs to Firestore in background
      final offlineCtrl = CustomerOfflineController.instance;
      final entity = await offlineCtrl.addCustomer(
        name: '$firstName $lastName'.trim(),
        mobile: phoneNumber,
      );

      // Auto-attach customer to bill
      final fullName = '$firstName $lastName'.trim();
      if (mounted) {
        setState(() {
          _selectedCustomer = {
            'id': 'local_${entity.id}',
            'localId': entity.id,
            'firstName': firstName,
            'lastName': lastName,
            'contact': phoneNumber,
            'fullName': fullName,
            'pendingBalance': 0.0,
          };
          _autoFoundCustomerName = fullName;
          _customerNameController.text = fullName;
          _showAddCustomerPrompt = false;
          if (phoneNumber.isNotEmpty) {
            _customerContactController.text = phoneNumber;
            _hasPhoneText = true;
          }
        });
      }

      // Notify other screens
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.customer,
      );

      if (mounted) {
        _showSnackbar('Customer added: $fullName', isError: false);
      }
    } catch (e) {
      debugPrint('[DEBUG] Error saving customer: $e');
      if (mounted) {
        _showSnackbar('Error saving customer: $e', isError: true);
      }
    }
  }

  void _showAddItemsPopup({String search = ''}) {
    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => AddItemsBottomSheet(
        products: _products,
        allProducts: _allProducts,
        billItems: _billItems,
        availableBatches: _availableBatches,
        billCounts: _productBillCounts,
        initialSearch: search,
        offerLinkedUnits: true,
        localizations: _localizations,
        onBatchItemAdded:
            (
              productId,
              productName,
              companyName,
              batchLocalId,
              sellingPrice,
              purchasePrice,
              quantity,
              maxStock,
              cgstPercent,
              sgstPercent,
              hsnCode,
              unit,
              sellUnit,
              unitsPerPack,
            ) {
              // Use a unique key: productId + batchLocalId (or just productId if no batch)
              final uniqueKey = batchLocalId != null
                  ? '${productId}_batch_$batchLocalId'
                  : productId;
              PurchaseBatchEntity? batch;
              if (batchLocalId != null) {
                for (final b in _availableBatches) {
                  if (b.id == batchLocalId) {
                    batch = b;
                    break;
                  }
                }
              }
              Product? product;
              for (final p
                  in (_allProducts.isNotEmpty ? _allProducts : _products)) {
                if (p.id == productId) {
                  product = p;
                  break;
                }
              }
              if (_isPharmacy &&
                  PharmacyStockPolicy.isExpired(batch?.expiryDate)) {
                _showSnackbar(
                  _localizations.expiredStockCannotSell(productName),
                  kind: GlassyToastKind.warning,
                );
                return;
              }
              var price = sellingPrice;
              if (_isPharmacy &&
                  PharmacyStockPolicy.exceedsMrp(
                    sellingPricePerBase: price,
                    mrp: product?.mrp,
                    unitsPerPack: product?.unitsPerPack ?? unitsPerPack,
                  )) {
                final mrpTxt = PharmacyPrintColumns.formatMrp(product?.mrp);
                _showSnackbar(
                  _localizations.priceAboveMrp(productName, mrpTxt),
                  kind: GlassyToastKind.warning,
                );
                price = PharmacyStockPolicy.clampToMrp(
                  sellingPricePerBase: price,
                  mrp: product?.mrp,
                  unitsPerPack: product?.unitsPerPack ?? unitsPerPack,
                );
              }
              final inner = (product ?? _findProductById(productId))?.innerFor(
                sellUnit,
              );
              final existingIndex = _billItems.indexWhere(
                (item) => item.productId == uniqueKey,
              );
              setState(() {
                _ensureGstModeForProductTax(
                  cgstPercent: cgstPercent,
                  sgstPercent: sgstPercent,
                );
                if (existingIndex != -1) {
                  final prev = _billItems[existingIndex];
                  _billItems[existingIndex] = BillItem.create(
                    productId: uniqueKey,
                    productName: productName,
                    companyName: companyName.isNotEmpty ? companyName : null,
                    sellingPrice: price,
                    purchasePrice: purchasePrice,
                    quantity: quantity,
                    cgstPercent: cgstPercent,
                    sgstPercent: sgstPercent,
                    gstApplied: prev.gstApplied,
                    hsnCode: hsnCode,
                    unit: unit,
                    sellUnit: sellUnit,
                    unitsPerPack: unitsPerPack,
                    innerUnit: inner?.unit,
                    baseQtyPerInner: inner?.factor,
                    employeeToken: prev.employeeToken,
                    batchLocalId: batchLocalId,
                    batchNumber: batch?.batchNumber,
                    expiryDate: BillItem.formatExpiryDate(batch?.expiryDate),
                    mrp: product?.mrp,
                    drugSchedule: product?.drugSchedule,
                  );
                } else {
                  _billItems.add(
                    BillItem.create(
                      productId: uniqueKey,
                      productName: productName,
                      companyName: companyName.isNotEmpty ? companyName : null,
                      sellingPrice: price,
                      purchasePrice: purchasePrice,
                      quantity: quantity,
                      cgstPercent: cgstPercent,
                      sgstPercent: sgstPercent,
                      hsnCode: hsnCode,
                      unit: unit,
                      sellUnit: sellUnit,
                      unitsPerPack: unitsPerPack,
                      innerUnit: inner?.unit,
                      baseQtyPerInner: inner?.factor,
                      batchLocalId: batchLocalId,
                      batchNumber: batch?.batchNumber,
                      expiryDate: BillItem.formatExpiryDate(batch?.expiryDate),
                      mrp: product?.mrp,
                      drugSchedule: product?.drugSchedule,
                    ),
                  );
                }
              });
              _focusAfterProductAdded(uniqueKey);
            },
        onItemRemoved: (uniqueKey) {
          _disposeItemTokenInputs(uniqueKey);
          setState(() {
            _billItems.removeWhere((item) => item.productId == uniqueKey);
          });
        },
        showSnackbar: _showSnackbar,
        isPharmacy: _isPharmacy,
      ),
    );
  }

  // Show the barcode scanner bottom sheet for fast billing
  void _showBarcodeScannerSheet() {
    BarcodeScannerSheet.show(
      context,
      onProductScanned: (productData) {
        _addScannedProductToBill(productData);
      },
      onProductRemoved: (productKey) {
        _removeScannedProductFromBill(productKey);
      },
    );
  }

  // Remove a scanned product from the bill
  void _removeScannedProductFromBill(String productKey) {
    setState(() {
      _billItems.removeWhere((item) => item.productId == productKey);
    });
  }

  /// Quick-add (barcode / index) starts on the child (stock) unit, unless the
  /// product has its own default sales unit.
  ({
    String sellUnit,
    double sellingPricePerBase,
    double initialBaseQty,
    double qtyStep,
    int unitsPerPack,
  })
  _quickAddSellDefaults({
    required String? baseUnit,
    required String? packUnit,
    required int unitsPerPack,
    required double baseSalesPrice,
    double? packSalesPrice,
    required double availableStock,
    String? defaultSalesUnit,
    String? uomConversionsJson,
    List<UnitLevel> midUnitLevels = const [],
  }) {
    final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
    final conversions = ProductUomConversion.decode(uomConversionsJson);
    final preferred = PackUnitConversion.resolveDefaultSalesUnit(
      defaultSalesUnit: defaultSalesUnit,
      stockUnit: baseUnit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      stockUnitPrice: baseSalesPrice,
      packSalesPrice: packSalesPrice,
    );
    final usePack =
        PackUnitConversion.hasPack(packUnit: packUnit, unitsPerPack: n) &&
        packUnit != null &&
        packUnit.trim().isNotEmpty &&
        preferred.toLowerCase() == packUnit.trim().toLowerCase();
    if (usePack) {
      final perBase = PackUnitConversion.sellPricePerBaseUnit(
        baseSalesPrice: baseSalesPrice,
        packSalesPrice: packSalesPrice,
        sellingAsPack: true,
        unitsPerPack: n,
      );
      final onePack = n.toDouble();
      final initial = availableStock >= onePack - Qty.epsilon
          ? onePack
          : availableStock;
      return (
        sellUnit: packUnit.trim(),
        sellingPricePerBase: perBase,
        initialBaseQty: initial,
        qtyStep: onePack,
        unitsPerPack: n,
      );
    }

    // Default sale unit is a nested level (Strip of Box → Strip → Tablet).
    final level = UnitChain.levelFor(midUnitLevels, preferred);
    if (level != null) {
      final step = level.factor.toDouble();
      return (
        sellUnit: level.unit,
        sellingPricePerBase: PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: baseSalesPrice,
          packSalesPrice: level.salesPrice,
          sellingAsPack: true,
          unitsPerPack: level.factor,
        ),
        initialBaseQty: availableStock >= step - Qty.epsilon
            ? step
            : availableStock,
        qtyStep: step,
        unitsPerPack: level.factor,
      );
    }

    ProductUomConversion? alt;
    for (final c in conversions) {
      if (c.unit.toLowerCase() == preferred.toLowerCase()) {
        alt = c;
        break;
      }
    }
    if (alt != null &&
        (baseUnit == null ||
            preferred.toLowerCase() != baseUnit.trim().toLowerCase())) {
      final factor = alt.factorToStock;
      final perBase = alt.salePriceFrom(baseSalesPrice) / factor;
      final step = factor;
      final initial = availableStock >= step - Qty.epsilon
          ? step
          : availableStock;
      return (
        sellUnit: alt.unit,
        sellingPricePerBase: perBase,
        initialBaseQty: initial,
        qtyStep: step,
        unitsPerPack: 1,
      );
    }

    final unit = (baseUnit == null || baseUnit.trim().isEmpty)
        ? 'pcs'
        : baseUnit.trim();
    final initial = availableStock < 1.0 ? availableStock : 1.0;
    return (
      sellUnit: unit,
      sellingPricePerBase: baseSalesPrice,
      initialBaseQty: initial,
      qtyStep: 1.0,
      unitsPerPack: n,
    );
  }

  Product? _findProductById(String productId) {
    // Cart keys are often `{id}_batch_{batchId}` — strip before lookup so pack
    // sale prices (packSalesPrice vs salesPrice) resolve when switching Strip/Tablet.
    final catalogId = billLineProductId(productId);
    for (final p in _products) {
      if (productIdsMatch(p.id, catalogId)) return p;
    }
    for (final p in _allProducts) {
      if (productIdsMatch(p.id, catalogId)) return p;
    }
    return null;
  }

  // Add a scanned product to the bill
  void _addScannedProductToBill(Map<String, dynamic> productData) {
    final productId = productData['productId'] as String;
    final batchId = productData['batchId'] as String?;
    final productName = productData['productName'] as String;
    final companyName = productData['companyName'] as String?;
    final unitPrice = (productData['unitPrice'] as num?)?.toDouble() ?? 0.0;
    final purchasePrice =
        (productData['purchasePrice'] as num?)?.toDouble() ?? 0.0;
    final availableStock =
        (productData['availableStock'] as num?)?.toDouble() ?? 0.0;
    final cgst = (productData['cgst'] as num?)?.toDouble() ?? 0.0;
    final sgst = (productData['sgst'] as num?)?.toDouble() ?? 0.0;
    final hsnCode = productData['hsnCode'] as String?;
    final unit = productData['unit'] as String? ?? 'pcs';
    final matched = _findProductById(productId);
    final packUnit = matched?.packUnit ?? productData['packUnit'] as String?;
    final unitsPerPack =
        matched?.unitsPerPack ??
        (productData['unitsPerPack'] as num?)?.toInt() ??
        1;
    final packSalesPrice =
        matched?.packSalesPrice ??
        (productData['packSalesPrice'] as num?)?.toDouble();
    final baseSalesPrice = matched != null && matched.salesPrice > 0
        ? matched.salesPrice
        : unitPrice;

    // Create unique key with batch
    final uniqueKey = batchId != null
        ? '${productId}_batch_$batchId'
        : productId;

    if (availableStock <= 0) {
      _showSnackbar(
        billStockLimitMessage(
          localizations: _localizations,
          productName: productName,
          available: 0,
        ),
        kind: GlassyToastKind.warning,
      );
      return;
    }

    final defaults = _quickAddSellDefaults(
      baseUnit: matched?.unit ?? unit,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
      baseSalesPrice: baseSalesPrice,
      packSalesPrice: packSalesPrice,
      availableStock: availableStock,
      defaultSalesUnit: matched?.defaultSalesUnit,
      uomConversionsJson: matched?.uomConversionsJson,
      midUnitLevels: matched?.midUnitLevels ?? const [],
    );

    setState(() {
      _ensureGstModeForProductTax(
        cgstPercent: cgst,
        sgstPercent: sgst,
        saleTaxInclusive:
            productData['saleTaxInclusive'] as bool? ??
            matched?.saleTaxInclusive,
      );
      final existingIndex = _billItems.indexWhere(
        (item) => item.productId == uniqueKey,
      );

      if (existingIndex != -1) {
        // Update existing item - preserve existing unit/sellUnit / GST toggle
        final existing = _billItems[existingIndex];
        final step = billItemInSubUnit(existing)
            ? 0.1
            : billItemUnitFactor(existing);
        if (existing.quantity + step <= availableStock + Qty.epsilon) {
          _billItems[existingIndex] = BillItem.create(
            productId: uniqueKey,
            productName: productName,
            companyName: companyName,
            sellingPrice: existing.sellingPrice,
            purchasePrice: purchasePrice,
            quantity: existing.quantity + step,
            cgstPercent: cgst,
            sgstPercent: sgst,
            gstApplied: existing.gstApplied,
            hsnCode: hsnCode,
            unit: existing.unit ?? unit,
            sellUnit: existing.sellUnit ?? unit,
            unitsPerPack: existing.unitsPerPack > 1
                ? existing.unitsPerPack
                : defaults.unitsPerPack,
            innerUnit: existing.innerUnit,
            baseQtyPerInner: existing.baseQtyPerInner,
            employeeToken: existing.employeeToken,
          );
        } else {
          _showSnackbar(
            billStockLimitMessage(
              localizations: _localizations,
              productName: productName,
              available: availableStock,
              line: existing,
            ),
            kind: GlassyToastKind.warning,
          );
          return;
        }
      } else {
        if (defaults.initialBaseQty <= 0) {
          _showSnackbar(
            billStockLimitMessage(
              localizations: _localizations,
              productName: productName,
              available: 0,
            ),
            kind: GlassyToastKind.warning,
          );
          return;
        }
        _billItems.add(
          BillItem.create(
            productId: uniqueKey,
            productName: productName,
            companyName: companyName,
            sellingPrice: defaults.sellingPricePerBase,
            purchasePrice: purchasePrice,
            quantity: defaults.initialBaseQty,
            cgstPercent: cgst,
            sgstPercent: sgst,
            hsnCode: hsnCode,
            unit: matched?.unit ?? unit,
            sellUnit: defaults.sellUnit,
            unitsPerPack: defaults.unitsPerPack,
            innerUnit: defaults.unitsPerPack <= 1 && defaults.qtyStep != 1
                ? defaults.sellUnit
                : null,
            baseQtyPerInner: defaults.unitsPerPack <= 1
                ? defaults.qtyStep
                : null,
          ),
        );
      }
    });
    _focusAfterProductAdded(uniqueKey);
  }

  double get _totalAmount =>
      _billItems.fold(0.0, (total, item) => total + item.subtotal);

  double get _totalQuantity =>
      _billItems.fold(0.0, (total, item) => total + item.quantity);

  double get _serviceChargesTotal =>
      _serviceCharges.fold(0.0, (total, c) => total + c.amount);

  double get _discountAmount {
    if (_isPercentageDiscount) {
      return (_totalAmount * _discountValue / 100);
    }
    return _discountValue;
  }

  double get _discountPercent {
    if (_isPercentageDiscount) {
      return _discountValue;
    }
    if (_totalAmount > 0) {
      return (_discountValue / _totalAmount * 100);
    }
    return 0.0;
  }

  double get _finalAmount {
    final subtotalAfterDiscount = _totalAmount - _discountAmount;
    double amount;
    // For exclusive GST, tax is added on top
    if (_gstMode == GstMode.excludeGst && _taxBreakdown != null) {
      amount = subtotalAfterDiscount + _taxBreakdown!.totalTaxAmount;
    } else {
      // For inclusive GST or no GST, price already contains tax or no tax
      amount = subtotalAfterDiscount;
    }
    // Extra charges (labour / service) always add on top
    amount += _extraChargesTotal;
    // Flat other service charges (not taxed via GST settings).
    amount += _serviceChargesTotal;
    // Round to nearest rupee (standard billing; ceil was overcharging)
    return amount.roundToDouble();
  }

  // Computed pending amount based on received amount
  double get _pendingAmount {
    if (_isFullPayment) return 0.0;
    return (_dueNow - _receivedAmount).clamp(0.0, _dueNow);
  }

  /// What the customer pays for this bill now: the bill total, less the credit
  /// of replaced products.
  double get _dueNow => _replacement == null
      ? _finalAmount
      : BillReplacement.amountToReceive(_returnCredit, _finalAmount);

  /// Fills in the customer and the credit of the replaced products.
  void _startReplacement() {
    final replacement = widget.replacement;
    if (replacement == null) return;
    _replacement = replacement;
    _returnCredit = replacement.credit;
    final bill = replacement.bill;
    final name = bill.customerName?.trim() ?? '';
    final contact = bill.customerContact?.trim() ?? '';
    final id = bill.customerId?.trim() ?? '';
    _customerNameController.text = name;
    _customerContactController.text = contact;
    _hasPhoneText = contact.isNotEmpty;
    if (id.isEmpty) return;
    _autoFoundCustomerName = name;
    _selectedCustomer = {
      'id': id,
      'fullName': name,
      'contact': contact,
      'gstin': bill.customerGstin,
    };
  }

  /// The old bill may have changed while the new products were chosen. False
  /// stops the save, so the cashier never settles on an old amount.
  Future<bool> _checkReplacement() async {
    final current = _replacement;
    if (current == null || _replacementReturnSaved) return true;
    final now = await current.refreshed();
    if (!mounted) return false;
    if (now == null) {
      _showSnackbar(_localizations.replacementNotPossible, isError: true);
      return false;
    }
    if ((now.credit - _returnCredit).abs() <= 0.009) return true;
    setState(() {
      _replacement = now;
      _returnCredit = now.credit;
      if (_isFullPayment) _receivedAmount = _dueNow;
    });
    _showSnackbar(
      _localizations.replacementChanged,
      kind: GlassyToastKind.warning,
    );
    return false;
  }

  /// New products cost no more than the credit: nothing to collect, only the
  /// rest to hand back.
  Future<bool> _confirmNothingToCollect() async {
    final back = BillReplacement.amountToPayBack(_returnCredit, _finalAmount);
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_localizations.replaceProducts),
        content: Text(
          back > 0
              ? '${_localizations.payToCustomer}: ${MoneyFormat.rupee(back)}'
              : _localizations.noAmountToSettle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_localizations.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_localizations.confirmAndPrint),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Returns a user message when any cart line exceeds available stock; else null.
  String? _validateCartStockLocally() {
    for (final item in _billItems) {
      final maxStock = resolveBillItemMaxStock(
        item: item,
        products: _products,
        availableBatches: _availableBatches,
        allProducts: _allProducts,
      );
      if (item.quantity > maxStock + Qty.epsilon) {
        return billStockLimitMessage(
          localizations: _localizations,
          productName: item.productName,
          available: maxStock,
          line: item,
        );
      }
    }
    return null;
  }

  Future<void> _saveBill() async {
    if (_billItems.isEmpty) {
      _showSnackbar(
        _localizations.pleaseAddAtLeastOneItem,
        kind: GlassyToastKind.warning,
      );
      return;
    }

    // Hard stop: never print/save a bill that would drive stock negative.
    final stockBlock = _validateCartStockLocally();
    if (stockBlock != null) {
      _showSnackbar(stockBlock, kind: GlassyToastKind.warning);
      return;
    }
    final processablePreview = _billItems
        .map(
          (item) => BillProcessableItem.fromCartLine(
            cartItem: item,
            batches: _availableBatches,
            products: _allProducts.isNotEmpty ? _allProducts : _products,
          ),
        )
        .toList();
    final remoteStockErrors = await InventoryIntegrationService.instance
        .validateStockForBill(
          processablePreview,
          skipExpiredBatches: _isPharmacy,
        );
    if (remoteStockErrors.isNotEmpty) {
      _showSnackbar(
        remoteStockErrors.values.first,
        kind: GlassyToastKind.warning,
      );
      return;
    }

    // Pharmacy: never sell expired lots; enforce MRP; require Rx for H1/X.
    if (_isPharmacy) {
      for (final item in processablePreview) {
        if (PharmacyStockPolicy.isExpired(item.expiryDateTime)) {
          _showSnackbar(
            _localizations.expiredStockCannotSell(item.productName),
            kind: GlassyToastKind.warning,
          );
          return;
        }
        if (PharmacyStockPolicy.exceedsMrp(
          sellingPricePerBase: item.sellingPrice,
          mrp: item.mrp,
          unitsPerPack:
              _findProductById(item.productId)?.unitsPerPack ??
              item.unitsPerPack,
        )) {
          _showSnackbar(
            _localizations.priceAboveMrp(
              item.productName,
              PharmacyPrintColumns.formatMrp(item.mrp),
            ),
            kind: GlassyToastKind.warning,
          );
          return;
        }
      }
      final rxCheck = PharmacyStockPolicy.checkPrescription(
        lines: processablePreview.map(
          (i) => PharmacyRxLine(
            productName: i.productName,
            drugSchedule: i.drugSchedule,
          ),
        ),
        rxNumber: _rxNumberController.text,
        patientName: _patientNameController.text,
      );
      if (rxCheck.isBlocked) {
        final sched =
            PharmacyStockPolicy.normalizeSchedule(
              rxCheck.blockingLine!.drugSchedule,
            ) ??
            'H1';
        _showSnackbar(
          _localizations.rxRequiredForSchedule(
            rxCheck.blockingLine!.productName,
            sched,
          ),
          kind: GlassyToastKind.warning,
        );
        return;
      }
    }

    // Validate contact number if generate via contact is enabled
    if (_generateBillViaContact) {
      final contact = _customerContactController.text.trim();
      if (contact.isEmpty || contact.length < 10) {
        _showSnackbar(
          _localizations.pleaseEnterValidContact,
          kind: GlassyToastKind.warning,
        );
        return;
      }
    }

    // Each product line needs its own employee token when enabled
    if (_enableEmployeeToken) {
      for (final item in _billItems) {
        final token = item.employeeToken;
        if (token == null || token <= 0) {
          _showSnackbar(
            'Enter employee token for "${item.productName}"',
            kind: GlassyToastKind.warning,
          );
          _focusAfterProductAdded(item.productId);
          return;
        }
        final tokenEmp = await _employeeRepo.findByToken(token);
        if (tokenEmp == null) {
          _showSnackbar(
            'No active employee for token $token (${item.productName})',
            kind: GlassyToastKind.warning,
          );
          _focusAfterProductAdded(item.productId);
          return;
        }
      }
    }

    // Validate customer details are required for partial payment
    if (!_isFullPayment && _selectedCustomer == null) {
      final customerName = _customerNameController.text.trim();
      final customerContact = _customerContactController.text.trim();
      if (customerName.isEmpty ||
          customerContact.isEmpty ||
          customerContact.length < 10) {
        _showSnackbar(
          'Customer details (name & phone) are required for partial payment',
          kind: GlassyToastKind.warning,
        );
        return;
      }
    }

    setState(() => _isSavingBill = true);
    // Set while the first download after sign-in has to wait for this bill.
    void Function()? resumeImports;

    try {
      // Only a phone typed: finish the customer lookup now, so a known customer
      // is never treated as a nameless (auto-paid) bill.
      final phone = _customerContactController.text.trim();
      if (_selectedCustomer == null &&
          _customerNameController.text.trim().isEmpty &&
          phone.length >= 10) {
        _phoneSearchDebounceTimer?.cancel();
        await _searchCustomerByPhone(phone).timeout(
          const Duration(seconds: 3),
          onTimeout: () {
            // Drop a late answer: it must not attach to this or the next bill.
            _customerSearchId++;
            if (mounted) setState(() => _isSearchingCustomer = false);
          },
        );
      }
      if (!mounted) return;
      if (!await _checkReplacement() || !mounted) return;
      final replacement = _replacement;
      final billTotal = _finalAmount;
      // Payment status comes first: no bill, ledger row or print exists until
      // the cashier picks Full, Partial or Pay later. Going back keeps the cart.
      // A bill without a customer name is always collected in full, so it is
      // marked paid (with the cart's Paid via) without asking.
      final hasName = _customerNameController.text.trim().isNotEmpty;
      final nothingToCollect = replacement != null && _dueNow <= 0;
      if (nothingToCollect && !await _confirmNothingToCollect()) return;
      if (!mounted) return;
      final payment = _selectedCustomer == null && !hasName
          ? BillPostPrintPaymentSheetResult.paidInFull(
              amount: _dueNow,
              mode: _billPaymentMode,
            )
          : nothingToCollect
          ? const BillPostPrintPaymentSheetResult.paidInFull(
              amount: 0,
              mode: PaymentMode.other,
            )
          : await showBillPostPrintPaymentSheet(
              context: context,
              bill: buildDraftBillForPaymentQr(
                finalAmount: _finalAmount,
                totalAmount: _totalAmount,
                totalQuantity: _totalQuantity,
                pendingAmount: _dueNow,
              ),
              hasCustomer:
                  _selectedCustomer != null ||
                  _customerContactController.text.trim().length >= 10,
              onShowQr: (amount) =>
                  _showPrePrintPaymentQr(collectAmount: amount),
              initialFullPayment: _isFullPayment,
              initialMode: _billPaymentMode,
              initialReceivedAmount: _receivedAmount,
            );
      if (payment == null || !mounted) return;

      // Credit / unpaid settlement needs a customer before save.
      if (payment.pendingAmount > 0.009 && _selectedCustomer == null) {
        final linked = await _ensureCustomerForCreditBill();
        if (!linked) {
          _showSnackbar(
            'Select or create a customer for unpaid bills so the ledger updates',
            kind: GlassyToastKind.warning,
          );
          return;
        }
      }

      resumeImports = await LocalImport.pause();

      // Replaced products come back first, as a normal return. Its paid money
      // then pays the new bill. Saved once, also when printing is tried again.
      if (replacement != null && !_replacementReturnSaved) {
        final returned = await replacement.saveReturn();
        if (!returned.success) {
          throw Exception(
            returned.errorMessage ?? _localizations.failedToProcessReturn,
          );
        }
        _replacementReturnSaved = true;
        _returnCredit = returned.cashRefund;
        unawaited(ProductSyncService.instance.syncNow());
      }
      final credit = _returnCredit;
      final creditUsed = replacement == null
          ? 0.0
          : BillReplacement.creditUsed(credit, billTotal);

      // === INTEGRATED OFFLINE-FIRST APPROACH (FIFO) ===
      // Save as unpaid, debit the ledger, then credit the payment chosen above
      // so every bill has the same ledger trail.
      final processableItems = _billItems
          .map(
            (item) => BillProcessableItem.fromCartLine(
              cartItem: item,
              batches: _availableBatches,
              products: _allProducts.isNotEmpty ? _allProducts : _products,
            ),
          )
          .toList();

      final integrationResult = await InventoryIntegrationService.instance
          .processBill(
            customerId: _selectedCustomer?['id'],
            customerName: _customerNameController.text.trim().isNotEmpty
                ? _customerNameController.text.trim()
                : _selectedCustomer?['fullName'],
            customerContact: _customerContactController.text.trim().isNotEmpty
                ? _customerContactController.text.trim()
                : _selectedCustomer?['contact'],
            items: processableItems,
            patientName: _isPharmacy
                ? _patientNameController.text.trim()
                : null,
            doctorName: _isPharmacy ? _doctorNameController.text.trim() : null,
            rxNumber: _isPharmacy ? _rxNumberController.text.trim() : null,
            skipExpiredBatches: _isPharmacy,
            totalQuantity: _totalQuantity,
            totalAmount: _totalAmount,
            discountAmount: _discountAmount,
            discountPercent: _discountPercent,
            finalAmount: _finalAmount,
            notes: replacement == null
                ? _billNotesText()
                : [
                    ?_billNotesText(),
                    replacement.noteFor(credit, billTotal),
                  ].join(' · '),
            paymentStatus: BillPaymentStatus.pending,
            paidAmount: 0,
            pendingAmount: _finalAmount,
            isGstApplied: _taxBreakdown != null && _gstMode != GstMode.noGst,
            isTaxInclusive: _gstMode == GstMode.includeGst,
            cgstPercent: _taxBreakdown?.cgstPercent ?? 0.0,
            sgstPercent: _taxBreakdown?.sgstPercent ?? 0.0,
            igstPercent: _taxBreakdown?.igstPercent ?? 0.0,
            otherTaxPercent: _taxBreakdown?.otherTaxPercent ?? 0.0,
            otherTaxName: _taxBreakdown?.otherTaxName,
            cgstAmount: _taxBreakdown?.cgstAmount ?? 0.0,
            sgstAmount: _taxBreakdown?.sgstAmount ?? 0.0,
            igstAmount: _taxBreakdown?.igstAmount ?? 0.0,
            otherTaxAmount: _taxBreakdown?.otherTaxAmount ?? 0.0,
            totalTaxAmount: _taxBreakdown?.totalTaxAmount ?? 0.0,
            customerGstin: GstUtils.normalizeGstin(
              (_selectedCustomer?['gstin'] as String?) ??
                  (_selectedCustomer?['gst'] as String?),
            ),
            placeOfSupply: GstUtils.placeOfSupplyStateCode(
              shopGstin: _shopGstin,
              customerGstin:
                  (_selectedCustomer?['gstin'] as String?) ??
                  (_selectedCustomer?['gst'] as String?),
            ),
            isInterstate:
                _isInterstateSupply &&
                (_taxBreakdown != null && _gstMode != GstMode.noGst),
            extraCharges: _validExtraCharges,
            paymentMode: payment.mode.value,
            serviceCharges: List<BillServiceCharge>.from(_serviceCharges),
          );

      if (!integrationResult.success) {
        throw Exception(
          integrationResult.errorMessage ?? _localizations.billProcessingFailed,
        );
      }

      debugPrint(
        '[Billing] Bill processed with FIFO: COGS=${integrationResult.totalCOGS}, Profit=${integrationResult.totalProfit}',
      );

      final billEntity = integrationResult.billEntity!;
      final selectedCustomerSnapshot = _selectedCustomer == null
          ? null
          : Map<String, dynamic>.from(_selectedCustomer!);

      // 3. Ledger: bill debit here; the payment credit follows below.
      if (selectedCustomerSnapshot != null) {
        try {
          final customerId = selectedCustomerSnapshot['id'] as String;
          final customerName =
              selectedCustomerSnapshot['fullName'] as String? ??
              '${selectedCustomerSnapshot['firstName'] ?? ''} ${selectedCustomerSnapshot['lastName'] ?? ''}'
                  .trim();
          final billId = billEntity.serverId ?? 'local_${billEntity.id}';
          final txCtrl = CustomerTransactionOfflineController.instance;

          final chargeSummary = _validExtraCharges.isEmpty
              ? ''
              : '; Extra: ${_validExtraCharges.map((c) => '${c.label} ${MoneyFormat.rupee(c.amount)}').join(', ')}';
          final serviceSummary = _serviceCharges.isEmpty
              ? ''
              : ' (incl. ${_serviceCharges.length} service charge${_serviceCharges.length == 1 ? '' : 's'})';
          await txCtrl.addBillTransaction(
            customerId: customerId,
            customerName: customerName,
            amount: _finalAmount,
            billId: billId,
            description: 'Bill #$billId$serviceSummary$chargeSummary',
          );
          debugPrint(
            '[Billing] Bill transaction recorded offline: $_finalAmount',
          );

          // The ledger entries above are the single source of truth. They (and
          // the customer's updated balance) are pushed to Firestore by the sync
          // services. Writing them to Firestore here as well duplicated every
          // bill/payment and double-counted the customer's pending amount.
          unawaited(CustomerTransactionSyncService.instance.syncNow());
          unawaited(CustomerSyncService.instance.syncNow());
        } catch (e) {
          // Never keep a bill that cut stock without an AR debit.
          debugPrint(
            '[Billing] Transaction entry failed — rolling back bill/stock: $e',
          );
          try {
            await InventoryIntegrationService.instance
                .rollbackBillAfterFailedLedger(
                  bill: billEntity,
                  consumedBatches: integrationResult.consumedBatches,
                );
          } catch (rollbackError) {
            debugPrint(
              '[Billing] Rollback after ledger failure also failed: '
              '$rollbackError',
            );
            throw Exception(
              '${_localizations.billLedgerFailed} '
              '${_localizations.billRollbackFailed} ($rollbackError)',
            );
          }
          throw Exception('${_localizations.billLedgerFailed} ($e)');
        }
      }

      // Record the chosen payment before anything is printed or synced.
      final payingCustomerId = selectedCustomerSnapshot?['id'] as String?;
      final payingCustomerName =
          selectedCustomerSnapshot?['fullName'] as String? ??
          '${selectedCustomerSnapshot?['firstName'] ?? ''} ${selectedCustomerSnapshot?['lastName'] ?? ''}'
              .trim();
      final unpaidBill = Bill.fromBillEntity(billEntity);
      try {
        if (replacement != null && creditUsed > 0.009) {
          await applyBillPostPrintPayment(
            billLocalId: billEntity.id,
            paidAmount: creditUsed,
            paymentMode: PaymentMode.other,
            customerId: payingCustomerId,
            customerName: payingCustomerName.isEmpty
                ? null
                : payingCustomerName,
            billNumber: unpaidBill.billNumber,
            ledgerDescription: replacement.creditDescription,
          );
        }
        if (replacement == null || payment.paidAmount > 0.009) {
          await applyBillPostPrintPayment(
            billLocalId: billEntity.id,
            paidAmount: payment.paidAmount,
            paymentMode: payment.mode,
            customerId: payingCustomerId,
            customerName: payingCustomerName.isEmpty
                ? null
                : payingCustomerName,
            billNumber: unpaidBill.billNumber,
          );
        }
      } catch (e) {
        // Bill and ledger debit are saved; keep asking until payment is too.
        debugPrint('[Billing] Payment not recorded, asking again: $e');
        if (!mounted) rethrow;
        // The credit may be recorded already: ask only for what is still due.
        final stored = replacement == null
            ? null
            : await BillOfflineController.instance.getBillById(billEntity.id);
        if (!mounted) rethrow;
        resumeImports.call();
        await showBillPostPrintPaymentSheet(
          context: context,
          bill: stored == null ? unpaidBill : Bill.fromBillEntity(stored),
          billLocalId: billEntity.id,
          hasCustomer: payingCustomerId?.trim().isNotEmpty ?? false,
          customerId: payingCustomerId,
          customerName: payingCustomerName.isEmpty ? null : payingCustomerName,
          initialFullPayment: payment.pendingAmount <= 0.009,
          initialMode: payment.mode,
          initialReceivedAmount:
              payment.paidAmount + creditUsed - (stored?.paidAmount ?? 0),
        );
      }
      // Spent: a later error must never use the same credit for another bill.
      _returnCredit = credit - creditUsed;

      // 4. Award points per employee token from each product's sale price
      if (_enableEmployeeToken) {
        final pointsByToken = <int, double>{};
        for (final item in _billItems) {
          final token = item.employeeToken;
          if (token == null || token <= 0) continue;
          pointsByToken[token] =
              (pointsByToken[token] ?? 0) + (item.sellingPrice * item.quantity);
        }
        _awardTokenPoints(pointsByToken);
      }

      // 5. Trigger background sync
      unawaited(BillSyncService.instance.syncNow());

      final savedItems = List<BillItem>.from(_billItems);
      final paidEntity = await BillOfflineController.instance.getBillById(
        billEntity.id,
      );
      final createdBill = Bill.fromBillEntity(paidEntity ?? billEntity);
      resumeImports.call();

      _updateLocalStock(savedItems);
      _loadProducts(showLoader: false);
      _productBillCounts = BillingProductRanking.withNewBill(
        _productBillCounts,
        savedItems.map((item) => item.productName),
      );
      DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);

      // The bill is complete: start a new one, then print what was recorded.
      if (!mounted) return;
      _clearBill();
      await _showBillPdfPreview(createdBill);
      if (replacement != null && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _showSnackbar(
        _replacementReturnSaved && _billItems.isNotEmpty
            ? '${_localizations.replacementReturnSaved} ($e)'
            : '${_localizations.error}: $e',
        isError: true,
      );
    } finally {
      resumeImports?.call();
      if (mounted) setState(() => _isSavingBill = false);
    }
  }

  void _updateLocalStock(List<BillItem> savedItems) {
    setState(() {
      for (final item in savedItems) {
        // Extract real productId from batch-specific key
        final realProductId = item.productId.split('_batch_').first;
        final index = _products.indexWhere((p) => p.id == realProductId);
        if (index != -1) {
          final p = _products[index];
          final newStock = p.currentStock - item.quantity;
          if (newStock > 0) {
            _products[index] = p.copyWith(currentStock: newStock);
          } else {
            _products.removeAt(index);
          }
        }
      }
    });
  }

  void _clearBill() {
    _disposeItemTokenInputs();
    _disposeExtraChargeDrafts();
    setState(() {
      _billItems.clear();
      _serviceCharges.clear();
      _customerNameController.clear();
      _customerContactController.clear();
      _patientNameController.clear();
      _doctorNameController.clear();
      _rxNumberController.clear();
      _notesController.clear();
      _discountController.clear();
      _receivedAmountController.clear();
      _cashTenderedController.clear();
      _desktopDiscountOpen = false;
      _discountValue = 0.0;
      _isPercentageDiscount = true;
      _extraChargesEnabled = false;
      _selectedCustomer = null;
      _autoFoundCustomerName = null;
      _receivedAmount = 0.0;
      _receivedExceedsTotal = false;
      _isFullPayment = true;
      _billPaymentMode = PaymentMode.cash;
      _showAddCustomerPrompt = false;
      _hasPhoneText = false;
      // Reset GST mode to default from settings
      _gstMode = _taxSettings.defaultGstMode;
      _userOverrodeGstMode = false;
    });
  }

  PaymentMode _paymentModeFromValue(String raw) {
    return PaymentModeExtension.fromString(raw);
  }

  Future<void> _holdCurrentBill() async {
    if (!_enableHoldBill || _billItems.isEmpty || _isSavingBill) return;
    final draft = HeldBillDraft(
      id: 'hold_${DateTime.now().microsecondsSinceEpoch}',
      heldAt: DateTime.now(),
      customerId: _selectedCustomer?['id'] as String?,
      customerName: _customerNameController.text.trim().isEmpty
          ? (_selectedCustomer?['fullName'] as String?)
          : _customerNameController.text.trim(),
      customerContact: _customerContactController.text.trim().isEmpty
          ? (_selectedCustomer?['contact'] as String?)
          : _customerContactController.text.trim(),
      items: List<BillItem>.from(_billItems),
      serviceCharges: List<BillServiceCharge>.from(_serviceCharges),
      discountValue: _discountValue,
      isPercentageDiscount: _isPercentageDiscount,
      extraChargesEnabled: _extraChargesEnabled,
      extraCharges: _extraChargeDrafts
          .map(
            (d) => {
              'label': d.labelController.text.trim(),
              'amount': double.tryParse(d.amountController.text.trim()) ?? 0.0,
            },
          )
          .where(
            (m) =>
                (m['label'] as String).isNotEmpty ||
                ((m['amount'] as double) > 0),
          )
          .toList(),
      gstMode: _gstMode,
      isFullPayment: _isFullPayment,
      receivedAmount: _receivedAmount,
      paymentMode: _billPaymentMode.value,
      notes: _billNotesText(),
    );
    try {
      await HeldBillStore.add(draft);
      if (!mounted) return;
      _clearBill();
      await _refreshHeldBillCount();
      _showSnackbar('Bill held · $_heldBillCount parked', isError: false);
    } catch (e) {
      if (!mounted) return;
      _showSnackbar('Could not hold bill: $e', isError: true);
    }
  }

  Future<void> _showHeldBillsSheet() async {
    if (!_enableHoldBill) return;
    final drafts = await HeldBillStore.loadAll();
    if (!mounted) return;
    if (drafts.isEmpty) {
      _showSnackbar('No held bills', kind: GlassyToastKind.warning);
      await _refreshHeldBillCount();
      return;
    }
    await showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) {
        return GlassDraggableSheet(
          initialChildSize: 0.55,
          minChildSize: 0.38,
          maxChildSize: 0.9,
          builder: (_, scrollController) {
            return ColoredBox(
              color: AppColors.scaffold(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppFormSheetHeader(
                    icon: Icons.pause_circle_outline_rounded,
                    title: 'Held bills (${drafts.length})',
                    subtitle: 'Continue to restore, or discard',
                  ),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: drafts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final d = drafts[i];
                        final when = DateFormat(
                          'dd MMM, hh:mm a',
                        ).format(d.heldAt);
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.inputFill(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.border(context),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      d.displayTitle,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: AppColors.primaryText(context),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '₹${d.itemsTotal.toStringAsFixed(2)}',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.actionBright(context),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${d.items.length} items · $when',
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
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        Navigator.pop(ctx);
                                        await _discardHeldBill(d.id);
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.toneRose,
                                        side: BorderSide(
                                          color: AppTheme.toneRose.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: const Text('Discard'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () async {
                                        Navigator.pop(ctx);
                                        await _resumeHeldBill(d);
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.action(
                                          context,
                                        ),
                                      ),
                                      child: const Text('Continue'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    await _refreshHeldBillCount();
  }

  Future<void> _discardHeldBill(String id) async {
    await HeldBillStore.remove(id);
    await _refreshHeldBillCount();
    if (mounted) {
      _showSnackbar('Held bill discarded', kind: GlassyToastKind.primary);
    }
  }

  Future<void> _resumeHeldBill(HeldBillDraft draft) async {
    if (_billItems.isNotEmpty) {
      final replace = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace current bill?'),
          content: const Text(
            'Your open cart has items. Continuing a held bill will replace them.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (replace != true) return;
    }

    _disposeItemTokenInputs();
    _disposeExtraChargeDrafts();

    Map<String, dynamic>? customer;
    final cid = draft.customerId;
    if (cid != null && cid.isNotEmpty) {
      for (final c in _customers) {
        if (c['id'] == cid) {
          customer = c;
          break;
        }
      }
      customer ??= {
        'id': cid,
        'fullName': draft.customerName ?? '',
        'contact': draft.customerContact ?? '',
      };
    }

    final restoredCharges = <_ExtraChargeDraft>[];
    for (final m in draft.extraCharges) {
      restoredCharges.add(
        _ExtraChargeDraft.restored(
          label: (m['label'] ?? '').toString(),
          amount: (m['amount'] as num?)?.toDouble() ?? 0,
        ),
      );
    }

    setState(() {
      _billItems
        ..clear()
        ..addAll(draft.items);
      _serviceCharges
        ..clear()
        ..addAll(draft.serviceCharges);
      _selectedCustomer = customer;
      _customerNameController.text = draft.customerName ?? '';
      _customerContactController.text = draft.customerContact ?? '';
      _autoFoundCustomerName = draft.customerName;
      _showAddCustomerPrompt = false;
      _hasPhoneText = (draft.customerContact ?? '').trim().isNotEmpty;
      _discountValue = draft.discountValue;
      _isPercentageDiscount = draft.isPercentageDiscount;
      _discountController.text = draft.discountValue > 0
          ? (draft.isPercentageDiscount
                ? draft.discountValue.toStringAsFixed(
                    draft.discountValue == draft.discountValue.roundToDouble()
                        ? 0
                        : 1,
                  )
                : draft.discountValue.toStringAsFixed(2))
          : '';
      _extraChargesEnabled =
          draft.extraChargesEnabled && _taxSettings.enableExtraCharges;
      if (_extraChargesEnabled) {
        _extraChargeDrafts.addAll(restoredCharges);
      } else {
        for (final c in restoredCharges) {
          c.dispose();
        }
      }
      _gstMode = _taxSettings.gstFeatureEnabled ? draft.gstMode : GstMode.noGst;
      _isFullPayment = draft.isFullPayment;
      _receivedAmount = draft.receivedAmount;
      _receivedAmountController.text = draft.receivedAmount > 0
          ? draft.receivedAmount.toStringAsFixed(2)
          : '';
      _billPaymentMode = _paymentModeFromValue(draft.paymentMode);
      _notesController.text = draft.notes ?? '';
    });

    if (_enableEmployeeToken) {
      for (final item in draft.items) {
        if (item.employeeToken != null) {
          _tokenControllerFor(item.productId, item.employeeToken);
        }
      }
    }

    await HeldBillStore.remove(draft.id);
    await _refreshHeldBillCount();
    if (mounted) {
      _showSnackbar(
        'Held bill restored — continue & Print when ready',
        kind: GlassyToastKind.primary,
      );
    }
  }

  Widget _holdActionsRow({bool compact = false}) {
    if (!_enableHoldBill) return const SizedBox.shrink();
    final showHold = _billItems.isNotEmpty;
    final showHeld = _heldBillCount > 0;
    if (!showHold && !showHeld) return const SizedBox.shrink();
    final action = AppColors.action(context);
    return Row(
      children: [
        if (showHold)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _isSavingBill ? null : _holdCurrentBill,
              icon: const Icon(Icons.pause_circle_outline_rounded, size: 18),
              label: Text(
                compact ? 'Hold' : 'Hold bill',
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryText(context),
                side: BorderSide(color: AppColors.border(context)),
                padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        if (showHold && showHeld) const SizedBox(width: 8),
        if (showHeld)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showHeldBillsSheet,
              icon: Icon(Icons.inbox_outlined, size: 18, color: AppColors.actionBright(context)),
              label: Text(
                'Held ($_heldBillCount)',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  color: AppColors.actionBright(context),
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.actionBright(context),
                side: BorderSide(color: action.withValues(alpha: 0.45)),
                padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String? _billNotesText() {
    final typed = _notesController.text.trim();
    return typed.isNotEmpty ? typed : null;
  }

  // Create PrintBillData from bill - no network calls, uses bill data directly
  // Employee token is intentionally omitted from printed bills.
  PrintBillData _createPrintBillData(Bill bill) {
    // Use bill's own pending amount as totalDueAmount (already computed at bill creation time)
    final double? totalDueAmount = bill.pendingAmount > 0
        ? bill.pendingAmount
        : null;
    return PrintBillData.fromBill(
      bill,
      totalDueAmount: totalDueAmount,
      employeeToken: null,
    );
  }

  /// Points are added after the bill, one bill at a time. They read the
  /// employee from the server, so the printed bill never waits for them.
  static Future<void> _pointsQueue = Future.value();

  void _awardTokenPoints(Map<int, double> salesByToken) {
    final repo = _employeeRepo;
    final amount = _employeeTokenAmount;
    final tokenQty = _employeeTokenQty;
    _pointsQueue = _pointsQueue.then((_) async {
      for (final entry in salesByToken.entries) {
        try {
          await repo.addSalesPoints(
            tokenNumber: entry.key,
            salesAmount: entry.value,
            amount: amount,
            tokenQty: tokenQty,
          );
        } catch (e) {
          debugPrint(
            '[Billing] Points for token ${entry.key} failed (non-blocking): $e',
          );
        }
      }
    });
  }

  // Show bill PDF preview with share/print options (like purchase report)
  static bool _previewOpen = false;

  Future<void> _showBillPdfPreview(Bill bill) async {
    if (_previewOpen) return;
    _previewOpen = true;
    try {
      await openBillPdfPreview(
        context: context,
        bill: bill,
        printData: _createPrintBillData(bill),
        shopRepository: _shopRepository,
        localizations: _localizations,
        onViewPaymentQr: () => showBillPaymentQrSheet(
          context: context,
          bill: bill,
          shopRepository: _shopRepository,
          showReceived: true,
        ),
      );
    } finally {
      _previewOpen = false;
    }
  }

  void _showSnackbar(
    String message, {
    bool isError = false,
    GlassyToastKind? kind,
    SnackBarAction? action,
  }) {
    if (!mounted) return;
    GlassyToast.show(context, message, isError: isError, kind: kind);
  }

  bool get _desktopBill => widget.isEmbedded && DesktopCanvas.wide(context);

  @override
  Widget build(BuildContext context) {
    final extras = _billExtras();
    if (_desktopBill) {
      return Scaffold(
        backgroundColor: ShellBackdrop.page(context),
        body: _buildDesktopBill(),
      );
    }
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: AppColors.accent(context),
              ),
            )
          : widget.isEmbedded
          ? Stack(
              children: [
                _buildMobileBillBody(extras),
                if (_showQuickStats) _buildQuickStatsPremiumPanel(),
              ],
            )
          : Column(
              children: [
                AppTopBar(
                  title: _replacement != null
                      ? _localizations.replaceProducts
                      : _localizations.createBill,
                  subtitle: _localizations.createAndPrintInvoices,
                  actions: [
                    if (_billItems.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTopBar.chipFill(context),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_billItems.length}',
                          style: AppTextStyle(
                            color: AppTopBar.onBar(context),
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    if (_enableHoldBill && _heldBillCount > 0)
                      Material(
                        color: AppTheme.transparent,
                        child: InkWell(
                          onTap: _showHeldBillsSheet,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppTopBar.chipFill(context),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppTopBar.chipBorder(context),
                              ),
                            ),
                            child: Text(
                              'Held $_heldBillCount',
                              style: AppTextStyle(
                                color: AppTopBar.onBar(context),
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Poppins',
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    AppTopBar.action(
                      icon: Icons.settings_rounded,
                      onTap: () async {
                        final result = await showAppPage<bool>(
                          context,
                          const BillSettingsPage(),
                        );
                        if (result == true) {
                          _loadBillSettings();
                        }
                      },
                    ),
                    AppTopBar.action(
                      icon: Icons.tune_rounded,
                      onTap: () {
                        showAppPage(context, const BillReportSettingsPage());
                      },
                    ),
                  ],
                ),
                if (_replacement case final replacement?)
                  BillReplacementSummary(
                    replacement: replacement,
                    credit: _returnCredit,
                    newTotal: _finalAmount,
                  ),
                Expanded(child: _buildMobileBillBody(extras)),
              ],
            ),
      bottomNavigationBar: _billItems.isEmpty ? null : _buildBottomBar(),
    );
  }

  /// Empty cart: Add Items on top, empty hint vertically centered below.
  /// With items: scrollable composer + extras (unchanged).
  Widget _buildMobileBillBody(List<Widget> extras) {
    if (_billItems.isEmpty) {
      return Column(
        children: [
          _buildAddItemsSection(),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: AppScrollPhysics.platform(),
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: _buildEmptyBillState(),
              ),
            ),
          ),
        ],
      );
    }
    return SingleChildScrollView(
      physics: AppScrollPhysics.platform(),
      child: RepaintBoundary(child: Column(children: [_buildBillComposer(), ...extras])),
    );
  }

  Widget _buildDesktopBill() {
    final size = MediaQuery.sizeOf(context);
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final showCustomer = _showCustomerOnBill || _generateBillViaContact;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WebPageHeading(
                  title: _localizations.newBillTitle,
                  subtitle: 'BILL-${day.replaceAll('-', '')}-DRAFT',
                  actions: widget.headingTools?.call() ?? const [],
                ),
                const SizedBox(height: 18),
                Expanded(child: _desktopItemsCard()),
                if (showCustomer || _isPharmacy) ...[
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: size.height * 0.42),
                    child: _desktopDetailsCard(showCustomer),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 20),
          SizedBox(
            width: size.width < 1200 ? 288 : 326,
            child: _buildDesktopSummaryCard(),
          ),
        ],
      ),
    );
  }

  Widget _desktopCard(Widget child) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border(context)),
      boxShadow: AppDepth.card(context),
    ),
    child: child,
  );

  /// Search box, bill lines and the charges below them.
  Widget _desktopItemsCard() {
    return _desktopCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: _desktopSearchRow(),
          ),
          Expanded(
            child: _billItems.isEmpty
                ? _buildDesktopEmptyBill()
                : SingleChildScrollView(
                    physics: AppScrollPhysics.platform(),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RepaintBoundary(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BillItemsDesktopTable(
                            items: _billItems,
                            products: _products,
                            availableBatches: _availableBatches,
                            localizations: _localizations,
                            showGst: _showGstOnBill,
                            showEmployeeToken: _enableEmployeeToken,
                            showSnackbar: _showSnackbar,
                            onItemRemoved: _disposeItemTokenInputs,
                            onClear: () {
                              _disposeItemTokenInputs();
                              setState(() => _billItems.clear());
                            },
                            onItemsChanged: (next) {
                              setState(() {
                                _billItems
                                  ..clear()
                                  ..addAll(next);
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_showExtraChargesOnBill)
                            _buildExtraChargesSection(compact: false),
                          if (_serviceCharges.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: _buildServiceChargesSection(),
                            ),
                          if (_showGstOnBill) _buildGstModeSection(),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _desktopSearchRow() {
    final accent = AppColors.actionBright(context);
    final focused = _indexNoFocusNode.hasFocus;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 50,
            padding: const EdgeInsets.only(left: 6, right: 14),
            decoration: BoxDecoration(
              color: AppColors.inputFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: focused ? accent : AppColors.border(context),
                width: 1.6,
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _showBarcodeScannerSheet,
                  tooltip: _localizations.scanBarcodeAction,
                  icon: Icon(CupertinoIcons.barcode, size: 21, color: accent),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: TextField(
                    controller: _indexNoController,
                    focusNode: _indexNoFocusNode,
                    cursorColor: accent,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primaryText(context),
                    ),
                    decoration: _desktopPlainInput(
                      _localizations.billSearchHint,
                      17,
                    ),
                    onChanged: (_) => _onPageIndexNoChanged(),
                    onSubmitted: (_) => _addProductByIndexNoOnPage(),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: () {
              if (_indexNoController.text.trim().isEmpty) {
                _showAddItemsPopup();
              } else {
                _addProductByIndexNoOnPage();
              }
            },
            style: _desktopMainButton(),
            child: Text(_localizations.addItemAction),
          ),
        ),
      ],
    );
  }

  ButtonStyle _desktopMainButton() => FilledButton.styleFrom(
    backgroundColor: AppColors.action(context),
    foregroundColor: AppTheme.white,
    disabledBackgroundColor: AppColors.accentSoft(context, 0.16),
    disabledForegroundColor: AppColors.secondaryText(context),
    padding: const EdgeInsets.symmetric(horizontal: 22),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    textStyle: const AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
  );

  /// Customer on the left; prescription on the right for a medical shop.
  Widget _desktopDetailsCard(bool showCustomer) {
    return _desktopCard(
      SingleChildScrollView(
        physics: AppScrollPhysics.platform(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showCustomer) Expanded(child: _desktopCustomer()),
            if (showCustomer && _isPharmacy) const SizedBox(width: 28),
            if (_isPharmacy) Expanded(child: _desktopPrescription()),
          ],
        ),
      ),
    );
  }

  Widget _desktopTitle(String text, {double size = 17}) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: AppColors.primaryText(context),
    ),
  );

  Widget _desktopCustomer() {
    final required = !_isFullPayment;
    final missing = required && _selectedCustomer == null;
    final Widget body;
    if (_selectedCustomer != null && !_generateBillViaContact) {
      body = _buildSelectedCustomerCard();
    } else if (_generateBillViaContact) {
      body = _buildPhoneInputField();
    } else {
      final find = _desktopLabelled(
        _localizations.findExistingCustomer,
        InkWell(
          onTap: _showCustomerPicker,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 40,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: _desktopFieldBox(error: missing),
            child: Text(
              _localizations.nameOrPhoneHint,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
        ),
      );
      final name = _desktopField(
        _localizations.name,
        _customerNameController,
        words: true,
      );
      final phone = _desktopPhone();
      body = _isPharmacy
          ? Column(
              children: [
                find,
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: name),
                    const SizedBox(width: 10),
                    Expanded(child: phone),
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: find),
                const SizedBox(width: 12),
                Expanded(child: name),
                const SizedBox(width: 12),
                Expanded(child: phone),
              ],
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 30,
          child: Row(
            children: [
              _desktopTitle(
                _generateBillViaContact
                    ? _localizations.phoneNumber
                    : _localizations.customer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _generateBillViaContact
                      ? _localizations.autoLinkByPhone
                      : required
                      ? _localizations.requiredLabel
                      : _localizations.optional,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: missing
                        ? AppTheme.red700
                        : AppColors.secondaryText(context),
                  ),
                ),
              ),
              if (_isLoadingCustomers)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (!_generateBillViaContact)
                _desktopLink(
                  '+ ${_localizations.add}',
                  () => _showAddCustomerDialog(
                    _customerContactController.text.trim(),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        body,
      ],
    );
  }

  Widget _desktopPhone() {
    Widget? suffix;
    if (_isSearchingCustomer) {
      suffix = const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (_hasPhoneText) {
      suffix = IconButton(
        icon: const Icon(Icons.close_rounded, size: 16),
        onPressed: () {
          _customerContactController.clear();
          setState(() {
            _autoFoundCustomerName = null;
            _selectedCustomer = null;
            _hasPhoneText = false;
            _showAddCustomerPrompt = false;
          });
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _desktopField(
          _localizations.phone,
          _customerContactController,
          isPhone: true,
          suffix: suffix,
        ),
        if (_autoFoundCustomerName != null) _buildCustomerFoundBadge(),
        if (_showAddCustomerPrompt && !_isSearchingCustomer)
          _buildAddCustomerPrompt(),
      ],
    );
  }

  Widget _desktopPrescription() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 30,
          child: Align(
            alignment: Alignment.centerLeft,
            child: _desktopTitle(_localizations.prescriptionTitle),
          ),
        ),
        const SizedBox(height: 8),
        _desktopField(
          _localizations.patientName,
          _patientNameController,
          words: true,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _desktopField(
                _localizations.doctorName,
                _doctorNameController,
                words: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _desktopField(_localizations.rxNumber, _rxNumberController),
            ),
          ],
        ),
      ],
    );
  }

  BoxDecoration _desktopFieldBox({bool error = false}) => BoxDecoration(
    color: AppColors.inputFill(context),
    borderRadius: BorderRadius.circular(11),
    border: Border.all(
      color: error ? AppTheme.toneRose : AppColors.border(context),
      width: 1.2,
    ),
  );

  /// For a field inside a box we draw: no borders from the theme.
  InputDecoration _desktopPlainInput([String hint = '', double size = 14]) =>
      InputDecoration(
        isCollapsed: true,
        filled: false,
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: size,
          color: AppColors.secondaryText(context),
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      );

  Widget _desktopLabelled(String label, Widget field) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.secondaryText(context),
        ),
      ),
      const SizedBox(height: 5),
      field,
    ],
  );

  Widget _desktopField(
    String label,
    TextEditingController controller, {
    bool words = false,
    bool isPhone = false,
    Widget? suffix,
  }) {
    final caps = words ? TextCapitalization.words : TextCapitalization.none;
    OutlineInputBorder line(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide(color: color, width: 1.2),
    );
    return _desktopLabelled(
      label,
      SizedBox(
        height: 40,
        child: TextField(
          controller: controller,
          textCapitalization: caps,
          keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
          inputFormatters: isPhone
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ]
              : AppTextCase.formatters(caps),
          textAlignVertical: TextAlignVertical.center,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            color: AppColors.primaryText(context),
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: AppColors.inputFill(context),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 14,
            ),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(maxHeight: 38),
            border: line(AppColors.border(context)),
            enabledBorder: line(AppColors.border(context)),
            focusedBorder: line(AppColors.actionBright(context)),
          ),
        ),
      ),
    );
  }

  Widget _desktopLink(String label, VoidCallback onTap) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: AppColors.actionBright(context),
      minimumSize: const Size(0, 30),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: const AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
  );

  /// Right side: amounts and payment scroll, Print stays at the bottom.
  Widget _buildDesktopSummaryCard() {
    final empty = _billItems.isEmpty;
    return _desktopCard(
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: AppScrollPhysics.platform(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _desktopTitle(_localizations.billSummaryTitle, size: 21),
                    const SizedBox(height: 14),
                    ..._desktopAmountLines(),
                    const SizedBox(height: 12),
                    _desktopTotal(),
                    const SizedBox(height: 18),
                    _desktopTitle(_localizations.payment, size: 16),
                    const SizedBox(height: 8),
                    _desktopPayToggle(),
                    const SizedBox(height: 18),
                    _desktopTitle(_localizations.expPaidVia, size: 16),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mode in const [
                          PaymentMode.cash,
                          PaymentMode.upi,
                          PaymentMode.card,
                          PaymentMode.online,
                          PaymentMode.cheque,
                        ])
                          _desktopPayMode(mode),
                      ],
                    ),
                    if (!_isFullPayment) ...[
                      const SizedBox(height: 16),
                      _buildReceivedAmountInputs(),
                    ] else if (!empty &&
                        _billPaymentMode == PaymentMode.cash) ...[
                      const SizedBox(height: 16),
                      _desktopCashChange(),
                    ],
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            if (empty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _localizations.addItemToPrint,
                  textAlign: TextAlign.center,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            if (_enableHoldBill && (!empty || _heldBillCount > 0)) ...[
              _holdActionsRow(compact: true),
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _isSavingBill || empty ? null : _saveBill,
                style: _desktopMainButton(),
                child: Text(_localizations.printBillAction),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: empty ? null : _showPrePrintPaymentQr,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.actionBright(context),
                  disabledForegroundColor: AppColors.secondaryText(context),
                  side: BorderSide(
                    color: empty
                        ? AppColors.border(context)
                        : AppColors.actionBright(context),
                    width: 1.2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(_localizations.showPaymentQr),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _desktopAmountLines() {
    final tax = _taxBreakdown;
    final base = _totalAmount - _discountAmount;
    final taxed = _gstMode == GstMode.excludeGst && tax != null
        ? base + tax.totalTaxAmount
        : base;
    final roundOff =
        _finalAmount - taxed - _extraChargesTotal - _serviceChargesTotal;
    String rupees(double v) => '₹${v.toStringAsFixed(2)}';
    String percent(String name, double rate) =>
        rate > 0 ? '$name (${rate.toStringAsFixed(1)}%)' : name;

    Widget line(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
          Text(
            value,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.primaryText(context),
            ),
          ),
        ],
      ),
    );

    return [
      line(_localizations.items, billItemsPieceCount(_billItems)),
      line(_localizations.subtotal, rupees(_totalAmount)),
      if (_discountAmount > 0)
        line(
          _isPercentageDiscount
              ? '${_localizations.discount} (${Qty.formatDisplay(_discountValue)}%)'
              : _localizations.discount,
          '-${rupees(_discountAmount)}',
          color: AppTheme.red700,
        ),
      if (tax != null && tax.hasAnyTax) ...[
        if (tax.cgstAmount > 0)
          line(percent('CGST', tax.cgstPercent), rupees(tax.cgstAmount)),
        if (tax.sgstAmount > 0)
          line(percent('SGST', tax.sgstPercent), rupees(tax.sgstAmount)),
        if (tax.otherTaxAmount > 0)
          line(
            tax.otherTaxName.isNotEmpty
                ? tax.otherTaxName
                : _localizations.gstTaxWord,
            rupees(tax.otherTaxAmount),
          ),
        line('Total tax', rupees(tax.totalTaxAmount)),
      ],
      for (final charge in _validExtraCharges)
        line(charge.label, rupees(charge.amount)),
      for (final charge in _serviceCharges)
        line(charge.description, rupees(charge.amount)),
      if (roundOff.abs() >= 0.01)
        line(_localizations.pdfBillRoundOff, rupees(roundOff)),
      if (_billItems.isNotEmpty)
        Wrap(
          spacing: 16,
          children: [
            _desktopLink(
              '+ ${_localizations.discount}',
              () => setState(
                () => _desktopDiscountOpen = !_desktopDiscountOpen,
              ),
            ),
            _desktopLink(
              '+ ${_localizations.serviceChargeAction}',
              _openAddServiceChargePage,
            ),
          ],
        ),
      if (_billItems.isNotEmpty && _desktopDiscountOpen) _desktopDiscount(),
    ];
  }

  Widget _desktopDiscount() {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final percent in const [true, false])
                _buildDiscountTypeButton(
                  label: percent ? '%' : '₹',
                  isSelected: _isPercentageDiscount == percent,
                  onTap: () => setState(() {
                    _isPercentageDiscount = percent;
                    _updateDiscount(_discountController.text);
                  }),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: _desktopFieldBox(),
                  child: TextField(
                    controller: _discountController,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: _updateDiscount,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryText(context),
                    ),
                    decoration: _desktopPlainInput(
                      _isPercentageDiscount
                          ? _localizations.enterPercent
                          : _localizations.enterAmount,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final rate in const [5.0, 10.0, 15.0, 20.0])
                _buildQuickDiscountChip('${rate.toInt()}%', rate, true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _desktopTotal() {
    final dark = AppColors.isDark(context);
    final color = dark ? AppTheme.white : AppColors.headerEnd(context);
    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: dark
            ? AppTheme.headerDarkStart
            : AppColors.accentSoft(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _localizations.total,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              color: color.withValues(alpha: 0.9),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '₹${_finalAmount.toStringAsFixed(2)}',
              key: const ValueKey('desktop-bill-total'),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 50,
                height: 1.25,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopPayToggle() {
    final dark = AppColors.isDark(context);
    Widget choice(String label, bool selected, VoidCallback onTap) => Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: !selected
              ? AppTheme.transparent
              : (dark ? AppTheme.darkAction : AppColors.card(context)),
          elevation: selected ? 1.5 : 0,
          shadowColor: AppTheme.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(11),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppColors.primaryText(context)
                      : AppColors.secondaryText(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          choice(_localizations.full, _isFullPayment, _setFullPayment),
          choice(_localizations.partial, !_isFullPayment, _setPartialPayment),
        ],
      ),
    );
  }

  Widget _desktopPayMode(PaymentMode mode) {
    final selected = _billPaymentMode == mode;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? AppColors.accentContainer(context)
            : AppColors.card(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? AppColors.actionBright(context)
                : AppColors.border(context),
            width: selected ? 1.8 : 1.2,
          ),
        ),
        child: InkWell(
          onTap: () => setState(() => _billPaymentMode = mode),
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              mode.displayName,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: selected
                    ? AppColors.primaryText(context)
                    : AppColors.secondaryText(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Cash handed over and the change to give back. Nothing here is saved.
  Widget _desktopCashChange() {
    final cash = double.tryParse(_cashTenderedController.text.trim());
    final change = cash == null ? 0.0 : cash - _dueNow;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: _desktopLabelled(
            _localizations.cashReceivedLabel,
            Container(
              height: 40,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: _desktopFieldBox(),
              child: TextField(
                key: const ValueKey('cash-received'),
                controller: _cashTenderedController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                onChanged: (_) => setState(() {}),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
                decoration: _desktopPlainInput(),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                change < 0
                    ? _localizations.cashStillDue
                    : _localizations.changeToReturn,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.secondaryText(context),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '₹${change.abs().toStringAsFixed(2)}',
                  key: const ValueKey('cash-change'),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: change < 0
                        ? AppTheme.red700
                        : AppColors.primaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryPayChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final dark = AppColors.isDark(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (dark ? AppTheme.darkAction : AppTheme.paletteFFD7EDE3)
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.transparent : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected
                ? (dark ? AppTheme.white : AppColors.actionBright(context))
                : AppColors.secondaryText(context),
          ),
        ),
      ),
    );
  }

  List<Widget> _billExtras() {
    if (_billItems.isEmpty) return const [];
    return [
      _buildBillItemsSection(),
      _buildMobileCheckoutStrip(),
      _buildBillOptionsPanel(),
      // Customer last: products + checkout first, name/phone before print.
      if (_showCustomerOnBill || _generateBillViaContact)
        _buildCollapsibleCustomerSection(),
      if (_isPharmacy) _buildPharmacyRxSection(),
      const SizedBox(height: 16),
    ];
  }

  /// Patient / doctor / Rx — only when Shop.isPharmacy (medical shops).
  Widget _buildPharmacyRxSection() {
    InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      hintText: label,
      hintStyle: AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: AppColors.fieldHint(context),
      ),
      labelStyle: AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: 13,
        color: AppColors.secondaryText(context),
      ),
      filled: true,
      fillColor: AppColors.inputFill(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border(context)),
          boxShadow: AppDepth.card(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _localizations.prescriptionDetails,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _patientNameController,
              textCapitalization: TextCapitalization.words,
              inputFormatters: AppTextCase.formatters(
                TextCapitalization.words,
              ),
              decoration: deco(_localizations.patientName),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _doctorNameController,
              textCapitalization: TextCapitalization.words,
              inputFormatters: AppTextCase.formatters(
                TextCapitalization.words,
              ),
              decoration: deco(_localizations.doctorName),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _rxNumberController,
              decoration: deco(_localizations.rxNumber),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Always-visible Full/Partial + Paid via so checkout is reachable without scrolling.
  Widget _buildMobileCheckoutStrip() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border(context)),
          boxShadow: AppDepth.card(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _localizations.payment,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: AppColors.chipFill(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildPaymentTypeButton(
                      label: _localizations.fullPayment,
                      isSelected: _isFullPayment,
                      icon: Icons.check_circle_outline_rounded,
                      onTap: _setFullPayment,
                    ),
                  ),
                  Expanded(
                    child: _buildPaymentTypeButton(
                      label: _localizations.partialPayment,
                      isSelected: !_isFullPayment,
                      icon: Icons.schedule_rounded,
                      onTap: _setPartialPayment,
                    ),
                  ),
                ],
              ),
            ),
            // Exactly below the buttons, so nobody scrolls to type the amount.
            if (!_isFullPayment) ...[
              const SizedBox(height: 10),
              _buildReceivedAmountInputs(),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in const [
                  PaymentMode.cash,
                  PaymentMode.upi,
                  PaymentMode.card,
                  PaymentMode.online,
                  PaymentMode.cheque,
                ])
                  _summaryPayChip(
                    label: mode.displayName,
                    selected: _billPaymentMode == mode,
                    onTap: () => setState(() => _billPaymentMode = mode),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _setFullPayment() {
    setState(() {
      _isFullPayment = true;
      _receivedAmount = _dueNow;
      _receivedAmountController.text = _dueNow.toStringAsFixed(2);
      _receivedExceedsTotal = false;
    });
  }

  void _setPartialPayment() {
    setState(() {
      // Tapping Partial again keeps the amount already typed.
      if (_isFullPayment) {
        _isFullPayment = false;
        _receivedAmount = 0.0;
        _receivedExceedsTotal = false;
        _receivedAmountController.clear();
      }
      _customerSectionExpanded = true;
    });
    if (_selectedCustomer == null &&
        _customerNameController.text.trim().isEmpty &&
        !_generateBillViaContact) {
      _showCustomerPicker().then((_) => _focusReceivedAmount());
    } else {
      _focusReceivedAmount();
    }
  }

  /// Brings the received amount into view and opens the keyboard for it.
  void _focusReceivedAmount() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _isFullPayment) return;
      // The picker may have opened "Add customer" on top.
      if (ModalRoute.of(context)?.isCurrent == false) return;
      final inputs = _receivedInputsKey.currentContext;
      if (inputs == null) return;
      await Scrollable.ensureVisible(
        inputs,
        alignment: 0.3,
        duration: const Duration(milliseconds: 200),
      );
      if (mounted && !_isFullPayment) _receivedAmountFocusNode.requestFocus();
    });
  }

  /// Collapsible block for optional charges, discount and GST.
  Widget _buildBillOptionsPanel() {
    final optionsCount = [
      if (_showExtraChargesOnBill) 1,
      1, // service charges always available
      1, // discount
      if (_showGstOnBill) 1,
    ].length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: AppTheme.transparent),
          child: ExpansionTile(
            key: ValueKey('opts_$_billOptionsExpanded'),
            initiallyExpanded: _billOptionsExpanded,
            onExpansionChanged: (open) =>
                setState(() => _billOptionsExpanded = open),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 2,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
            leading: Icon(
              Icons.tune_rounded,
              color: AppColors.actionBright(context),
              size: 22,
            ),
            title: Text(
              _localizations.billOptionsTitle,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppColors.primaryText(context),
              ),
            ),
            subtitle: Text(
              _localizations.billOptionsSubtitle(optionsCount),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
            children: [
              if (_showExtraChargesOnBill)
                _buildExtraChargesSection(compact: false),
              _buildServiceChargesSection(),
              _buildDiscountSection(showNestedSummary: false),
              if (_showGstOnBill) _buildGstModeSection(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddServiceChargePage() async {
    final result = await showAppPage<_ServiceChargeDraft>(
      context,
      const _AddServiceChargePage(),
    );

    if (result == null || !mounted) return;
    if (result.description.isEmpty || result.amount <= 0) return;

    setState(() {
      _serviceCharges.add(
        BillServiceCharge(
          id: 'svc_${DateTime.now().millisecondsSinceEpoch}',
          description: result.description,
          amount: result.amount,
        ),
      );
      if (_isFullPayment) {
        _receivedAmount = _dueNow;
        _receivedAmountController.text = _dueNow.toStringAsFixed(2);
      }
    });
  }

  Widget _buildServiceChargesSection() {
    final dark = AppColors.isDark(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: dark
              ? AppTheme.darkCard.withValues(alpha: 0.9)
              : AppTheme.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.handyman_outlined,
                  size: 18,
                  color: AppColors.actionBright(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Other Service Charges',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _openAddServiceChargePage,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.action(context),
                  ),
                ),
              ],
            ),
            if (_serviceCharges.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Text(
                  'Optional — labour, delivery, installation, etc.',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              )
            else ...[
              const SizedBox(height: 8),
              for (var i = 0; i < _serviceCharges.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _serviceCharges[i].description,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText(context),
                          ),
                        ),
                      ),
                      Text(
                        '₹${_serviceCharges[i].amount.toStringAsFixed(2)}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent(context),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        onPressed: () {
                          setState(() {
                            _serviceCharges.removeAt(i);
                            if (_isFullPayment) {
                              _receivedAmount = _dueNow;
                              _receivedAmountController.text = _dueNow
                                  .toStringAsFixed(2);
                            }
                          });
                        },
                        icon: const Icon(Icons.close, size: 18),
                        color: AppTheme.red,
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Services total  ₹${_serviceChargesTotal.toStringAsFixed(2)}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBillComposer() {
    // Product entry first — customer lives at the end of _billExtras.
    // Empty-state centering is handled by _buildMobileBillBody.
    return Column(children: [_buildAddItemsSection()]);
  }

  Widget _buildCollapsibleCustomerSection() {
    final hasCustomer =
        _selectedCustomer != null ||
        _customerNameController.text.trim().isNotEmpty ||
        (_generateBillViaContact &&
            _customerContactController.text.trim().isNotEmpty);
    final nameOrPhone = (_selectedCustomer?['fullName'] as String?)?.trim();
    final typedName = _customerNameController.text.trim();
    final typedPhone = _customerContactController.text.trim();
    final subtitle = !hasCustomer
        ? _localizations.customerOptionalHint
        : (nameOrPhone != null && nameOrPhone.isNotEmpty
              ? nameOrPhone
              : (typedName.isNotEmpty ? typedName : typedPhone));

    // Keep open when empty cart, partial credit, or no customer yet.
    final preferOpen =
        _billItems.isEmpty ||
        !_isFullPayment ||
        !hasCustomer ||
        _customerSectionExpanded;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: AppTheme.transparent),
          child: ExpansionTile(
            key: ValueKey('cust_$preferOpen'),
            initiallyExpanded: preferOpen,
            onExpansionChanged: (open) =>
                setState(() => _customerSectionExpanded = open),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 2,
            ),
            childrenPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.person_outline_rounded,
              color: AppColors.actionBright(context),
              size: 22,
            ),
            title: Text(
              _localizations.customer,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppColors.primaryText(context),
              ),
            ),
            subtitle: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
            children: [_buildCustomerSection(nested: true)],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopEmptyBill() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(44, 60),
              painter: _ReceiptPainter(
                AppColors.actionBright(context).withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 14),
            _desktopTitle(_localizations.scanFirstItem, size: 20),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 370),
              child: Text(
                _indexNoFocusNode.hasFocus
                    ? _localizations.scannerReady
                    : _localizations.scannerClickFirst,
                textAlign: TextAlign.center,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  height: 1.45,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyBillState() {
    final muted = AppColors.mutedText(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CustomPaint(
            painter: _DashedRRectPainter(muted.withValues(alpha: 0.55)),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Icon(Icons.receipt_long_outlined, color: muted, size: 28),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Your bill is empty',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Scan a barcode or type a product code to add the first item.',
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              height: 1.4,
              color: muted,
            ),
          ),
          if (_enableHoldBill && _heldBillCount > 0) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _showHeldBillsSheet,
              icon: const Icon(Icons.inbox_outlined, size: 18),
              label: Text('Continue held bill ($_heldBillCount)'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerSection({bool nested = false}) {
    // Determine if customer is required (partial payment selected)
    final isCustomerRequired = !_isFullPayment;

    return Container(
      margin: nested
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 6, 16, 6),
      decoration: BoxDecoration(
        color: nested ? AppColors.scaffold(context) : AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: isCustomerRequired && _selectedCustomer == null
            ? Border.all(color: AppTheme.toneRose, width: 2)
            : Border.all(color: AppColors.border(context)),
        boxShadow: nested
            ? null
            : [
                BoxShadow(
                  color: AppTheme.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.headerDarkStart,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: AppTheme.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          _generateBillViaContact
                              ? _localizations.phoneNumber
                              : isCustomerRequired
                              ? '${_localizations.customerOptional.replaceAll('(Optional)', '')}(Required)'
                              : 'Customer',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color:
                                isCustomerRequired && _selectedCustomer == null
                                ? AppTheme.error
                                : AppColors.primaryText(context),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _generateBillViaContact
                            ? _localizations.autoLinkByPhone
                            : isCustomerRequired
                            ? ''
                            : 'Optional',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_generateBillViaContact && !_isLoadingCustomers)
                  GestureDetector(
                    onTap: () {
                      final phone = _customerContactController.text.trim();
                      _showAddCustomerDialog(phone);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add,
                          color: AppColors.actionBright(context),
                          size: 18,
                        ),
                        SizedBox(width: 2),
                        Text(
                          'Add',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.actionBright(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_isLoadingCustomers)
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.accent(context),
                    ),
                  ),
              ],
            ),
          ),

          // Content Section
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                // Show selected customer info card (bold name + balance)
                if (_selectedCustomer != null && !_generateBillViaContact) ...[
                  _buildSelectedCustomerCard(),
                ] else if (_generateBillViaContact) ...[
                  // Show only phone number field when generate via contact is enabled
                  _buildPhoneInputField(),
                ] else ...[
                  // Normal customer section - tap to pick or enter manually
                  _buildCustomerPickerSection(isCustomerRequired),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedCustomerCard() {
    return Container(
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.action(context).withValues(alpha: 0.08),
            AppColors.action(context).withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.accentSoft(context, 0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.headerGradient(context),
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                (_selectedCustomer!['fullName'] as String? ??
                        '?')[0]
                    .toUpperCase(),
                style: AppTextStyle(
                  color: AppTheme.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedCustomer!['fullName'] ?? '-',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.accent(context),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.phone_rounded,
                      size: 12,
                      color: AppColors.mutedText(context),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        _selectedCustomer!['contact'] ?? '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ),
                  ],
                ),
                if ((_selectedCustomer!['pendingBalance'] as num?)
                            ?.toDouble() !=
                        null &&
                    (_selectedCustomer!['pendingBalance'] as num)
                            .toDouble() >
                        0) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.orange.withValues(
                        alpha: 0.1,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 12,
                          color: AppTheme.orange700,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'Due: ₹${(_selectedCustomer!['pendingBalance'] as num).toDouble().toStringAsFixed(2)}',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.orange700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() {
              _selectedCustomer = null;
              _customerNameController.clear();
              _customerContactController.clear();
              _showAddCustomerPrompt = false;
            }),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.red.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                color: AppTheme.error,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Phone input field for generate via contact mode
  Widget _buildPhoneInputField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.scaffold(context),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.accentSoft(context, 0.2)),
          ),
          child: TextField(
            controller: _customerContactController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            style: AppTextStyle(fontFamily: 'Poppins', fontSize: 12),
            decoration: InputDecoration(
              labelText: '${_localizations.enterPhoneNumber} *',
              hintText: '10 digit number',
              hintStyle: TextStyle(
                color: AppColors.fieldHint(context),
                fontSize: 11,
              ),
              counterText: '',
              labelStyle: TextStyle(
                color: AppColors.accent(context),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              prefixIcon: Container(
                margin: EdgeInsets.all(4),
                padding: EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context, 0.1),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Icon(
                  Icons.phone_rounded,
                  color: AppColors.accent(context),
                  size: 14,
                ),
              ),
              suffixIcon: _isSearchingCustomer
                  ? Padding(
                      padding: EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.accent(context),
                        ),
                      ),
                    )
                  : _hasPhoneText
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 16),
                      onPressed: () {
                        _customerContactController.clear();
                        setState(() {
                          _autoFoundCustomerName = null;
                          _selectedCustomer = null;
                          _hasPhoneText = false;
                        });
                      },
                      color: AppTheme.grey600,
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        if (_autoFoundCustomerName != null) _buildCustomerFoundBadge(),
        if (_showAddCustomerPrompt && !_isSearchingCustomer)
          _buildAddCustomerPrompt(),
      ],
    );
  }

  // Customer found badge
  Widget _buildCustomerFoundBadge() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.green.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_rounded,
              size: 14,
              color: AppTheme.green,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '${_localizations.customerColon} $_autoFoundCustomerName',
                style: const AppTextStyle(
                  fontSize: 12,
                  color: AppTheme.green,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Add customer prompt
  Widget _buildAddCustomerPrompt() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () {
          final phone = _customerContactController.text.trim();
          _showAddCustomerDialog(phone);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.orange.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_add_rounded,
                size: 14,
                color: AppTheme.orange700,
              ),
              const SizedBox(width: 6),
              Text(
                'Customer not found. Add new?',
                style: AppTextStyle(
                  fontSize: 12,
                  color: AppTheme.orange700,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 10,
                color: AppTheme.orange700,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Customer picker section (normal mode)
  Widget _buildCustomerPickerSection(bool isCustomerRequired) {
    return Column(
      children: [
        // Search existing customer button
        GestureDetector(
          onTap: _showCustomerPicker,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.inputFill(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isCustomerRequired
                    ? AppTheme.red200
                    : AppColors.border(context),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _localizations.searchExistingCustomer,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  Icons.search_rounded,
                  color: AppColors.mutedText(context),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Manual input fields
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildInputField(
                controller: _customerNameController,
                textCapitalization: TextCapitalization.words,
                label: _localizations.name,
                icon: Icons.person_outline_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildInputField(
                    controller: _customerContactController,
                    label: _localizations.phone,
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    suffixIcon: _isSearchingCustomer
                        ? Padding(
                            padding: EdgeInsets.all(10.0),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accent(context),
                              ),
                            ),
                          )
                        : _hasPhoneText
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _customerContactController.clear();
                              setState(() {
                                _autoFoundCustomerName = null;
                                _selectedCustomer = null;
                                _hasPhoneText = false;
                                _showAddCustomerPrompt = false;
                              });
                            },
                            color: AppTheme.grey,
                          )
                        : null,
                  ),
                  if (_autoFoundCustomerName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: AppTheme.green,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _autoFoundCustomerName!,
                              style: const AppTextStyle(
                                fontSize: 11,
                                color: AppTheme.green,
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_showAddCustomerPrompt && !_isSearchingCustomer)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: GestureDetector(
                        onTap: () {
                          final phone = _customerContactController.text.trim();
                          _showAddCustomerDialog(phone);
                        },
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_add_rounded,
                              size: 12,
                              color: AppTheme.orange700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Add new?',
                              style: AppTextStyle(
                                fontSize: 11,
                                color: AppTheme.orange700,
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Reusable input field widget — text/hint centered in the box.
  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    Widget? suffixIcon,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    final isPhone = keyboardType == TextInputType.phone;
    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.inputFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: TextField(
        controller: controller,
        textCapitalization: textCapitalization,
        keyboardType: keyboardType,
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        maxLength: isPhone ? 10 : null,
        inputFormatters: isPhone
            ? [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ]
            : AppTextCase.formatters(textCapitalization),
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          color: AppColors.primaryText(context),
          height: 1.2,
        ),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: TextStyle(
            color: AppColors.mutedText(context),
            fontSize: 14,
            height: 1.2,
          ),
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          suffixIcon: suffixIcon,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
        ),
      ),
    );
  }

  // Add product by product code, manufacturer barcode, or app barcode. USB barcode readers type into the Add Items field and send Enter.
  Future<void> _addProductByIndexNoOnPage({bool typing = false}) async {
    final indexText = _indexNoController.text.trim();
    if (indexText.isEmpty || _isResolvingScan) return;
    _debounceTimer?.cancel();

    Product? product =
        _productByBarcode[indexText] ??
        _productByBarcode[indexText.toLowerCase()];

    final indexNo = int.tryParse(indexText);
    if (product == null && indexNo != null) {
      product = _productByIndexNo[indexNo];
    }
    if (product == null && !typing && _desktopBill) {
      product = _productNamed(indexText);
    }

    // Fall back to full barcode service (manufacturer variants, generated EAN, etc.)
    final resolved = product;
    if (resolved == null) {
      _isResolvingScan = true;
      try {
        final scanned = await BarcodeService.instance.scanForBilling(indexText);
        if (!mounted) return;
        if (scanned != null) {
          _indexNoController.clear();
          _addScannedProductToBill(scanned);
          return;
        }
        // The barcode of a printed bill: the customer is back. Its details
        // open on top, so the bill being made stays as it is.
        if (BillBarcode.decode(indexText) != null &&
            widget.replacement == null &&
            AccessControlService.instance.canAccess(AppModule.invoices)) {
          final bill = await findBillForCode(context, indexText);
          if (!mounted) return;
          if (bill != null) {
            _indexNoController.clear();
            await showBillDetailsView(context, bill);
            if (mounted) _indexNoFocusNode.requestFocus();
            return;
          }
        }
      } finally {
        _isResolvingScan = false;
      }

      // Desktop: this box also takes a name, so a half-typed or misspelt one
      // stays. An unknown code is still refused, or the next scan joins it.
      final looksLikeName =
          !indexText.contains(RegExp(r'\d')) ||
          indexText.contains(' ') ||
          _matchesProductName(indexText);
      if (_desktopBill && looksLikeName) {
        if (!typing) {
          _indexNoController.clear();
          _showAddItemsPopup(search: indexText);
        }
        return;
      }

      _showSnackbar(
        indexNo != null
            ? '${_localizations.productNotFound} #$indexNo'
            : '${_localizations.productNotFound}: $indexText',
        kind: GlassyToastKind.warning,
      );
      _indexNoController.clear();
      _indexNoFocusNode.requestFocus();
      return;
    }

    // Check FIFO batch stock first (id aliases + name fallback; matches Availability)
    final productBatches = filterBatchesForProduct<PurchaseBatchEntity>(
      batches: _availableBatches.where((b) => b.quantityRemaining > 0),
      productId: resolved.id,
      productName: resolved.name,
      productCompanyName: resolved.companyName,
      batchProductId: (b) => b.productId,
      batchProductName: (b) => b.productName,
      batchCompanyName: (b) => b.companyName,
    )..sort((a, b) => a.purchaseDate.compareTo(b.purchaseDate));
    final effectiveStock = resolveEffectiveSaleStock(
      productId: resolved.id,
      productCurrentStock: resolved.currentStock,
      productName: resolved.name,
      productCompanyName: resolved.companyName,
      batches: productBatches.map(
        (b) => BillingStockBatch(
          productId: b.productId,
          productName: b.productName,
          companyName: b.companyName,
          quantityRemaining: b.quantityRemaining,
        ),
      ),
    );

    if (effectiveStock <= 0) {
      _showSnackbar(
        '${resolved.name} ${_localizations.outOfStock}',
        kind: GlassyToastKind.warning,
      );
      _indexNoController.clear();
      return;
    }

    // Show batch selection for all products with batches
    if (productBatches.isNotEmpty) {
      _indexNoController.clear();
      showAppBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppTheme.transparent,
        builder: (ctx) => BatchSelectionSheet(
          productName: resolved.name,
          productCode: resolved.indexNo,
          batches: productBatches,
          localizations: _localizations,
          existingBillItems: _billItems,
          cgstPercent: resolved.cgstPercent,
          sgstPercent: resolved.sgstPercent,
          hsnCode: resolved.hsnCode,
          unit: resolved.unit,
          packUnit: resolved.packUnit,
          unitsPerPack: resolved.unitsPerPack,
          packSalesPrice: resolved.packSalesPrice,
          baseSalesPrice: resolved.salesPrice,
          midUnitLevels: resolved.midUnitLevels,
          linkedUnits: resolved.linkedSaleUnits,
          defaultSalesUnit: resolved.defaultSalesUnit,
          storageLocation: MedicalStorageLocation.forBatchSheet(
            isPharmacy: _isPharmacy,
            storageLocation: resolved.storageLocation,
          ),
          onBatchSelected: (batch, quantity, sellUnit) {
            final uniqueKey = '${resolved.id}_batch_${batch.id}';
            final existingIndex = _billItems.indexWhere(
              (item) => item.productId == uniqueKey,
            );
            final pack = resolved.salePackFor(sellUnit);
            final sellingAsPack = PackUnitConversion.isSellingAsPack(
              sellUnit: sellUnit,
              baseUnit: resolved.unit,
              packUnit: pack.packUnit,
              unitsPerPack: pack.unitsPerPack,
            );
            final baseList = resolved.salesPrice > 0
                ? resolved.salesPrice
                : batch.sellingPrice;
            final linked = resolved.linkedUnitFor(sellUnit);
            final inner = resolved.innerFor(sellUnit);
            final lineSellPrice = linked != null
                ? linked.salePriceFrom(baseList) / linked.factorToStock
                : PackUnitConversion.sellPricePerBaseUnit(
                    baseSalesPrice: baseList,
                    packSalesPrice: pack.packSalesPrice,
                    sellingAsPack: sellingAsPack,
                    unitsPerPack: pack.unitsPerPack,
                  );
            setState(() {
              _ensureGstModeForProductTax(
                cgstPercent: resolved.cgstPercent,
                sgstPercent: resolved.sgstPercent,
                saleTaxInclusive: resolved.saleTaxInclusive,
              );
              if (existingIndex != -1) {
                final prev = _billItems[existingIndex];
                _billItems[existingIndex] = BillItem.create(
                  productId: uniqueKey,
                  productName: resolved.name,
                  companyName: batch.companyName.isNotEmpty
                      ? batch.companyName
                      : null,
                  sellingPrice: lineSellPrice,
                  purchasePrice: batch.purchasePrice,
                  quantity: quantity,
                  cgstPercent: resolved.cgstPercent,
                  sgstPercent: resolved.sgstPercent,
                  gstApplied: prev.gstApplied,
                  hsnCode: resolved.hsnCode,
                  unit: resolved.unit,
                  sellUnit: sellUnit,
                  unitsPerPack: pack.unitsPerPack,
                  innerUnit: inner.unit,
                  baseQtyPerInner: inner.factor,
                  employeeToken: prev.employeeToken,
                );
              } else {
                _billItems.add(
                  BillItem.create(
                    productId: uniqueKey,
                    productName: resolved.name,
                    companyName: batch.companyName.isNotEmpty
                        ? batch.companyName
                        : null,
                    sellingPrice: lineSellPrice,
                    purchasePrice: batch.purchasePrice,
                    quantity: quantity,
                    cgstPercent: resolved.cgstPercent,
                    sgstPercent: resolved.sgstPercent,
                    hsnCode: resolved.hsnCode,
                    unit: resolved.unit,
                    sellUnit: sellUnit,
                    unitsPerPack: pack.unitsPerPack,
                    innerUnit: inner.unit,
                    baseQtyPerInner: inner.factor,
                  ),
                );
              }
            });
            Navigator.pop(ctx);
            _showSnackbar(
              '${_localizations.added}: ${resolved.name}',
              isError: false,
            );
            _focusAfterProductAdded(uniqueKey);
          },
          onItemRemoved: (uniqueKey) {
            _disposeItemTokenInputs(uniqueKey);
            setState(() {
              _billItems.removeWhere((item) => item.productId == uniqueKey);
            });
          },
        ),
      );
      return;
    }

    // No batches - fallback to product-level data (child unit first)
    final fifoPurchasePrice = resolved.purchasePrice;
    final uniqueKey = resolved.id;
    final defaults = _quickAddSellDefaults(
      baseUnit: resolved.unit,
      packUnit: resolved.packUnit,
      unitsPerPack: resolved.unitsPerPack,
      baseSalesPrice: resolved.salesPrice,
      packSalesPrice: resolved.packSalesPrice,
      availableStock: effectiveStock,
      defaultSalesUnit: resolved.defaultSalesUnit,
      uomConversionsJson: resolved.uomConversionsJson,
      midUnitLevels: resolved.midUnitLevels,
    );

    // Add product - increment quantity if already in cart
    final existingIndex = _billItems.indexWhere(
      (item) => item.productId == uniqueKey,
    );
    setState(() {
      _ensureGstModeForProductTax(
        cgstPercent: resolved.cgstPercent,
        sgstPercent: resolved.sgstPercent,
        saleTaxInclusive: resolved.saleTaxInclusive,
      );
      if (existingIndex != -1) {
        final existing = _billItems[existingIndex];
        final step = billItemInSubUnit(existing)
            ? 0.1
            : existing.linkedUnitFactor ??
                  (billItemSellingAsPack(existing)
                      ? existing.unitsPerPack.toDouble()
                      : defaults.qtyStep);
        if (existing.quantity + step <= effectiveStock + Qty.epsilon) {
          _billItems[existingIndex] = BillItem.create(
            productId: uniqueKey,
            productName: resolved.name,
            companyName: resolved.companyName.isNotEmpty
                ? resolved.companyName
                : null,
            sellingPrice: existing.sellingPrice,
            purchasePrice: fifoPurchasePrice,
            quantity: existing.quantity + step,
            cgstPercent: resolved.cgstPercent,
            sgstPercent: resolved.sgstPercent,
            gstApplied: existing.gstApplied,
            hsnCode: resolved.hsnCode,
            unit: existing.unit ?? resolved.unit,
            sellUnit: existing.sellUnit ?? defaults.sellUnit,
            unitsPerPack: existing.unitsPerPack > 1
                ? existing.unitsPerPack
                : defaults.unitsPerPack,
            innerUnit: existing.innerUnit,
            baseQtyPerInner: existing.baseQtyPerInner,
            employeeToken: existing.employeeToken,
          );
        } else {
          _showSnackbar(
            billStockLimitMessage(
              localizations: _localizations,
              productName: resolved.name,
              available: effectiveStock,
              line: existing,
            ),
            kind: GlassyToastKind.warning,
          );
          _indexNoController.clear();
          return;
        }
      } else {
        if (defaults.initialBaseQty <= 0) {
          _showSnackbar(
            billStockLimitMessage(
              localizations: _localizations,
              productName: resolved.name,
              available: 0,
            ),
            kind: GlassyToastKind.warning,
          );
          _indexNoController.clear();
          return;
        }
        _billItems.add(
          BillItem.create(
            productId: uniqueKey,
            productName: resolved.name,
            companyName: resolved.companyName.isNotEmpty
                ? resolved.companyName
                : null,
            sellingPrice: defaults.sellingPricePerBase,
            purchasePrice: fifoPurchasePrice,
            quantity: defaults.initialBaseQty,
            cgstPercent: resolved.cgstPercent,
            sgstPercent: resolved.sgstPercent,
            hsnCode: resolved.hsnCode,
            unit: resolved.unit,
            sellUnit: defaults.sellUnit,
            unitsPerPack: defaults.unitsPerPack,
            innerUnit: defaults.unitsPerPack <= 1 && defaults.qtyStep != 1
                ? defaults.sellUnit
                : null,
            baseQtyPerInner: defaults.unitsPerPack <= 1
                ? defaults.qtyStep
                : null,
          ),
        );
      }
    });

    _showSnackbar('${_localizations.added}: ${resolved.name}', isError: false);

    // Clear input; focus this line's token (if needed) or index for next entry
    _indexNoController.clear();
    _focusAfterProductAdded(uniqueKey);
  }

  /// The only product with exactly this name, if there is one.
  Product? _productNamed(String text) {
    final name = text.trim().toLowerCase();
    final same = _allProducts
        .where((p) => p.name.trim().toLowerCase() == name)
        .take(2)
        .toList();
    return same.length == 1 ? same.single : null;
  }

  bool _matchesProductName(String text) {
    final part = text.trim().toLowerCase();
    return _allProducts.any((p) => p.name.toLowerCase().contains(part));
  }

  void _onPageIndexNoChanged() {
    _debounceTimer?.cancel();
    final text = _indexNoController.text.trim();
    if (text.isEmpty) return;
    // Short codes = product index (wait for typing). Longer = likely barcode wedge (fast pause).
    final delayMs = text.length >= 8 ? 200 : 800;
    _debounceTimer = Timer(Duration(milliseconds: delayMs), () {
      _addProductByIndexNoOnPage(typing: true);
    });
  }

  Widget _buildAddItemsSection({bool nested = false}) {
    // Hover and focus share the same highlight so the field never “flashes” a different color.
    final highlighted = _indexNoFocusNode.hasFocus || _addItemsSearchHovered;
    final accent = AppColors.actionBright(context);
    return Container(
      margin: nested
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 6, 16, 6),
      decoration: BoxDecoration(
        color: nested ? AppColors.scaffold(context) : AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.headerDarkStart,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    color: AppTheme.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _localizations.addItems,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        _localizations.quickAddByCodeOrSearch,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.text,
                    onEnter: (_) {
                      if (!_addItemsSearchHovered) {
                        setState(() => _addItemsSearchHovered = true);
                      }
                    },
                    onExit: (_) {
                      if (_addItemsSearchHovered) {
                        setState(() => _addItemsSearchHovered = false);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      curve: Curves.easeOut,
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: highlighted
                            ? accent.withValues(alpha: 0.08)
                            : AppColors.inputFill(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: highlighted
                              ? accent
                              : AppColors.border(context),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.barcode_reader,
                            size: 18,
                            color: highlighted
                                ? accent
                                : AppColors.mutedText(context),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _indexNoController,
                              focusNode: _indexNoFocusNode,
                              keyboardType: TextInputType.text,
                              cursorColor: accent,
                              mouseCursor: SystemMouseCursors.text,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryText(context),
                              ),
                              decoration: InputDecoration(
                                hintText: DesktopCanvas.isDesktopPlatform
                                    ? 'Scan barcode or enter product code'
                                    : 'Product code or barcode',
                                hintStyle: TextStyle(
                                  color: AppColors.mutedText(context),
                                  fontWeight: FontWeight.w400,
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                hoverColor: AppTheme.transparent,
                                fillColor: AppTheme.transparent,
                                filled: true,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (_) => _onPageIndexNoChanged(),
                              onSubmitted: (_) => _addProductByIndexNoOnPage(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _showAddItemsPopup,
                            child: Icon(
                              Icons.search_rounded,
                              color: highlighted
                                  ? accent
                                  : AppColors.mutedText(context),
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Material(
                  color: AppColors.action(context),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: _showBarcodeScannerSheet,
                    borderRadius: BorderRadius.circular(14),
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.barcode_reader,
                        color: AppTheme.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBillItemsSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.paletteFF1A2438,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppTheme.toneBlue,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _localizations.billItems,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        '${_billItems.length} ${_localizations.items.toLowerCase()} added',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _billItems.clear());
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.mutedText(context),
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          // Compact Items List
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: _billItems.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              thickness: 0.5,
              indent: 12,
              endIndent: 12,
              color: AppTheme.grey.withValues(alpha: 0.12),
            ),
            itemBuilder: (context, index) {
              final item = _billItems[index];
              final maxStock = resolveBillItemMaxStock(
                item: item,
                products: _products,
                availableBatches: _availableBatches,
                allProducts: _allProducts,
              );

              return Dismissible(
                key: Key('${item.productId}_$index'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  color: AppTheme.error,
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.white,
                    size: 20,
                  ),
                ),
                onDismissed: (_) {
                  _disposeItemTokenInputs(item.productId);
                  setState(() => _billItems.removeAt(index));
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.inputFill(context),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${index + 1}',
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.secondaryText(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.productName,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppColors.primaryText(context),
                                    height: 1.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                GestureDetector(
                                  onTap: () => _showEditSellPriceDialog(
                                    index: index,
                                    item: item,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        () {
                                          final p = displayUnitSellPrice(item);
                                          final unitLabel =
                                              item.displayUnit.isEmpty
                                              ? 'unit'
                                              : item.displayUnit;
                                          return '${MoneyFormat.rupee(p)} / $unitLabel';
                                        }(),
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.actionBright(context),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 12,
                                        color: AppColors.mutedText(context),
                                      ),
                                      if (item.cgstPercent > 0 ||
                                          item.sgstPercent > 0) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '${(item.cgstPercent + item.sgstPercent).toStringAsFixed(0)}%',
                                          style: const AppTextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 11,
                                            color: AppTheme.toneAmber,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            MoneyFormat.rupee(item.subtotal),
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: AppColors.primaryText(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () {
                              final step =
                                  billItemInSubUnit(item)
                                  ? 0.001
                                  : billItemUnitFactor(item);
                              if (item.quantity > step + Qty.epsilon) {
                                setState(() {
                                  _billItems[index] = item.copyWith(
                                    quantity: item.quantity - step,
                                    subtotal:
                                        item.sellingPrice *
                                        (item.quantity - step),
                                  );
                                });
                              } else {
                                _disposeItemTokenInputs(item.productId);
                                setState(() => _billItems.removeAt(index));
                              }
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.border(context),
                                ),
                              ),
                              child: Icon(
                                Icons.remove,
                                size: 16,
                                color: AppColors.primaryText(context),
                              ),
                            ),
                          ),
                          _InlineQuantityField(
                            item: item,
                            maxStock: maxStock,
                            onQuantityChanged: (newQty) {
                              setState(() {
                                _billItems[index] = item.copyWith(
                                  quantity: newQty,
                                  subtotal: item.sellingPrice * newQty,
                                );
                              });
                            },
                            onRemoveItem: () {
                              _disposeItemTokenInputs(item.productId);
                              setState(() => _billItems.removeAt(index));
                            },
                            onStockExceeded: () {
                              _showSnackbar(
                                billStockLimitMessage(
                                  localizations: _localizations,
                                  productName: item.productName,
                                  available: maxStock,
                                  line: item,
                                ),
                                kind: GlassyToastKind.warning,
                              );
                            },
                          ),
                          GestureDetector(
                            onTap: () {
                              final step =
                                  billItemInSubUnit(item)
                                  ? 0.001
                                  : billItemUnitFactor(item);
                              if (item.quantity + step <=
                                  maxStock + Qty.epsilon) {
                                setState(() {
                                  _billItems[index] = item.copyWith(
                                    quantity: item.quantity + step,
                                    subtotal:
                                        item.sellingPrice *
                                        (item.quantity + step),
                                  );
                                });
                              } else {
                                _showSnackbar(
                                  billStockLimitMessage(
                                    localizations: _localizations,
                                    productName: item.productName,
                                    available: maxStock,
                                    line: item,
                                  ),
                                  kind: GlassyToastKind.warning,
                                );
                              }
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: item.quantity < maxStock
                                    ? AppColors.action(context)
                                    : AppColors.chipFill(context),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.add,
                                size: 16,
                                color: item.quantity < maxStock
                                    ? AppTheme.white
                                    : AppColors.mutedText(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Sale unit choice: pack vs base (and kg/gm, ltr/ml)
                      if (_billItemHasSaleUnitChoices(item))
                        _buildInlineUnitSelector(
                          index: index,
                          item: item,
                          maxStock: maxStock,
                        ),
                      if (_enableEmployeeToken) ...[
                        const SizedBox(height: 8),
                        _buildItemEmployeeTokenField(index, item),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          // Footer with total
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border(context))),
            ),
            child: Row(
              children: [
                Text(
                  '$_totalQuantity ${_localizations.items.toLowerCase()}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: AppColors.secondaryText(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_localizations.subtotal}  ${MoneyFormat.rupee(_totalAmount)}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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

  Widget _buildItemEmployeeTokenField(int index, BillItem item) {
    final ctrl = _tokenControllerFor(item.productId, item.employeeToken);
    final focus = _tokenFocusFor(item.productId);
    final name = _itemTokenNames[item.productId];
    final linePts = EmployeeTokenSettings(
      enabled: true,
      amount: _employeeTokenAmount,
      tokenQty: _employeeTokenQty,
    ).pointsForSale(item.sellingPrice * item.quantity).toStringAsFixed(2);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.action(context).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 16,
                color: AppColors.actionBright(context),
              ),
              const SizedBox(width: 6),
              Text(
                'Emp token',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText(context),
                ),
              ),
              const Spacer(),
              Text(
                '+$linePts pts',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedText(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            focusNode: focus,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => _onItemTokenChanged(index, item.productId),
            decoration: InputDecoration(
              hintText: 'Token #',
              isDense: true,
              filled: true,
              fillColor: AppColors.card(context),
              prefixIcon: const Icon(Icons.tag_rounded, size: 18),
              suffixIcon: name != null
                  ? const Icon(
                      Icons.check_circle_rounded,
                      color: AppTheme.green,
                      size: 18,
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
            ),
          ),
          if (name != null) ...[
            const SizedBox(height: 4),
            Text(
              name,
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.green,
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _billItemHasSaleUnitChoices(BillItem item) {
    final base = item.unit?.toLowerCase() ?? '';
    if (base == 'kg' || base == 'ltr') return true;
    final product = _findProductById(item.productId);
    if (product == null) return false;
    return product.linkedSaleUnits.isNotEmpty ||
        PackUnitConversion.hasPack(
          packUnit: product.packUnit,
          unitsPerPack: product.unitsPerPack,
        );
  }

  BillItem _copyBillItemWithSaleUnit({
    required BillItem item,
    required String sellUnit,
    required double quantity,
    required double sellingPricePerBase,
    int? unitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    return BillItem.create(
      productId: item.productId,
      productName: item.productName,
      companyName: item.companyName,
      sellingPrice: sellingPricePerBase,
      purchasePrice: item.purchasePrice,
      quantity: quantity,
      cgstPercent: item.cgstPercent,
      sgstPercent: item.sgstPercent,
      gstApplied: item.gstApplied,
      hsnCode: item.hsnCode,
      unit: item.unit,
      sellUnit: sellUnit,
      unitsPerPack: unitsPerPack ?? item.unitsPerPack,
      innerUnit: innerUnit ?? item.innerUnit,
      baseQtyPerInner: baseQtyPerInner ?? item.baseQtyPerInner,
      employeeToken: item.employeeToken,
      batchLocalId: item.batchLocalId,
      batchNumber: item.batchNumber,
      expiryDate: item.expiryDate,
      mrp: item.mrp,
      drugSchedule: item.drugSchedule,
    );
  }

  void _applyCartSaleUnit({
    required int index,
    required BillItem item,
    required String newSellUnit,
    required double maxStock,
    String? packUnit,
    double? packSalesPrice,
    double? baseSalesPrice,
    int? catalogUnitsPerPack,
    String? innerUnit,
    double? baseQtyPerInner,
  }) {
    // Prefer catalog pack size / prices over a line stuck at unitsPerPack=1 so
    // Strip↔Tablet chips recalculate sellingPrice + subtotal (not label-only).
    final resolved = BillCartSaleUnit.apply(
      currentBaseQty: item.quantity,
      newSellUnit: newSellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      itemUnitsPerPack: item.unitsPerPack,
      catalogUnitsPerPack: catalogUnitsPerPack,
      baseSalesPrice: baseSalesPrice ?? item.sellingPrice,
      packSalesPrice: packSalesPrice,
      innerUnit: innerUnit ?? item.innerUnit,
      baseQtyPerInner: baseQtyPerInner ?? item.baseQtyPerInner,
      maxStock: maxStock,
    );
    setState(() {
      _billItems[index] = _copyBillItemWithSaleUnit(
        item: item,
        sellUnit: resolved.sellUnit,
        quantity: resolved.quantity,
        sellingPricePerBase: resolved.sellingPricePerBase,
        unitsPerPack: resolved.unitsPerPack,
        innerUnit: resolved.innerUnit,
        baseQtyPerInner: resolved.baseQtyPerInner,
      );
    });
  }

  Widget _saleUnitChip({
    required String label,
    required bool selected,
    required bool enabled,
    required VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        // Skip when already selected so retapping Item does not reset qty to 1.
        onTap: (enabled && !selected) ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.action(context)
                : enabled
                ? AppColors.action(context).withValues(alpha: 0.08)
                : AppColors.border(context),
            borderRadius: BorderRadius.circular(6),
            border: selected
                ? null
                : Border.all(
                    color: enabled
                        ? AppColors.action(context).withValues(alpha: 0.2)
                        : AppColors.border(context),
                  ),
          ),
          child: Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: selected
                  ? AppTheme.white
                  : enabled
                  ? AppColors.actionBright(context)
                  : AppColors.mutedText(context),
            ),
          ),
        ),
      ),
    );
  }

  // Pack ↔ base (and kg/gm, ltr/ml) sale unit chips on the cart line.
  Widget _buildInlineUnitSelector({
    required int index,
    required BillItem item,
    required double maxStock,
  }) {
    final product = _findProductById(item.productId);
    final baseUnit = (item.unit ?? product?.unit ?? 'pcs').trim();
    final baseLower = baseUnit.toLowerCase();
    final packUnit = (product?.packUnit ?? '').trim();
    final unitsPerPack = product?.unitsPerPack ?? item.unitsPerPack;
    final innerUnit = (product?.innerUnit ?? item.innerUnit ?? '').trim();
    final baseQtyPerInner = product?.baseQtyPerInner ?? item.baseQtyPerInner;
    final supportsPack = PackUnitConversion.hasPack(
      packUnit: packUnit.isEmpty ? null : packUnit,
      unitsPerPack: unitsPerPack,
    );
    final supportsInner = PackUnitConversion.hasNestedPack(
      innerUnit: innerUnit.isEmpty ? null : innerUnit,
      innerUnitsPerPack: product?.innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
    );
    final isKg = baseLower == 'kg';
    final isLtr = baseLower == 'ltr';
    final supportsSubUnit = isKg || isLtr;
    final subUnit = isKg ? 'gm' : (isLtr ? 'ml' : null);
    // Deeper nested levels (Bottle of Bunch → Box → Bottle → ml), smallest
    // first like the other chips. The inner unit already has its own chip.
    final deeperLevels = [
      for (final l in (product?.midUnitLevels ?? const <UnitLevel>[]).reversed)
        if (!supportsInner || l.unit.toLowerCase() != innerUnit.toLowerCase())
          l,
    ];
    final innerPack = product?.salePackFor(innerUnit);
    final currentSell = (item.sellUnit ?? baseUnit).trim();
    final currentLower = currentSell.toLowerCase();

    final quickOptions = [250, 500, 750];
    final currentInSubUnit = (item.quantity * 1000).round();
    final isCustomValue =
        supportsSubUnit &&
        !quickOptions.contains(currentInSubUnit) &&
        currentInSubUnit % 1000 != 0 &&
        (currentLower == 'gm' || currentLower == 'ml');

    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 30),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            // Base stock unit (Ltr / Kg / Tablet / …)
            _saleUnitChip(
              label: baseUnit,
              selected:
                  currentLower == baseLower &&
                  !(supportsPack && currentLower == packUnit.toLowerCase()) &&
                  !(supportsInner && currentLower == innerUnit.toLowerCase()),
              enabled: maxStock > Qty.epsilon,
              onTap: () => _applyCartSaleUnit(
                index: index,
                item: item,
                newSellUnit: baseUnit,
                maxStock: maxStock,
                packUnit: packUnit.isEmpty ? null : packUnit,
                packSalesPrice: product?.packSalesPrice,
                baseSalesPrice: (product != null && product.salesPrice > 0)
                    ? product.salesPrice
                    : item.sellingPrice,
                catalogUnitsPerPack: unitsPerPack,
                innerUnit: supportsInner ? innerUnit : null,
                baseQtyPerInner: supportsInner ? baseQtyPerInner : null,
              ),
            ),
            for (final linked
                in product?.linkedSaleUnits ?? const <ProductUomConversion>[])
              _saleUnitChip(
                label: linked.unit,
                selected: currentLower == linked.unit.toLowerCase(),
                enabled: maxStock > Qty.epsilon,
                onTap: () {
                  final perBase = product!.salesPrice > 0
                      ? product.salesPrice
                      : item.sellingPrice;
                  _applyCartSaleUnit(
                    index: index,
                    item: item,
                    newSellUnit: linked.unit,
                    maxStock: maxStock,
                    baseSalesPrice:
                        linked.salePriceFrom(perBase) / linked.factorToStock,
                    innerUnit: linked.unit,
                    baseQtyPerInner: linked.factorToStock,
                  );
                },
              ),
            for (final level in deeperLevels)
              _saleUnitChip(
                label: level.unit,
                selected: currentLower == level.unit.toLowerCase(),
                enabled: maxStock >= level.factor - Qty.epsilon,
                onTap: () => _applyCartSaleUnit(
                  index: index,
                  item: item,
                  newSellUnit: level.unit,
                  maxStock: maxStock,
                  packUnit: level.unit,
                  packSalesPrice: level.salesPrice,
                  baseSalesPrice: product!.salesPrice > 0
                      ? product.salesPrice
                      : item.sellingPrice,
                  catalogUnitsPerPack: level.factor,
                  innerUnit: supportsInner ? innerUnit : null,
                  baseQtyPerInner: supportsInner ? baseQtyPerInner : null,
                ),
              ),
            // Mid unit (Bottle) when nested pack is configured
            if (supportsInner)
              _saleUnitChip(
                label: innerUnit,
                selected: currentLower == innerUnit.toLowerCase(),
                enabled: maxStock >= (baseQtyPerInner ?? 1) - Qty.epsilon,
                onTap: () => _applyCartSaleUnit(
                  index: index,
                  item: item,
                  newSellUnit: innerUnit,
                  maxStock: maxStock,
                  packUnit: innerPack?.packUnit,
                  packSalesPrice: innerPack?.packSalesPrice,
                  baseSalesPrice: (product != null && product.salesPrice > 0)
                      ? product.salesPrice
                      : item.sellingPrice,
                  catalogUnitsPerPack: innerPack?.unitsPerPack ?? unitsPerPack,
                  innerUnit: innerUnit,
                  baseQtyPerInner: baseQtyPerInner,
                ),
              ),
            // Pack / container (Box, Bag, Strip…)
            if (supportsPack)
              _saleUnitChip(
                label: packUnit,
                selected: currentLower == packUnit.toLowerCase(),
                enabled: maxStock >= unitsPerPack - Qty.epsilon,
                onTap: () => _applyCartSaleUnit(
                  index: index,
                  item: item,
                  newSellUnit: packUnit,
                  maxStock: maxStock,
                  packUnit: packUnit,
                  packSalesPrice: product?.effectivePackSalesPrice,
                  baseSalesPrice: (product != null && product.salesPrice > 0)
                      ? product.salesPrice
                      : item.sellingPrice,
                  catalogUnitsPerPack: unitsPerPack,
                  innerUnit: supportsInner ? innerUnit : null,
                  baseQtyPerInner: supportsInner ? baseQtyPerInner : null,
                ),
              ),
            // Quick gm/ml for weight/volume products
            if (supportsSubUnit && subUnit != null) ...[
              ...quickOptions.map((grams) {
                final isSelected =
                    currentInSubUnit == grams && currentLower == subUnit;
                final qtyInBase = grams / 1000.0;
                final isAvailable = qtyInBase <= maxStock;
                return _saleUnitChip(
                  label: '$grams$subUnit',
                  selected: isSelected,
                  enabled: isAvailable,
                  onTap: () {
                    setState(() {
                      _billItems[index] = _copyBillItemWithSaleUnit(
                        item: item,
                        sellUnit: subUnit,
                        quantity: qtyInBase,
                        sellingPricePerBase:
                            product?.salesPrice ?? item.sellingPrice,
                      );
                    });
                  },
                );
              }),
              _saleUnitChip(
                label: '1$baseLower',
                selected:
                    item.quantity == 1.0 &&
                    (currentLower == 'kg' || currentLower == 'ltr'),
                enabled: maxStock >= 1,
                onTap: () {
                  setState(() {
                    _billItems[index] = _copyBillItemWithSaleUnit(
                      item: item,
                      sellUnit: baseUnit,
                      quantity: 1.0,
                      sellingPricePerBase:
                          product?.salesPrice ?? item.sellingPrice,
                    );
                  });
                },
              ),
              GestureDetector(
                onTap: () => _showCustomUnitDialog(
                  index: index,
                  item: item,
                  maxStock: maxStock,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isCustomValue
                        ? AppTheme.paletteFF7B68EE
                        : AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isCustomValue
                          ? AppTheme.paletteFF7B68EE
                          : AppColors.border(context),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_rounded,
                        size: 10,
                        color: isCustomValue
                            ? AppTheme.white
                            : AppColors.mutedText(context),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        isCustomValue ? '$currentInSubUnit$subUnit' : subUnit,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: isCustomValue
                              ? AppTheme.white
                              : AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Show custom unit entry dialog (supports decimals e.g. 7.250 gm)
  void _showCustomUnitDialog({
    required int index,
    required BillItem item,
    required double maxStock,
  }) {
    final unit = item.unit?.toLowerCase() ?? '';
    final isKg = unit == 'kg';
    final subUnit = isKg ? 'gm' : 'ml';

    final currentInSubUnit = item.quantity * 1000;
    final controller = TextEditingController(
      text: Qty.formatDisplay(currentInSubUnit),
    );
    String? errorText;
    final maxInSubUnit = maxStock * 1000;

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          void validate() {
            final value = Qty.parseOrZero(controller.text);
            setDialogState(() {
              if (value <= 0) {
                errorText = _localizations.enterValidAmount;
              } else if (value > maxInSubUnit) {
                errorText =
                    '${_localizations.maxStock}: ${Qty.formatDisplay(maxInSubUnit)}$subUnit';
              } else {
                errorText = null;
              }
            });
          }

          final typed = Qty.parseOrZero(controller.text);
          final liveBase = typed / 1000.0;
          final liveTotal = item.sellingPrice * liveBase;

          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              'Enter $subUnit',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText(context),
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  autofocus: true,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,3}'),
                    ),
                  ],
                  onTap: () {
                    controller.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: controller.text.length,
                    );
                  },
                  onChanged: (_) => validate(),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent(context),
                  ),
                  decoration: InputDecoration(
                    errorText: errorText,
                    hintText: 'e.g. 7.250',
                    suffixText: subUnit,
                    suffixStyle: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: AppColors.mutedText(context),
                    ),
                    filled: true,
                    fillColor: AppColors.scaffold(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Amount: ${MoneyFormat.rupee(liveTotal)}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.actionBright(context),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Max: ${Qty.formatDisplay(maxInSubUnit)}$subUnit (${Qty.formatDisplay(maxStock)}${isKg ? 'kg' : 'ltr'})',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  _localizations.cancel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: errorText == null
                    ? () {
                        final value = Qty.parseOrZero(controller.text);
                        if (value > 0) {
                          final qtyInBase = value / 1000.0;
                          setState(() {
                            _billItems[index] = BillItem.create(
                              productId: item.productId,
                              productName: item.productName,
                              companyName: item.companyName,
                              sellingPrice: item.sellingPrice,
                              purchasePrice: item.purchasePrice,
                              quantity: qtyInBase,
                              cgstPercent: item.cgstPercent,
                              sgstPercent: item.sgstPercent,
                              gstApplied: item.gstApplied,
                              hsnCode: item.hsnCode,
                              unit: item.unit,
                              sellUnit: subUnit,
                              unitsPerPack: item.unitsPerPack,
                              employeeToken: item.employeeToken,
                            );
                          });
                          Navigator.pop(ctx);
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _localizations.done,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppTheme.white,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Show dialog to edit sell price for a bill item
  void _showEditSellPriceDialog({required int index, required BillItem item}) {
    final priceController = TextEditingController(
      text: MoneyFormat.amount(displayUnitSellPrice(item)),
    );
    String? errorText;

    double toBaseSellPrice(double entered) => baseUnitSellPrice(item, entered);

    Product resolveProduct() {
      final realProductId = item.productId.split('_batch_').first;
      return _products.firstWhere(
        (p) => p.id == realProductId,
        orElse: () => Product(
          id: realProductId,
          indexNo: 0,
          name: item.productName,
          companyName: '',
          category: '',
          purchasePrice: item.purchasePrice,
          salesPrice: item.sellingPrice,
          currentStock: 0,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }

    double costPerBase() {
      final product = resolveProduct();
      return SalePricePolicy.resolveBillingCostPerBase(
        productPurchasePrice: product.purchasePrice,
        linePurchasePrice: item.purchasePrice,
      );
    }

    bool saleAboveCost(double enteredPerSellUnit) {
      return SalePricePolicy.isBillingSaleAboveCost(
        salePerSellUnit: toBaseSellPrice(enteredPerSellUnit),
        purchasePricePerBase: costPerBase(),
        sellingAsPack: false,
      );
    }

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          void validatePrice() {
            final price = double.tryParse(priceController.text) ?? 0;
            setDialogState(() {
              if (price <= 0) {
                errorText = _localizations.pleaseEnterValidPrice;
              } else if (!saleAboveCost(price)) {
                errorText = _localizations.salePriceMustExceedPurchasePrice;
              } else {
                errorText = null;
              }
            });
          }

          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.headerGradient(context),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentSoft(context, 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.currency_rupee_rounded,
                    color: AppTheme.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_localizations.edit} ${_localizations.price}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        item.productName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Info row showing current quantity and subtotal
                Container(
                  padding: EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.scaffold(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.grey.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _localizations.quantity,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                          Text(
                            item.displayQuantity,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppColors.accent(context),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: AppColors.border(context),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _localizations.subtotal,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                          Text(
                            () {
                              final entered =
                                  double.tryParse(priceController.text) ??
                                  displayUnitSellPrice(item);
                              final line =
                                  toBaseSellPrice(entered) * item.quantity;
                              return MoneyFormat.rupee(line);
                            }(),
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppTheme.blue700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Price input field
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  autofocus: true,
                  onChanged: (_) => validatePrice(),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent(context),
                  ),
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accent(context),
                    ),
                    errorText: errorText,
                    errorStyle: TextStyle(fontSize: 11),
                    filled: true,
                    fillColor: AppColors.scaffold(context),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.accent(context),
                        width: 2,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              // Reset to original button
              TextButton.icon(
                onPressed: () {
                  // Find original product price
                  final realProductId = item.productId.split('_batch_').first;
                  final product = _products.firstWhere(
                    (p) => p.id == realProductId,
                    orElse: () => Product(
                      id: realProductId,
                      indexNo: 0,
                      name: item.productName,
                      companyName: '',
                      category: '',
                      purchasePrice: 0,
                      salesPrice: item.sellingPrice,
                      currentStock: 0,
                      createdAt: DateTime.now(),
                      updatedAt: DateTime.now(),
                    ),
                  );
                  final reset = catalogUnitSellPrice(item, product);
                  priceController.text = MoneyFormat.amount(reset);
                  validatePrice();
                },
                icon: Icon(
                  Icons.refresh_rounded,
                  color: AppTheme.orange700,
                  size: 20,
                ),
                label: Text(
                  _localizations.reset,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppTheme.orange700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              // Cancel button
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  _localizations.cancel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Update button
              ElevatedButton(
                onPressed: errorText == null
                    ? () {
                        final entered =
                            double.tryParse(priceController.text) ?? 0;
                        if (entered <= 0 || !saleAboveCost(entered)) {
                          GlassyToast.warning(
                            context,
                            _localizations.salePriceMustExceedPurchasePrice,
                          );
                          validatePrice();
                          return;
                        }
                        final price = toBaseSellPrice(entered);
                        setState(() {
                          _billItems[index] = item.copyWith(
                            sellingPrice: price,
                            subtotal: price * item.quantity,
                          );
                        });
                        Navigator.pop(ctx);
                        _showSnackbar(
                          'Price updated to ${MoneyFormat.rupee(entered)}',
                          isError: false,
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  elevation: 0,
                ),
                child: Text(
                  _localizations.update,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExtraChargesSection({bool compact = false}) {
    return Container(
      margin: compact
          ? const EdgeInsets.fromLTRB(0, 0, 0, 12)
          : const EdgeInsets.fromLTRB(16, 6, 16, 6),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.headerDarkStart,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_card_rounded,
                    color: AppTheme.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Other charges',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        'Labour, loading, service…',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _extraChargesEnabled,
                  onChanged: (v) {
                    setState(() {
                      _extraChargesEnabled = v;
                      if (v && _extraChargeDrafts.isEmpty) {
                        _extraChargeDrafts.add(_ExtraChargeDraft());
                      }
                      if (!v) {
                        _disposeExtraChargeDrafts();
                      }
                    });
                  },
                ),
              ],
            ),
          ),
          if (_extraChargesEnabled) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                children: [
                  for (final draft in _extraChargeDrafts) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: draft.labelController,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: AppTextCase.formatters(
                              TextCapitalization.words,
                            ),
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryText(context),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Charge name',
                              hintStyle: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: AppColors.mutedText(context),
                              ),
                              filled: true,
                              fillColor: AppColors.inputFill(context),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.border(context),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.border(context),
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: draft.amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d{0,2}'),
                              ),
                            ],
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText(context),
                            ),
                            decoration: InputDecoration(
                              hintText: '0.00',
                              prefixText: '₹ ',
                              hintStyle: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: AppColors.mutedText(context),
                              ),
                              filled: true,
                              fillColor: AppColors.inputFill(context),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.border(context),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.border(context),
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        IconButton(
                          onPressed: _extraChargeDrafts.length <= 1
                              ? null
                              : () => _removeExtraChargeRow(draft.id),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _addExtraChargeRow,
                      icon: Icon(Icons.add_rounded, size: 18, color: AppColors.actionBright(context)),
                      label: Text(
                        'Add charge',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ),
                  ),
                  if (_extraChargesTotal > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Other charges: ₹${_extraChargesTotal.toStringAsFixed(2)}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDiscountSection({bool showNestedSummary = true}) {
    return Container(
      margin: showNestedSummary
          ? const EdgeInsets.fromLTRB(16, 6, 16, 6)
          : const EdgeInsets.fromLTRB(0, 0, 0, 12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.headerDarkStart,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.local_offer_outlined,
                    color: AppTheme.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _localizations.discount,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        _localizations.applyDiscountToBill,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_discountAmount > 0)
                  Text(
                    '-₹${_discountAmount.toStringAsFixed(2)}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: AppColors.actionBright(context),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    // Discount type toggle
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.chipFill(context),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDiscountTypeButton(
                            label: '%',
                            isSelected: _isPercentageDiscount,
                            onTap: () {
                              setState(() {
                                _isPercentageDiscount = true;
                                _updateDiscount(_discountController.text);
                              });
                            },
                          ),
                          _buildDiscountTypeButton(
                            label: '₹',
                            isSelected: !_isPercentageDiscount,
                            onTap: () {
                              setState(() {
                                _isPercentageDiscount = false;
                                _updateDiscount(_discountController.text);
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Discount input
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.inputFill(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border(context)),
                        ),
                        child: TextField(
                          controller: _discountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText(context),
                          ),
                          onChanged: _updateDiscount,
                          decoration: InputDecoration(
                            hintText: _isPercentageDiscount
                                ? _localizations.enterPercent
                                : _localizations.enterAmount,
                            hintStyle: TextStyle(
                              color: AppColors.mutedText(context),
                              fontSize: 12,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            border: InputBorder.none,
                            suffixIcon: _discountController.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.clear_rounded,
                                      size: 16,
                                      color: AppColors.mutedText(context),
                                    ),
                                    onPressed: () {
                                      _discountController.clear();
                                      _updateDiscount('');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Quick discount buttons
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildQuickDiscountChip('5%', 5, true),
                    _buildQuickDiscountChip('10%', 10, true),
                    _buildQuickDiscountChip('15%', 15, true),
                    _buildQuickDiscountChip('20%', 20, true),
                  ],
                ),
                // Summary
                if (_discountAmount > 0 ||
                    _taxBreakdown != null ||
                    _serviceCharges.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildBillSummaryCard(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Bill summary card
  Widget _buildBillSummaryCard() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.inputFill(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        children: [
          _buildSummaryRow(
            _localizations.subtotal,
            '₹${_totalAmount.toStringAsFixed(2)}',
          ),
          if (_discountAmount > 0) ...[
            const SizedBox(height: 8),
            _buildSummaryRow(
              '${_localizations.discountWithPercent} (${_discountPercent.toStringAsFixed(1)}%)',
              '-₹${_discountAmount.toStringAsFixed(2)}',
              valueColor: AppColors.action(context),
            ),
          ],
          if (_serviceCharges.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final charge in _serviceCharges) ...[
              _buildSummaryRow(
                charge.description,
                '₹${charge.amount.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
            ],
          ],
          // GST breakdown
          if (_taxBreakdown != null) ...[
            const SizedBox(height: 10),
            Divider(color: AppTheme.grey300, height: 1),
            const SizedBox(height: 10),
            if (_gstMode == GstMode.includeGst)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _localizations.pricesInclusiveOfGst,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
            if (_taxBreakdown!.cgstAmount > 0)
              _buildTaxRow(
                _taxBreakdown!.cgstPercent > 0
                    ? '${_localizations.cgst} (${_taxBreakdown!.cgstPercent.toStringAsFixed(1)}%)'
                    : _localizations.cgst,
                _taxBreakdown!.cgstAmount,
              ),
            if (_taxBreakdown!.sgstAmount > 0)
              _buildTaxRow(
                _taxBreakdown!.sgstPercent > 0
                    ? '${_localizations.sgst} (${_taxBreakdown!.sgstPercent.toStringAsFixed(1)}%)'
                    : _localizations.sgst,
                _taxBreakdown!.sgstAmount,
              ),
            if (_taxBreakdown!.igstAmount > 0)
              _buildTaxRow(
                _taxBreakdown!.igstPercent > 0
                    ? 'IGST (${_taxBreakdown!.igstPercent.toStringAsFixed(1)}%)'
                    : 'IGST',
                _taxBreakdown!.igstAmount,
              ),
            if (_taxBreakdown!.otherTaxAmount > 0)
              _buildTaxRow(
                _taxBreakdown!.otherTaxPercent > 0
                    ? '${_taxBreakdown!.otherTaxName.isNotEmpty ? _taxBreakdown!.otherTaxName : _localizations.totalTax} (${_taxBreakdown!.otherTaxPercent.toStringAsFixed(1)}%)'
                    : (_taxBreakdown!.otherTaxName.isNotEmpty
                          ? _taxBreakdown!.otherTaxName
                          : _localizations.totalTax),
                _taxBreakdown!.otherTaxAmount,
              ),
            const SizedBox(height: 4),
            _buildTaxRow(
              _localizations.totalTax,
              _taxBreakdown!.totalTaxAmount,
              isBold: true,
            ),
            if (_gstMode == GstMode.excludeGst)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _localizations.gstExtra,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppTheme.orange700,
                  ),
                ),
              ),
          ],
          if (_extraChargesTotal > 0) ...[
            const SizedBox(height: 10),
            for (final charge in _validExtraCharges) ...[
              _buildSummaryRow(
                charge.label,
                '₹${charge.amount.toStringAsFixed(2)}',
              ),
              const SizedBox(height: 6),
            ],
          ],
          SizedBox(height: 12),
          Divider(color: AppTheme.grey300, height: 1),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _localizations.finalTotal,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent(context),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.headerGradient(context),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '₹${_finalAmount.toStringAsFixed(2)}',
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Summary row helper
  Widget _buildSummaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            color: AppColors.secondaryText(context),
          ),
        ),
        Text(
          value,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }

  // Helper widget for displaying a tax row in the summary
  Widget _buildTaxRow(String label, double amount, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
              color: AppTheme.orange800,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
              color: AppTheme.orange800,
            ),
          ),
        ],
      ),
    );
  }

  // GST mode selection section
  Widget _buildGstModeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isCompositionDealer)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.orange50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.orange200),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppTheme.orange800),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _localizations.compositionBillingNoGst,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppTheme.orange800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          margin: EdgeInsets.fromLTRB(16, 8, 16, 8),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.grey.withValues(alpha: 0.1)),
            boxShadow: AppDepth.card(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Section Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.orange.withValues(alpha: 0.1),
                      AppTheme.orange.withValues(alpha: 0.05),
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppTheme.orange700, AppTheme.orange],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.orange.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.receipt_long_rounded,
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
                            _localizations.gstCalculationMode,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppColors.accent(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _localizations.selectTaxMethod,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Current mode indicator
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.orange50,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.orange200),
                      ),
                      child: Text(
                        _gstMode == GstMode.noGst
                            ? _localizations.noGst
                            : _gstMode == GstMode.includeGst
                            ? _localizations.incl
                            : _localizations.excl,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          color: AppTheme.orange800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Content
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _buildGstModeChip(
                      label: _localizations.billWithoutGst,
                      mode: GstMode.noGst,
                      icon: Icons.money_off_rounded,
                    ),
                    _buildGstModeChip(
                      label: _localizations.includeGstInTotal,
                      mode: GstMode.includeGst,
                      icon: Icons.arrow_downward_rounded,
                    ),
                    _buildGstModeChip(
                      label: _localizations.excludeGstFromTotal,
                      mode: GstMode.excludeGst,
                      icon: Icons.arrow_upward_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGstModeChip({
    required String label,
    required GstMode mode,
    required IconData icon,
  }) {
    final isSelected = _gstMode == mode;
    return GestureDetector(
      onTap: () {
        if (_isCompositionDealer) return;
        setState(() {
          _gstMode = mode;
          _userOverrodeGstMode = true;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(colors: [AppTheme.orange600, AppTheme.orange])
              : null,
          color: isSelected ? null : AppColors.scaffold(context),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: isSelected ? AppTheme.transparent : AppColors.border(context),
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.orange.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.white.withValues(alpha: 0.2)
                    : AppColors.border(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 14,
                color: isSelected ? AppTheme.white : AppColors.mutedText(context),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppTheme.white : AppTheme.grey700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Received / pending amounts of a partial payment. Shown right below the
  /// Full / Partial buttons on phones, and in the payment card on desktop.
  Widget _buildReceivedAmountInputs() {
    return Column(
      key: _receivedInputsKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _localizations.receivedAmount,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.scaffold(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.border(context),
                      ),
                    ),
                    child: TextField(
                      controller: _receivedAmountController,
                      focusNode: _receivedAmountFocusNode,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent(context),
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixText: '₹ ',
                        prefixStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedText(context),
                        ),
                        hintText: '0.00',
                        hintStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        errorText: _receivedExceedsTotal
                            ? 'Cannot exceed ${MoneyFormat.rupee(_dueNow)}'
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                      ),
                      onChanged: (value) {
                        // Live-clamp via shared PaymentAmountInput
                        // (same policy as receive-payment / cart).
                        final result = PaymentAmountInput.liveClamp(
                          rawText: value,
                          maxAmount: _dueNow,
                        );
                        if (result.exceeded &&
                            result.cappedDisplayText != null) {
                          _receivedAmountController
                              .value = TextEditingValue(
                            text: result.cappedDisplayText!,
                            selection: TextSelection.collapsed(
                              offset:
                                  result.cappedDisplayText!.length,
                            ),
                          );
                        }
                        setState(() {
                          _receivedExceedsTotal = result.exceeded;
                          _receivedAmount = result.clamped;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _localizations.pendingAmount,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _pendingAmount > 0
                            ? [
                                AppTheme.orange50,
                                AppTheme.orange100.withValues(
                                  alpha: 0.5,
                                ),
                              ]
                            : [
                                AppTheme.green50,
                                AppTheme.green100.withValues(
                                  alpha: 0.5,
                                ),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _pendingAmount > 0
                            ? AppTheme.orange300
                            : AppTheme.green300,
                      ),
                    ),
                    child: Text(
                      '₹ ${_pendingAmount.toStringAsFixed(2)}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _pendingAmount > 0
                            ? AppTheme.orange700
                            : AppTheme.green700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // Quick amount buttons
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildQuickAmountChip('25%', _dueNow * 0.25),
            _buildQuickAmountChip('50%', _dueNow * 0.50),
            _buildQuickAmountChip('75%', _dueNow * 0.75),
            _buildQuickAmountChip(_localizations.full, _dueNow),
          ],
        ),

        // Customer requirement notice for pending payment
        if (_pendingAmount > 0 && _selectedCustomer == null) ...[
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () {
              if (_generateBillViaContact) {
                // Focus the phone field
              } else {
                _showCustomerPicker();
              }
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.red50,
                    AppTheme.red100.withValues(alpha: 0.5),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.toneRose),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.red100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: AppTheme.red700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Customer details required for partial payment. Tap to select.',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.red800,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppTheme.red700,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentTypeButton({
    required String label,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(colors: AppColors.headerGradient(context))
              : null,
          color: isSelected ? null : AppTheme.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.accentSoft(context, 0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppTheme.white : AppColors.mutedText(context),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? AppTheme.white : AppColors.mutedText(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAmountChip(String label, double amount) {
    final isSelected = _receivedAmount == amount;
    return GestureDetector(
      onTap: () {
        setState(() {
          _receivedAmount = amount;
          _receivedExceedsTotal = false;
          _receivedAmountController.text = amount.toStringAsFixed(2);
          if (amount >= _dueNow) {
            _isFullPayment = true;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.action(context)
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.action(context) : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: isSelected ? AppTheme.white : AppTheme.grey700,
          ),
        ),
      ),
    );
  }

  Widget _buildDiscountTypeButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.action(context) : AppTheme.transparent,
          shape: BoxShape.circle,
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: isSelected
                ? AppTheme.white
                : AppColors.secondaryText(context),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickDiscountChip(String label, double value, bool isPercent) {
    final isSelected =
        _isPercentageDiscount == isPercent && _discountValue == value;
    return GestureDetector(
      onTap: () {
        setState(() {
          _isPercentageDiscount = isPercent;
          _discountValue = value;
          _discountController.text = value.toStringAsFixed(0);
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.action(context) : AppTheme.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.action(context)
                : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isSelected
                ? AppTheme.white
                : AppColors.secondaryText(context),
          ),
        ),
      ),
    );
  }

  void _updateDiscount(String value) {
    setState(() {
      if (value.isEmpty) {
        _discountValue = 0.0;
      } else {
        final parsed = double.tryParse(value) ?? 0.0;
        if (_isPercentageDiscount) {
          // Cap percentage at 100%
          _discountValue = parsed.clamp(0.0, 100.0);
        } else {
          // Cap flat discount at total amount
          _discountValue = parsed.clamp(0.0, _totalAmount);
        }
      }
    });
  }

  // ============ QUICK STATS FAB + OVERLAY ============

  Future<void> _loadQuickStats() async {
    try {
      final data = await _dashboardRepo.fetchDashboardData();
      if (mounted) {
        setState(() {
          _quickStatsData = data;
          _isLoadingQuickStats = false;
        });
      }
    } catch (e) {
      debugPrint('[BillingPage] Error loading quick stats: $e');
      if (mounted) setState(() => _isLoadingQuickStats = false);
    }
  }

  void _toggleQuickStats() {
    setState(() {
      _showQuickStats = !_showQuickStats;
    });
    // Load data on first open
    if (_showQuickStats && _quickStatsData == null) {
      setState(() => _isLoadingQuickStats = true);
      _loadQuickStats();
    }
  }

  // Premium glass-morphism Quick Stats Panel
  Widget _buildQuickStatsPremiumPanel() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: 0,
      child: GestureDetector(
        onTap: _toggleQuickStats, // Tap outside to close
        child: Container(
          color: AppTheme.black.withValues(alpha: 0.3),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Small spacing from top
                const SizedBox(height: 8),
                // Panel content - aligned to top
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Transform.translate(
                      offset: Offset(0, -20 * (1 - value)),
                      child: Opacity(
                        opacity: value.clamp(0.0, 1.0),
                        child: child,
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: GestureDetector(
                      onTap: () {}, // Prevent closing when tapping panel
                      child: _buildGlassyQuickStatsCard(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Glassy card with shining border
  Widget _buildGlassyQuickStatsCard() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.palette33FFFFFF,
            AppTheme.white60,
            AppTheme.palette4D1B4D3E,
            AppTheme.white60,
            AppTheme.palette33FFFFFF,
          ],
          stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
        ),
      ),
      padding: const EdgeInsets.all(2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.paletteD9FFFFFF,
                  AppTheme.paletteBFFFFFFF,
                  AppTheme.paletteCCF8FFFC,
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(width: 1.5, color: AppTheme.paletteCCFFFFFF),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.palette261B4D3E,
                  blurRadius: 40,
                  spreadRadius: 5,
                  offset: const Offset(0, 15),
                ),
                const BoxShadow(
                  color: AppTheme.paletteCCFFFFFF,
                  blurRadius: 20,
                  spreadRadius: -5,
                  offset: Offset(-5, -5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Compact Header
                _buildCompactHeader(),
                const SizedBox(height: 14),
                // Stats Grid - Compact 4 columns
                _isLoadingQuickStats
                    ? _buildQuickStatsPremiumShimmer()
                    : _buildQuickStatsGrid(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Compact header for Quick Stats
  Widget _buildCompactHeader() {
    return Row(
      children: [
        // Animated icon container
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: AppColors.headerGradient(context),
            ),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: AppColors.accentSoft(context, 0.4),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            Icons.dashboard_customize_rounded,
            color: AppTheme.white,
            size: 18,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            _localizations.quickActions,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.accent(context),
              letterSpacing: -0.3,
            ),
          ),
        ),
        // Close button with glass effect
        GestureDetector(
          onTap: _toggleQuickStats,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.accentSoft(context, 0.15)),
            ),
            child: Icon(
              Icons.close_rounded,
              color: AppColors.accent(context),
              size: 18,
            ),
          ),
        ),
      ],
    );
  }

  void _openSection(Widget page, int index) {
    if (WebShell.open(index)) {
      _loadQuickStats();
      return;
    }
    showAppPage(context, page).then((_) => _loadQuickStats());
  }

  // Premium compact 4-column stats grid (icon + name only)
  Widget _buildQuickStatsGrid() {
    final stats = [
      _QuickStatItem(
        icon: Icons.receipt_long_rounded,
        value: '',
        label: _localizations.invoices,
        color: AppTheme.paletteFF667EEA,
        gradient: [AppTheme.paletteFF667EEA, AppTheme.paletteFF764BA2],
        onTap: () {
          _toggleQuickStats();
          _openSection(const BillsListPage(), WebShell.invoices);
        },
      ),
      _QuickStatItem(
        icon: Icons.inventory_2_rounded,
        value: '',
        label: _localizations.products,
        color: AppTheme.paletteFFF093FB,
        gradient: [AppTheme.paletteFFF093FB, AppTheme.paletteFFF5576C],
        onTap: () {
          _toggleQuickStats();
          _openSection(const EnhancedProductPage(), WebShell.products);
        },
      ),
      _QuickStatItem(
        icon: Icons.local_shipping_rounded,
        value: '',
        label: _localizations.suppliers,
        color: AppTheme.coral,
        gradient: [AppTheme.coral, AppTheme.paletteFFEE5A24],
        onTap: () {
          _toggleQuickStats();
          _openSection(const EnhancedSupplierPage(), WebShell.suppliers);
        },
      ),
      _QuickStatItem(
        icon: Icons.business_rounded,
        value: '',
        label: _localizations.companies,
        color: AppTheme.purple,
        gradient: [AppTheme.purple, AppTheme.purple700],
        onTap: () {
          _toggleQuickStats();
          _openSection(const EnhancedCompanyPage(), WebShell.companies);
        },
      ),
      _QuickStatItem(
        icon: Icons.keyboard_return_rounded,
        value: '',
        label: 'P. Return',
        color: AppTheme.orange900,
        gradient: [AppTheme.orange900, AppTheme.amber800],
        onTap: () {
          _toggleQuickStats();
          _openSection(const PurchaseReturnScreen(), WebShell.purchaseReturn);
        },
      ),
      _QuickStatItem(
        icon: Icons.event_available_rounded,
        value: '',
        label: _localizations.orders,
        color: AppTheme.paletteFF6C63FF,
        gradient: [AppTheme.paletteFF6C63FF, AppTheme.paletteFF8B5CF6],
        onTap: () {
          _toggleQuickStats();
          _openSection(const EventOrderListPage(), WebShell.events);
        },
      ),
      _QuickStatItem(
        icon: Icons.request_quote_rounded,
        value: '',
        label: _localizations.quotations,
        color: AppTheme.blue800,
        gradient: [AppTheme.blue800, AppTheme.blue400],
        onTap: () {
          _toggleQuickStats();
          _openSection(const QuotationListPage(), WebShell.quotations);
        },
      ),
      _QuickStatItem(
        icon: Icons.barcode_reader,
        value: '',
        label: _localizations.barcode,
        color: AppTheme.teal600,
        gradient: [AppTheme.teal600, AppTheme.teal900],
        onTap: () {
          _toggleQuickStats();
          _openSection(const BarcodeGeneratorPage(), WebShell.barcode);
        },
      ),
      _QuickStatItem(
        icon: Icons.people_alt_rounded,
        value: '',
        label: _localizations.customers,
        color: AppColors.action(context),
        gradient: [AppColors.action(context), AppColors.primaryDark(context)],
        onTap: () {
          _toggleQuickStats();
          _openSection(const EnhancedCustomerPage(), WebShell.customers);
        },
      ),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: stats
          .asMap()
          .entries
          .map((entry) => _buildCompactStatChip(entry.value, entry.key))
          .toList(),
    );
  }

  // Compact stat chip with glass effect and shining border
  Widget _buildCompactStatChip(_QuickStatItem stat, int index) {
    return GestureDetector(
      onTap: stat.onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: Duration(milliseconds: 400 + (index * 50).clamp(0, 350)),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Transform.scale(scale: value, child: child);
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.white.withValues(alpha: 0.7),
                    AppTheme.white.withValues(alpha: 0.4),
                    stat.color.withValues(alpha: 0.15),
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
                border: Border.all(
                  color: AppTheme.white.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: stat.color.withValues(alpha: 0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: AppTheme.white.withValues(alpha: 0.6),
                    blurRadius: 6,
                    spreadRadius: -2,
                    offset: const Offset(-2, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icon with gradient glow
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: stat.gradient,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: stat.color.withValues(alpha: 0.4),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(stat.icon, color: AppTheme.white, size: 16),
                  ),
                  const SizedBox(height: 6),
                  // Label
                  Text(
                    stat.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: stat.color,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Premium shimmer loading for compact stats grid
  Widget _buildQuickStatsPremiumShimmer() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: List.generate(
        8,
        (index) => Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.chipFill(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.border(context),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final isDark = AppColors.isDark(context);
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 12,
        top: 10,
        bottom: widget.isEmbedded
            ? 10
            : MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.4 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _summaryPayChip(
                label: _localizations.full,
                selected: _isFullPayment,
                onTap: _setFullPayment,
              ),
              const SizedBox(width: 8),
              _summaryPayChip(
                label: _localizations.partial,
                selected: !_isFullPayment,
                onTap: _setPartialPayment,
              ),
              const Spacer(),
              if (_enableHoldBill && _heldBillCount > 0)
                TextButton(
                  onPressed: _showHeldBillsSheet,
                  child: Text(
                    'Held $_heldBillCount',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: AppColors.actionBright(context),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_totalQuantity ${_localizations.items.toLowerCase()}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                    Text(
                      '₹${_finalAmount.toStringAsFixed(2)}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (_enableHoldBill) ...[
                Material(
                  color: AppTheme.transparent,
                  child: InkWell(
                    onTap: _isSavingBill ? null : _holdCurrentBill,
                    borderRadius: BorderRadius.circular(28),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: AppColors.border(context)),
                        color: AppColors.inputFill(context),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.pause_circle_outline_rounded,
                            size: 18,
                            color: AppColors.primaryText(context),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Hold',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Material(
                color: AppTheme.transparent,
                child: InkWell(
                  onTap: _isSavingBill ? null : _showPrePrintPaymentQr,
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.border(context)),
                      color: AppColors.inputFill(context),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.qr_code_2_rounded,
                          size: 18,
                          color: AppColors.actionBright(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _localizations.paymentQr,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AppPillButton(
                label: _localizations.print,
                icon: Icons.print_rounded,
                loading: _isSavingBill,
                onPressed: _isSavingBill ? null : _saveBill,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Pre-print UPI QR for the amount being paid now (does not save or touch
  /// ledger). [collectAmount] is the amount chosen in the payment sheet.
  void _showPrePrintPaymentQr({double? collectAmount}) {
    if (_billItems.isEmpty) {
      _showSnackbar(
        _localizations.pleaseAddAtLeastOneItem,
        kind: GlassyToastKind.warning,
      );
      return;
    }
    if (_replacement != null && _dueNow <= 0) {
      _showSnackbar(
        _localizations.noAmountToSettle,
        kind: GlassyToastKind.warning,
      );
      return;
    }
    final qrAmounts = prePrintPaymentQrAmounts(
      isFullPayment: collectAmount == null && _isFullPayment,
      finalAmount: _dueNow,
      receivedAmount: collectAmount ?? _receivedAmount,
    );
    final draft = buildDraftBillForPaymentQr(
      finalAmount: _dueNow,
      totalAmount: _totalAmount,
      totalQuantity: _totalQuantity,
      customerId: _selectedCustomer?['id'] as String?,
      customerName: _customerNameController.text.trim().isNotEmpty
          ? _customerNameController.text.trim()
          : _selectedCustomer?['fullName'] as String?,
      customerContact: _customerContactController.text.trim().isNotEmpty
          ? _customerContactController.text.trim()
          : _selectedCustomer?['contact'] as String?,
      paidAmount: qrAmounts.paidAmount,
      pendingAmount: qrAmounts.pendingAmount,
      discountAmount: _discountAmount,
      discountPercent: _discountPercent,
      paymentStatus: qrAmounts.paymentStatus,
      paymentMode: _billPaymentMode.value,
    );
    showBillPaymentQrSheet(
      context: context,
      bill: draft,
      shopRepository: _shopRepository,
    );
  }

  Future<void> _showCustomerPicker() {
    // Refresh customers before showing picker
    _loadCustomers();

    return showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => _CustomerPickerBottomSheet(
        customers: _customers,
        localizations: _localizations,
        onCustomerSelected: (customer) {
          setState(() {
            _selectedCustomer = customer;
            _customerNameController.text = customer['fullName'] ?? '';
            _customerContactController.text = customer['contact'] ?? '';
            _showAddCustomerPrompt = false;
            _autoFoundCustomerName = customer['fullName'];
          });
          Navigator.pop(ctx);
        },
        onAddNew: () {
          Navigator.pop(ctx);
          final phone = _customerContactController.text.trim();
          _showAddCustomerDialog(phone);
        },
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;

  const _DashedRRectPainter(this.color);

  static const double radius = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final inset = paint.strokeWidth / 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inset,
            inset,
            size.width - paint.strokeWidth,
            size.height - paint.strokeWidth,
          ),
          Radius.circular(radius),
        ),
      );
    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _CustomerPickerBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> customers;
  final Function(Map<String, dynamic> customer) onCustomerSelected;
  final VoidCallback? onAddNew;
  final AppLocalizations localizations;

  const _CustomerPickerBottomSheet({
    required this.customers,
    required this.onCustomerSelected,
    this.onAddNew,
    required this.localizations,
  });

  @override
  State<_CustomerPickerBottomSheet> createState() =>
      _CustomerPickerBottomSheetState();
}

class _CustomerPickerBottomSheetState
    extends State<_CustomerPickerBottomSheet> {
  late List<Map<String, dynamic>> _filteredCustomers;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredCustomers = widget.customers;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterCustomers(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredCustomers = widget.customers;
      } else {
        final lowerQuery = query.toLowerCase();
        _filteredCustomers = widget.customers
            .where(
              (c) =>
                  (c['fullName'] as String).toLowerCase().contains(
                    lowerQuery,
                  ) ||
                  (c['contact'] as String).toLowerCase().contains(lowerQuery),
            )
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GlassDraggableSheet(
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      minChildSize: 0.38,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
          children: [
            AppFormSheetHeader(
              icon: Icons.person_outline_rounded,
              title: widget.localizations.selectCustomer,
              subtitle: widget.localizations.chooseFromExistingCustomers,
            ),
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _searchController,
                onChanged: _filterCustomers,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.fieldText(context),
                ),
                decoration: InputDecoration(
                  hintText: widget.localizations.searchByNameOrPhone,
                  hintStyle: TextStyle(color: AppColors.fieldHint(context)),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppColors.accent(context),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            _filterCustomers('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.scaffold(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SizedBox(height: 12),
            // Add New Customer button
            if (widget.onAddNew != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: GestureDetector(
                  onTap: widget.onAddNew,
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.accent(context),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      color: AppColors.accentSoft(context, 0.05),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_add,
                          color: AppColors.accent(context),
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Add New Customer',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.accent(context),
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (widget.onAddNew != null) const SizedBox(height: 12),
            // Customers list
            Expanded(
              child: _filteredCustomers.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person_outline,
                            size: 48,
                            color: AppTheme.grey400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.localizations.noCustomersFound,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              color: AppColors.mutedText(context),
                            ),
                          ),
                          if (widget.onAddNew != null) ...[
                            const SizedBox(height: 16),
                            TextButton.icon(
                              onPressed: widget.onAddNew,
                              icon: const Icon(Icons.person_add, size: 18),
                              label: const Text(
                                'Add New Customer',
                                style: AppTextStyle(fontFamily: 'Poppins'),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.action(context),
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: controller,
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _filteredCustomers.length,
                      itemBuilder: (context, index) {
                        final customer = _filteredCustomers[index];
                        return Container(
                          margin: EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.card(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.border(context),
                              width: 1,
                            ),
                          ),
                          child: Material(
                            color: AppTheme.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => widget.onCustomerSelected(customer),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: AppColors.action(
                                        context,
                                      ),
                                      child: Text(
                                        (customer['fullName'] as String)
                                                .isNotEmpty
                                            ? (customer['fullName']
                                                      as String)[0]
                                                  .toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                          color: AppTheme.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            customer['fullName'] ?? '',
                                            style: const AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            customer['contact'] ?? '-',
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              color: AppColors.mutedText(context),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Show pending balance if > 0
                                    if ((customer['pendingBalance'] as num?)
                                                ?.toDouble() !=
                                            null &&
                                        (customer['pendingBalance'] as num)
                                                .toDouble() >
                                            0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.red50,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          MoneyFormat.rupee(
                                            (customer['pendingBalance'] as num)
                                                .toDouble(),
                                          ),
                                          style: AppTextStyle(
                                            fontFamily: 'Poppins',
                                            color: AppTheme.red700,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.chevron_right,
                                      color: AppTheme.grey400,
                                    ),
                                  ],
                                ),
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
    );
  }
}

// Data class for Quick Stat items
class _QuickStatItem {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final List<Color> gradient;
  final VoidCallback? onTap;

  const _QuickStatItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.gradient,
    this.onTap,
  });
}

// Inline editable quantity field for bill items
class _InlineQuantityField extends StatefulWidget {
  final BillItem item;
  final double maxStock;
  final ValueChanged<double> onQuantityChanged;
  final VoidCallback onRemoveItem;
  final VoidCallback? onStockExceeded;

  const _InlineQuantityField({
    required this.item,
    required this.maxStock,
    required this.onQuantityChanged,
    required this.onRemoveItem,
    this.onStockExceeded,
  });

  @override
  State<_InlineQuantityField> createState() => _InlineQuantityFieldState();
}

class _InlineQuantityFieldState extends State<_InlineQuantityField> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _isEditing = false;
  bool _hasSubmitted = false; // Guard against double submission

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _getDisplayValue());
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(_InlineQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Refresh when qty or sell-unit basis changes (Box→Item often keeps base qty).
    if (!_isEditing &&
        billItemQtyDisplayBasisChanged(oldWidget.item, widget.item)) {
      _controller.text = _getDisplayValue();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      setState(() {
        _isEditing = true;
        _hasSubmitted = false; // Reset guard when gaining focus
      });
      // Select all text when focused for easy replacement
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      setState(() => _isEditing = false);
      // Only validate if not already submitted (via Enter key)
      if (!_hasSubmitted) {
        _validateAndSubmit();
      }
    }
  }

  // Get the display value based on unit conversion
  String _getDisplayValue() => billItemDisplayQtyText(widget.item);

  // Get the unit suffix for display
  String _getUnitSuffix() {
    final item = widget.item;
    return item.sellUnit ?? item.unit ?? '';
  }

  // Convert display value back to base unit quantity
  double _convertToBaseUnit(double displayQty) {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.displayToBaseQty(
      displayQty: displayQty,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  // Get max stock in display units
  double _getMaxStockInDisplayUnit() {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.maxStockInDisplayUnit(
      baseStock: widget.maxStock,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  void _validateAndSubmit() {
    _hasSubmitted = true; // Mark as submitted to prevent double calls

    final displayQty = Qty.tryParse(_controller.text);

    if (displayQty == null || displayQty <= 0) {
      // Invalid input - revert to original value
      _controller.text = _getDisplayValue();
      _focusNode.unfocus();
      return;
    }

    final maxDisplayStock = _getMaxStockInDisplayUnit();
    if (displayQty > maxDisplayStock + Qty.epsilon) {
      // Exceeds stock - cap at max and show feedback (never allow oversell).
      if (maxDisplayStock <= 0) {
        widget.onStockExceeded?.call();
        widget.onRemoveItem();
        return;
      }
      final baseQty = _convertToBaseUnit(maxDisplayStock);
      widget.onQuantityChanged(baseQty);
      _controller.text = Qty.formatDisplay(maxDisplayStock);
      widget.onStockExceeded?.call();
      _focusNode.unfocus();
      return;
    }

    // Valid quantity - convert and update
    final baseQty = _convertToBaseUnit(displayQty);

    // Check if quantity would be effectively zero (removed)
    if (baseQty < 0.0005) {
      widget.onRemoveItem();
      return;
    }

    widget.onQuantityChanged(baseQty);
    _focusNode.unfocus();
  }

  // Update quantity in real-time as user types — bill totals refresh immediately
  void _onTextChanged(String text) {
    final displayQty = Qty.tryParse(text);

    // Only update if it's a valid positive number
    if (displayQty == null || displayQty <= 0) {
      return; // Don't update for invalid input, let them keep typing
    }

    final maxDisplayStock = _getMaxStockInDisplayUnit();
    // Cap at max stock silently while typing
    final effectiveDisplayQty = displayQty > maxDisplayStock
        ? maxDisplayStock
        : displayQty;

    final baseQty = _convertToBaseUnit(effectiveDisplayQty);

    // Don't remove item while typing - that's too aggressive
    if (baseQty >= 0.0005) {
      widget.onQuantityChanged(baseQty);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unitSuffix = _getUnitSuffix();

    return Container(
      constraints: const BoxConstraints(minWidth: 72, maxWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
              ],
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.primaryText(context),
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 2,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: _onTextChanged,
              onSubmitted: (_) => _validateAndSubmit(),
            ),
          ),
          if (unitSuffix.isNotEmpty)
            Text(
              unitSuffix,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.secondaryText(context),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExtraChargeDraft {
  final String id;
  final TextEditingController labelController;
  final TextEditingController amountController;

  _ExtraChargeDraft()
    : id = 'chg_${DateTime.now().microsecondsSinceEpoch}',
      labelController = TextEditingController(),
      amountController = TextEditingController();

  _ExtraChargeDraft.restored({required String label, required double amount})
    : id = 'chg_${DateTime.now().microsecondsSinceEpoch}',
      labelController = TextEditingController(text: label),
      amountController = TextEditingController(
        text: amount > 0 ? amount.toStringAsFixed(2) : '',
      );

  BillExtraCharge toCharge() {
    return BillExtraCharge(
      id: id,
      label: labelController.text.trim(),
      amount: double.tryParse(amountController.text.trim()) ?? 0.0,
    );
  }

  void dispose() {
    labelController.dispose();
    amountController.dispose();
  }
}

class _ServiceChargeDraft {
  final String description;
  final double amount;

  const _ServiceChargeDraft({required this.description, required this.amount});
}

class _AddServiceChargePage extends StatefulWidget {
  const _AddServiceChargePage();

  @override
  State<_AddServiceChargePage> createState() => _AddServiceChargePageState();
}

class _AddServiceChargePageState extends State<_AddServiceChargePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descController;
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    _descController = TextEditingController();
    _amountController = TextEditingController();
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    final description = _descController.text.trim();
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    Navigator.of(
      context,
    ).pop(_ServiceChargeDraft(description: description, amount: amount));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: 'Other Service Charges',
            subtitle: 'Add to bill & ledger',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: RepaintBoundary(child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Add a service description and its charge. It will appear on the bill and customer ledger.',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _descController,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: AppTextCase.formatters(
                        TextCapitalization.words,
                      ),
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Service Description',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Enter service description';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Charges (₹)',
                        prefixText: '₹ ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (v) {
                        final amount = double.tryParse(v?.trim() ?? '');
                        if (amount == null || amount <= 0) {
                          return 'Enter a valid amount';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 28),
                    FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Add Charge'),
                    ),
                  ],
                ),
              )),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin receipt drawing of the empty bill on web and desktop.
class _ReceiptPainter extends CustomPainter {
  final Color color;

  const _ReceiptPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const teeth = 6;
    const bite = 5.0;
    final step = size.width / teeth;
    final path = Path()..moveTo(0, 0);
    for (var i = 1; i <= teeth; i++) {
      path.lineTo(step * i, i.isOdd ? bite : 0);
    }
    for (var i = teeth; i >= 0; i--) {
      path.lineTo(step * i, size.height - (i.isOdd ? bite : 0));
    }
    path.close();
    for (final y in const [0.38, 0.6]) {
      path
        ..moveTo(size.width * 0.24, size.height * y)
        ..lineTo(size.width * 0.76, size.height * y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ReceiptPainter old) => old.color != color;
}
