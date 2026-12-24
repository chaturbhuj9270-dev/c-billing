import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/event_order_settings_service.dart';
import '../../../../core/services/gst_mode_resolver.dart';
import '../../../../core/services/gst_settings_service.dart';
import '../../domain/entities/event_order.dart';
import '../../domain/entities/event_service_charge.dart';
import '../../domain/entities/sub_event.dart';
import '../../domain/entities/order_item.dart';
import '../../domain/utils/event_order_math.dart';
import '../cubit/event_order_cubit.dart';
import '../../domain/utils/event_order_quick_add_logic.dart';
import '../widgets/quick_add_order_sheets.dart';
import '../widgets/event_order_payment_qr_sheet.dart';
import '../../data/services/event_order_pdf_service.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../customer/offline/controllers/customer_offline_controller.dart';
import '../../../customer/offline/entities/customer_entity.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../../billing/domain/entities/bill_tax_settings.dart';
import '../../../billing/presentation/widgets/barcode_scanner_sheet.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_tab_bar.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';

// Event Management + Sales Order Screen Supports two modes: Event Mode (with sub-events) and Sales Order Mode (with products)
class EventOrderScreen extends StatefulWidget {
  final EventOrder? existingOrder; // null for create, non-null for edit
  final OrderType? initialMode;
  final String? preSelectedCustomerId;
  final String? preSelectedCustomerName;

  const EventOrderScreen({
    super.key,
    this.existingOrder,
    this.initialMode,
    this.preSelectedCustomerId,
    this.preSelectedCustomerName,
  });

  @override
  State<EventOrderScreen> createState() => _EventOrderScreenState();
}

class _EventOrderScreenState extends State<EventOrderScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late TabController _tabController;
  final _uuid = const Uuid();
  final _pdfService = EventOrderPdfService();
  bool _isPdfLoading = false;

  // Controllers
  final _customerNameController = TextEditingController();
  final _customerContactController = TextEditingController();
  final _customerAddressController = TextEditingController();
  final _orderNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _advanceController = TextEditingController(text: '0');
  final _eventChargesController = TextEditingController(text: '0');
  final _notesController = TextEditingController();

  // Product code quick add
  final _productCodeController = TextEditingController();
  final _productCodeFocusNode = FocusNode();

  // State
  OrderType _orderType = OrderType.event;
  DateTime _eventDate = DateTime.now().add(const Duration(days: 7));
  TimeOfDay _eventTime = const TimeOfDay(hour: 10, minute: 0);
  List<SubEvent> _subEvents = [];
  List<OrderItem> _orderItems = [];
  final List<EventServiceCharge> _serviceCharges = [];
  String? _selectedCustomerId;
  bool _isLoading = false;
  bool _advanceExceedsTotal = false;

  // Customer search
  List<CustomerEntity> _customers = [];
  bool _isSearchingCustomers = false;

  // Manual name / contact / address fields under the customer picker.
  bool _customerFieldsOpen = false;

  // Product search for Sales Order
  List<ProductEntity> _products = [];
  Map<int, ProductEntity> _productByIndexNo = {};

  // Custom fields for events
  final Map<String, TextEditingController> _customTextControllers = {};
  final Map<String, dynamic> _customFieldValues = {};

  // Sale GST parity with billing (BillTaxSettings + GstModeResolver).
  BillTaxSettings _taxSettings = BillTaxSettings.defaultSettings;
  GstMode _gstMode = GstMode.noGst;
  bool _userOverrodeGstMode = false;

  bool get _isEditing => widget.existingOrder != null;

  bool get _showOrderGstControls => _taxSettings.gstFeatureEnabled;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);

    // Initialize custom field controllers
    _initializeCustomFieldControllers();

    // Initialize with existing data or defaults
    if (_isEditing) {
      _loadExistingOrder();
    } else {
      _orderType = widget.initialMode ?? OrderType.event;
      _tabController.index = _orderType.index;

      // Pre-select customer if provided
      if (widget.preSelectedCustomerId != null) {
        _selectedCustomerId = widget.preSelectedCustomerId;
        _customerNameController.text = widget.preSelectedCustomerName ?? '';
        _loadCustomerDetails(widget.preSelectedCustomerId!);
      }
    }

    _loadProducts();
    _loadTaxSettings();
  }

  Future<void> _loadTaxSettings() async {
    await GstSettingsService.instance.init();
    final taxSettings = (await BillTaxSettings.load()).copyWith(
      defaultIncludeTax: GstSettingsService.instance.defaultSaleTaxInclusive,
    );
    if (!mounted) return;
    setState(() {
      _taxSettings = taxSettings;
      if (_isEditing) {
        _gstMode = _inferGstModeFromItems(
          _orderItems,
          fallback: taxSettings.gstFeatureEnabled
              ? taxSettings.defaultGstMode
              : GstMode.noGst,
        );
      } else {
        _gstMode = taxSettings.gstFeatureEnabled
            ? taxSettings.defaultGstMode
            : GstMode.noGst;
      }
    });
  }

  GstMode _inferGstModeFromItems(
    List<OrderItem> items, {
    required GstMode fallback,
  }) {
    if (!_taxSettings.gstFeatureEnabled) return GstMode.noGst;
    final taxed = items.where(
      (i) => i.gstApplied && (i.cgstPercent > 0 || i.sgstPercent > 0),
    );
    if (taxed.isEmpty) return fallback;
    if (taxed.any((i) => i.isTaxInclusive)) return GstMode.includeGst;
    return GstMode.excludeGst;
  }

  /// Same precedence as billing_page: manual toggle > product > shop default.
  void _ensureGstModeForProductTax({
    required double cgstPercent,
    required double sgstPercent,
    bool? saleTaxInclusive,
  }) {
    if (!_showOrderGstControls) return;
    if (_userOverrodeGstMode) return;
    if (cgstPercent <= 0 && sgstPercent <= 0) return;
    if (_gstMode != GstMode.noGst && saleTaxInclusive == null) return;
    _gstMode = GstModeResolver.resolveSaleMode(
      productInclusive: saleTaxInclusive,
      shopDefaultInclusive: _taxSettings.defaultIncludeTax,
    );
  }

  void _setOrderGstMode(GstMode mode) {
    setState(() {
      _gstMode = mode;
      _userOverrodeGstMode = true;
      _orderItems = _orderItems
          .map((item) => item.copyWith(gstMode: mode))
          .toList();
    });
  }

  OrderItem _orderItemFromEntity({
    required ProductEntity entity,
    required int quantity,
    double? rate,
    double discountPercent = 0.0,
  }) {
    _ensureGstModeForProductTax(
      cgstPercent: entity.cgstPercent,
      sgstPercent: entity.sgstPercent,
      saleTaxInclusive: entity.saleTaxInclusive,
    );
    return OrderItem.fromProductEntity(
      entity: entity,
      quantity: quantity,
      rate: rate,
      discountPercent: discountPercent,
      gstMode: _gstMode,
    );
  }

  OrderItem _orderItemFromProductData({
    required String productId,
    required String productName,
    required double rate,
    double cgstPercent = 0,
    double sgstPercent = 0,
    String? hsnCode,
    bool? saleTaxInclusive,
  }) {
    _ensureGstModeForProductTax(
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      saleTaxInclusive: saleTaxInclusive,
    );
    return OrderItem.fromProductData(
      id: _uuid.v4(),
      productId: productId,
      productName: productName,
      quantity: 1,
      rate: rate,
      discountPercent: 0,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      hsnCode: hsnCode,
      gstMode: _gstMode,
    );
  }

  void _initializeCustomFieldControllers() {
    final eventColumns = EventOrderSettingsService.instance.activeEventColumns;
    for (final column in eventColumns) {
      if (column.type == EventCustomColumnType.text ||
          column.type == EventCustomColumnType.number ||
          column.type == EventCustomColumnType.decimal) {
        _customTextControllers[column.id] = TextEditingController(
          text: column.defaultValue ?? '',
        );
      } else if (column.type == EventCustomColumnType.boolean) {
        _customFieldValues[column.id] = column.defaultValue == 'true';
      } else if (column.type == EventCustomColumnType.dropdown) {
        _customFieldValues[column.id] =
            column.defaultValue ??
            ((column.dropdownOptions?.isNotEmpty ?? false)
                ? column.dropdownOptions!.first
                : '');
      } else if (column.type == EventCustomColumnType.date) {
        _customFieldValues[column.id] = column.defaultValue;
      }
    }
  }

  void _loadExistingOrder() {
    final order = widget.existingOrder!;
    _orderType = order.orderType;
    _tabController.index = order.orderType.index;
    _selectedCustomerId = order.customerId;
    _customerNameController.text = order.customerName;
    _customerContactController.text = order.customerContact;
    _customerAddressController.text = order.customerAddress ?? '';
    _customerFieldsOpen = initialCustomerFieldsOpen(
      customerId: order.customerId,
      name: order.customerName,
    );
    _orderNameController.text = order.orderName;
    _descriptionController.text = order.description ?? '';
    _eventDate = order.eventDate;
    _eventTime = TimeOfDay.fromDateTime(order.eventDate);
    _locationController.text = order.eventLocation ?? '';
    _subEvents = List.from(order.subEvents);
    _orderItems = List.from(order.items);
    _serviceCharges
      ..clear()
      ..addAll(order.serviceCharges);
    _advanceController.text = MoneyFormat.amount(order.advanceAmount);
    _eventChargesController.text = MoneyFormat.amount(order.eventCharges);
    _notesController.text = order.notes ?? '';

    // Load custom field values from existing order
    final customData = order.customData;
    for (final entry in customData.entries) {
      final columnId = entry.key;
      final value = entry.value;
      if (_customTextControllers.containsKey(columnId)) {
        _customTextControllers[columnId]!.text = value?.toString() ?? '';
      } else {
        _customFieldValues[columnId] = value;
      }
    }
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      setState(() {
        _orderType = OrderType.values[_tabController.index];
      });
    }
  }

  Future<void> _loadCustomerDetails(String customerId) async {
    try {
      final controller = CustomerOfflineController.instance;
      final customer = await controller.getCustomerById(int.parse(customerId));
      if (customer != null && mounted) {
        setState(() {
          _customerContactController.text = customer.mobile;
          _customerAddressController.text = customer.address ?? '';
        });
      }
    } catch (e) {
      debugPrint('[EventOrderScreen] Error loading customer: $e');
    }
  }

  Future<void> _loadProducts() async {
    try {
      final controller = ProductOfflineController.instance;
      final products = await controller.getAllProducts();
      if (mounted) {
        setState(() {
          _products = products;
          // Build index lookup map for quick product code search
          _productByIndexNo = {
            for (final product in products)
              if (product.indexNo > 0) product.indexNo: product,
          };
        });
      }
    } catch (e) {
      debugPrint('[EventOrderScreen] Error loading products: $e');
    }
  }

  Future<void> _searchCustomers(String query) async {
    if (query.isEmpty) {
      setState(() => _customers = []);
      return;
    }

    setState(() => _isSearchingCustomers = true);
    try {
      final controller = CustomerOfflineController.instance;
      final customers = await controller.searchCustomers(query);
      if (mounted) {
        setState(() {
          _customers = customers;
          _isSearchingCustomers = false;
        });
      }
    } catch (e) {
      debugPrint('[EventOrderScreen] Error searching customers: $e');
      if (mounted) {
        setState(() => _isSearchingCustomers = false);
      }
    }
  }

  void _selectCustomer(CustomerEntity customer) {
    setState(() {
      // Prefer serverId; otherwise use local_<id> like the customer page.
      _selectedCustomerId = customer.serverId ?? 'local_${customer.id}';
      debugPrint(
        '[EventOrderScreen] Selected customer - serverId: ${customer.serverId}, localId: ${customer.id}, using: $_selectedCustomerId',
      );
      _customerNameController.text = customer.name;
      _customerContactController.text = customer.mobile;
      _customerAddressController.text = customer.address ?? '';
      _customers = [];
    });
  }

  double get _subEventsTotal {
    return _subEvents.fold(0.0, (total, e) => total + e.charges);
  }

  double get _productsTotal {
    return _orderItems.fold(0.0, (total, e) => total + e.total);
  }

  double get _eventCharges {
    return double.tryParse(_eventChargesController.text) ?? 0.0;
  }

  double get _serviceChargesTotal =>
      EventOrderMath.serviceChargesTotal(_serviceCharges);

  double get _totalAmount => EventOrderMath.computeTotalAmount(
        orderType: _orderType,
        eventCharges: _eventCharges,
        subEvents: _subEvents,
        items: _orderItems,
        serviceCharges: _serviceCharges,
      );

  double get _advanceAmount {
    return double.tryParse(_advanceController.text) ?? 0.0;
  }

  double get _remainingAmount => EventOrderMath.computeRemainingAmount(
        totalAmount: _totalAmount,
        advanceAmount: _advanceAmount,
      );

  bool get _advanceIsInvalid => !EventOrderMath.isAdvanceWithinTotal(
        advanceAmount: _advanceAmount,
        totalAmount: _totalAmount,
      );

  void _onAdvanceChanged(String value) {
    final parsed = double.tryParse(value) ?? 0.0;
    final total = _totalAmount;
    final exceeds = !EventOrderMath.isAdvanceWithinTotal(
      advanceAmount: parsed,
      totalAmount: total,
    );
    if (exceeds) {
      // Cap like billing received amount — advance can never exceed total.
      final capped = EventOrderMath.clampAdvanceAmount(
        advanceAmount: parsed,
        totalAmount: total,
      );
      final text = MoneyFormat.amount(capped);
      _advanceController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    setState(() => _advanceExceedsTotal = exceeds);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customerNameController.dispose();
    _customerContactController.dispose();
    _customerAddressController.dispose();
    _orderNameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _advanceController.dispose();
    _eventChargesController.dispose();
    _notesController.dispose();
    _productCodeController.dispose();
    _productCodeFocusNode.dispose();
    // Dispose custom field controllers
    for (final controller in _customTextControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // Collect custom field values into a single map
  Map<String, dynamic> _collectCustomData() {
    final customData = <String, dynamic>{};
    final eventColumns = EventOrderSettingsService.instance.activeEventColumns;

    for (final column in eventColumns) {
      if (_customTextControllers.containsKey(column.id)) {
        final value = _customTextControllers[column.id]!.text.trim();
        if (value.isNotEmpty) {
          if (column.type == EventCustomColumnType.number) {
            customData[column.id] = int.tryParse(value) ?? 0;
          } else if (column.type == EventCustomColumnType.decimal) {
            customData[column.id] = double.tryParse(value) ?? 0.0;
          } else {
            customData[column.id] = value;
          }
        }
      } else if (_customFieldValues.containsKey(column.id)) {
        final value = _customFieldValues[column.id];
        if (value != null && value.toString().isNotEmpty) {
          customData[column.id] = value;
        }
      }
    }

    return customData;
  }

  Future<void> _saveOrder() async {
    final l10n = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    // The customer name field can be collapsed under the picker; open it so
    // the validation message is visible.
    if (_customerNameController.text.trim().isEmpty) {
      setState(() => _customerFieldsOpen = true);
      _showWarningSnackBar(l10n.customerNameRequired);
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    // Advance must never exceed total (includes named service charges).
    if (_advanceIsInvalid) {
      setState(() => _advanceExceedsTotal = true);
      GlassyToast.show(
        context,
        l10n.advanceCannotExceedTotal,
        kind: GlassyToastKind.warning,
      );
      return;
    }

    // Products and sub-events are optional - removed validation

    setState(() => _isLoading = true);

    // Combine date and time for the main event
    final eventDateTime = DateTime(
      _eventDate.year,
      _eventDate.month,
      _eventDate.day,
      _eventTime.hour,
      _eventTime.minute,
    );

    try {
      final cubit = context.read<EventOrderCubit>();

      if (_isEditing) {
        // Extract local ID from order ID
        final orderId = widget.existingOrder!.id;
        final localId = orderId.startsWith('local_')
            ? int.parse(orderId.substring(6))
            : int.tryParse(orderId) ?? 0;

        await cubit.updateEventOrder(
          id: localId,
          orderType: _orderType,
          customerId: _selectedCustomerId,
          customerName: _customerNameController.text.trim(),
          customerContact: _customerContactController.text.trim(),
          customerAddress: _customerAddressController.text.trim().isEmpty
              ? null
              : _customerAddressController.text.trim(),
          orderName: _orderNameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          eventDate: eventDateTime,
          eventLocation: _locationController.text.trim().isEmpty
              ? null
              : _locationController.text.trim(),
          subEvents: _subEvents,
          items: _orderItems,
          eventCharges: _eventCharges,
          serviceCharges: List<EventServiceCharge>.from(_serviceCharges),
          advanceAmount: _advanceAmount,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          customData: _collectCustomData(),
        );
      } else {
        await cubit.createEventOrder(
          orderType: _orderType,
          customerId: _selectedCustomerId,
          customerName: _customerNameController.text.trim(),
          customerContact: _customerContactController.text.trim(),
          customerAddress: _customerAddressController.text.trim().isEmpty
              ? null
              : _customerAddressController.text.trim(),
          orderName: _orderNameController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          eventDate: eventDateTime,
          eventLocation: _locationController.text.trim().isEmpty
              ? null
              : _locationController.text.trim(),
          subEvents: _subEvents,
          items: _orderItems,
          eventCharges: _eventCharges,
          serviceCharges: List<EventServiceCharge>.from(_serviceCharges),
          advanceAmount: _advanceAmount,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          customData: _collectCustomData(),
        );
      }

      if (mounted) {
        Navigator.of(context).pop(true);
        final l10n = AppLocalizations.of(
          LanguageService.instance.currentLanguage,
        );
        GlassyToast.show(
          context,
          _isEditing ? l10n.orderUpdated : l10n.orderSaved,
        );
      }
    } catch (e) {
      debugPrint('[EventOrderScreen] Error saving order: $e');
      if (mounted) {
        _showErrorSnackBar(
          '${AppLocalizations.of(LanguageService.instance.currentLanguage).errorSavingOrder}: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    GlassyToast.show(context, message, isError: true);
  }

  void _showWarningSnackBar(String message) {
    GlassyToast.show(context, message, kind: GlassyToastKind.warning);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => EventOrderCubit(),
      child: Scaffold(
        backgroundColor: AppColors.scaffold(context),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildHeader(),
              // Lock mode when editing so type cannot flip mid-order.
              if (!_isEditing) _buildModeToggle(),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    DesktopCanvas.wide(context) ? 24 : 16,
                    12,
                    DesktopCanvas.wide(context) ? 24 : 16,
                    16,
                  ),
                  child: _buildFormBody(),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildSummaryBar(),
      ),
    );
  }

  Widget _buildFormBody() {
    final identity = <Widget>[
      _buildZoneLabel('1. Customer & details'),
      const SizedBox(height: 8),
      _buildCustomerSection(),
      const SizedBox(height: 16),
      _buildOrderDetailsSection(),
      if (_orderType == OrderType.event) ...[
        const SizedBox(height: 16),
        _buildCustomFieldsSection(),
      ],
    ];

    // Other service charges sit after products (billing parity), before advance.
    // Always shown for both event and salesOrder — optional empty list, not settings-gated.
    final composition = <Widget>[
      _buildZoneLabel(
        _orderType == OrderType.event
            ? '2. Sub-events, products & charges'
            : '2. Products & charges',
      ),
      const SizedBox(height: 8),
      if (_orderType == OrderType.event) ...[
        _buildSubEventsSection(),
        const SizedBox(height: 16),
        _buildEventProductsSection(),
      ] else
        _buildSalesOrderSection(),
      const SizedBox(height: 16),
      _buildServiceChargesSection(),
      if (_orderType == OrderType.event) ...[
        const SizedBox(height: 16),
        _buildEventChargesSection(),
      ],
      if (_subEvents.isNotEmpty ||
          _orderItems.isNotEmpty ||
          _serviceCharges.isNotEmpty ||
          (_orderType == OrderType.event && _eventCharges > 0)) ...[
        const SizedBox(height: 16),
        _buildGrandTotalSection(),
      ],
    ];

    final money = <Widget>[
      _buildZoneLabel('3. Payment & notes'),
      const SizedBox(height: 8),
      _buildAdvanceSection(),
      const SizedBox(height: 16),
      _buildNotesSection(),
    ];

    if (DesktopCanvas.wide(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: identity,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...composition,
                    const SizedBox(height: 20),
                    ...money,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 100),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...identity,
        const SizedBox(height: 20),
        ...composition,
        const SizedBox(height: 20),
        ...money,
        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildZoneLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: AppTextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        fontFamily: 'Poppins',
        letterSpacing: 0.8,
        color: AppColors.mutedText(context),
      ),
    );
  }

  BoxDecoration _formCardDecoration() {
    final isDark = AppColors.isDark(context);
    return BoxDecoration(
      color: isDark ? AppTheme.darkElevated : AppTheme.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: isDark ? AppTheme.darkBorder : AppColors.border(context),
      ),
    );
  }

  Widget _sectionHeading(IconData icon, String title, {Color? color}) {
    final isDark = AppColors.isDark(context);
    final accent = color ?? AppColors.actionBright(context);
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.22 : 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: AppColors.primaryText(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: AppTextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        fontFamily: 'Poppins',
        color: AppColors.secondaryText(context),
      ),
    );
  }

  Widget _buildHeader() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final titleText = _isEditing
        ? (_orderType == OrderType.event ? l10n.editEvent : l10n.editOrder)
        : (_orderType == OrderType.event ? l10n.newEvent : l10n.newOrder);
    return AppTopBar(
      title: titleText,
      subtitle: _isEditing
          ? (_orderType == OrderType.event
                ? 'Update event, products & advance'
                : 'Update products & advance')
          : (_orderType == OrderType.event
                ? 'Customer → schedule → payment'
                : 'Customer → products → payment'),
      actions: [
        if (_isEditing && widget.existingOrder != null) ...[
          AppTopBar.action(
            icon: Icons.qr_code_2_rounded,
            onTap: _isPdfLoading ? null : _viewPaymentQr,
          ),
          AppTopBar.action(
            icon: Icons.share_rounded,
            onTap: _isPdfLoading ? null : _shareOrder,
            isLoading: _isPdfLoading,
          ),
          AppTopBar.action(
            icon: Icons.print_rounded,
            onTap: _isPdfLoading ? null : _printOrder,
          ),
        ],
      ],
    );
  }

  Widget _buildModeToggle() {
    return AppTabBar(
      controller: _tabController,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      tabs: [
        Tab(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.celebration_rounded, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                AppLocalizations.of(
                  LanguageService.instance.currentLanguage,
                ).eventBooking,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Tab(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shopping_bag_rounded, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                AppLocalizations.of(
                  LanguageService.instance.currentLanguage,
                ).salesOrder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomerSection() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final name = _customerNameController.text.trim();
    final hasName = name.isNotEmpty;
    final linked =
        _selectedCustomerId != null && _selectedCustomerId!.isNotEmpty;
    final subtitle = linked
        ? customerSubtitle(
            mobile: _customerContactController.text,
            address: _customerAddressController.text,
          )
        : (hasName ? l10n.customerNotLinked : null);
    return _buildSectionCard(
      title: l10n.customerDetails,
      icon: Icons.person_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.customerPickerHint,
            style: AppTextStyle(
              fontSize: 12,
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 14),
          _buildOrderPickerRow(
            label: l10n.customerName,
            placeholder: l10n.selectCustomer,
            value: hasName ? name : null,
            subtitle: (subtitle != null && subtitle.isNotEmpty)
                ? subtitle
                : null,
            icon: Icons.person_outline_rounded,
            onSelect: _showCustomerPickerSheet,
            onAdd: _showQuickAddCustomer,
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _customerFieldsOpen = !_customerFieldsOpen),
              icon: Icon(
                _customerFieldsOpen
                    ? Icons.expand_less_rounded
                    : Icons.edit_note_rounded,
                size: 18,
              ),
              label: Text(
                _customerFieldsOpen
                    ? l10n.hideCustomerDetails
                    : l10n.enterCustomerManually,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (_customerFieldsOpen) ...[
            const SizedBox(height: 6),
            // Customer name with autocomplete
            _buildTextField(
              controller: _customerNameController,
              label: '${l10n.customerName} *',
              icon: Icons.person,
              onChanged: (value) => _searchCustomers(value),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.customerNameRequired;
                }
                return null;
              },
            ),
            _buildCustomerSuggestions(),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _customerContactController,
              label: l10n.contactNumber,
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _customerAddressController,
              label: '${l10n.address} (${l10n.optional})',
              icon: Icons.location_on,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }

  /// Autocomplete list shown under the manual customer name field.
  Widget _buildCustomerSuggestions() {
    if (_customers.isEmpty && !_isSearchingCustomers) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: 4),
      constraints: const BoxConstraints(maxHeight: 180),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _isSearchingCustomers
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent(context),
                ),
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              itemCount: _customers.length,
              itemBuilder: (context, index) {
                final customer = _customers[index];
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.action(
                      context,
                    ).withValues(alpha: 0.15),
                    child: Text(
                      customer.name.isNotEmpty
                          ? customer.name[0].toUpperCase()
                          : '?',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.accent(context),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  title: Text(
                    customer.name,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    customerSubtitle(
                      mobile: customer.mobile,
                      address: customer.address,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.secondaryText(context),
                      fontSize: 12,
                    ),
                  ),
                  onTap: () => _selectCustomer(customer),
                );
              },
            ),
    );
  }

  /// Tappable selector tile with a round "+" button - the same control the
  /// purchase screen uses for supplier / company.
  Widget _buildOrderPickerRow({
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
        _fieldLabel(label),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Material(
                color: hasValue
                    ? AppColors.action(
                        context,
                      ).withValues(alpha: isDark ? 0.18 : 0.08)
                    : (isDark
                          ? AppColors.inputFill(context)
                          : AppTheme.grey100),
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
                          hasValue ? Icons.check_circle_rounded : icon,
                          size: 20,
                          color: hasValue
                              ? AppColors.actionBright(context)
                              : AppColors.mutedText(context),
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
                                  fontWeight: hasValue
                                      ? FontWeight.w700
                                      : FontWeight.w500,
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

  /// "+" on the customer picker: create a customer without leaving the order.
  Future<void> _showQuickAddCustomer() async {
    final result = await QuickAddOrderSheets.customer(context);
    if (result == null || !mounted) return;
    _selectCustomer(result.entity);
  }

  // Show customer picker bottom sheet
  Future<void> _showCustomerPickerSheet() async {
    // Load all customers
    final controller = CustomerOfflineController.instance;
    final allCustomers = await controller.getAllCustomers();

    if (!mounted) return;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => _CustomerPickerSheet(
        customers: allCustomers,
        selectedCustomerId: _selectedCustomerId,
        onCustomerSelected: (customer) {
          _selectCustomer(customer);
          Navigator.pop(ctx);
        },
        onAddNew: () {
          Navigator.pop(ctx);
          _showQuickAddCustomer();
        },
      ),
    );
  }

  Widget _buildOrderDetailsSection() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return _buildSectionCard(
      title: _orderType == OrderType.event
          ? l10n.eventDetails
          : l10n.orderDetails,
      icon: _orderType == OrderType.event ? Icons.event : Icons.assignment,
      child: Column(
        children: [
          _buildTextField(
            controller: _orderNameController,
            label: _orderType == OrderType.event
                ? '${l10n.eventName} *'
                : '${l10n.orderName} *',
            icon: Icons.title,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return l10n.nameIsRequired;
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _descriptionController,
            label: l10n.descriptionOptional,
            icon: Icons.description,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _locationController,
            label: l10n.locationVenueOptional,
            icon: Icons.location_on,
          ),
          const SizedBox(height: 12),
          // Date and Time pickers
          Row(
            children: [
              Expanded(flex: 3, child: _buildDatePicker()),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: _buildTimePicker()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatePicker() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return InkWell(
      onTap: () async {
        // Allow selecting past dates when editing existing events
        final firstDate = _eventDate.isBefore(DateTime.now())
            ? _eventDate
            : DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: _eventDate,
          firstDate: firstDate,
          lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: AppColors.pickerScheme(context),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          setState(() => _eventDate = picked);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel(l10n.dateRequired),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.isDark(context)
                  ? AppTheme.darkScaffold
                  : AppTheme.grey100,
              borderRadius: BorderRadius.circular(16),
            ),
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
                    DateFormat('dd MMM yyyy').format(_eventDate),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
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

  Widget _buildTimePicker() {
    return InkWell(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: _eventTime,
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: AppColors.pickerScheme(context),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          setState(() => _eventTime = picked);
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel(
            AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).timeRequired,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.isDark(context)
                  ? AppTheme.darkScaffold
                  : AppTheme.grey100,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 16,
                  color: AppColors.mutedText(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _eventTime.format(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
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

  Widget _buildSubEventsSection() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return _buildSectionCard(
      title: l10n.subEvents,
      icon: Icons.event_note,
      trailing: Material(
        color: AppColors.isDark(context)
            ? AppTheme.darkElevated
            : AppTheme.white,
        shape: CircleBorder(
          side: BorderSide(
            color: AppColors.action(context).withValues(alpha: 0.85),
            width: 1.4,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _showAddSubEventDialog,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.add, color: AppColors.actionBright(context), size: 22),
          ),
        ),
      ),
      child: Column(
        children: [
          if (_subEvents.isEmpty)
            Container(
              padding: EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              margin: EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.scaffold(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.accentSoft(context, 0.12),
                  style: BorderStyle.solid,
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.event_note_rounded,
                      size: 36,
                      color: AppColors.accentSoft(context, 0.35),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.noSubEventsAdded,
                    style: const AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppTheme.paletteFF4A5568,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.tapToAddSubEvents,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            )
          else
            ...List.generate(_subEvents.length, (index) {
              final subEvent = _subEvents[index];
              return _buildSubEventCard(subEvent, index);
            }),
        ],
      ),
    );
  }

  Widget _buildSubEventCard(SubEvent subEvent, int index) {
    final isLast = index == _subEvents.length - 1;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline column
          SizedBox(
            width: 32,
            child: Column(
              children: [
                // Dot
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.headerGradient(context),
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentSoft(context, 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: AppTheme.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                // Line
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.action(context).withValues(alpha: 0.3),
                            AppColors.action(context).withValues(alpha: 0.08),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Card content
          Expanded(
            child: Container(
              margin: EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.scaffold(context),
                    AppColors.card(context),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.accentSoft(context, 0.1)),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: name & charges & menu
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: AppColors.headerGradient(context),
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.celebration,
                          color: AppTheme.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subEvent.name,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                color: AppColors.primaryText(context),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today_rounded,
                                  size: 11,
                                  color: AppColors.mutedText(context),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    DateFormat(
                                      'dd MMM yyyy',
                                    ).format(subEvent.date),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      color: AppColors.mutedText(context),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.access_time_rounded,
                                  size: 11,
                                  color: AppColors.mutedText(context),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    TimeOfDay.fromDateTime(
                                      subEvent.date,
                                    ).format(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      color: AppColors.mutedText(context),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Price badge — FittedBox avoids RIGHT OVERFLOW on narrow cards
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppTheme.green.withValues(alpha: 0.15),
                                  AppTheme.green.withValues(alpha: 0.05),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTheme.green.withValues(alpha: 0.2),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                MoneyFormat.rupee(subEvent.charges),
                                maxLines: 1,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  color: AppTheme.green800,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_vert,
                          color: AppTheme.grey400,
                          size: 20,
                        ),
                        color: AppColors.card(context),
                        elevation: 8,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showEditSubEventDialog(subEvent, index);
                          } else if (value == 'delete') {
                            _deleteSubEvent(index);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.edit,
                                  color: AppTheme.grey700,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Edit',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    color: AppColors.primaryText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete,
                                  color: AppTheme.red,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Delete',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    color: AppTheme.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (subEvent.notes?.isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.scaffold(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.note_rounded,
                            size: 12,
                            color: AppTheme.grey400,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              subEvent.notes!,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                color: AppColors.mutedText(context),
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Products section for Event type - allows adding products to events
  Widget _buildEventProductsSection() {
    return _buildProductsWithInlineSearch(
      title: 'Event Products',
      icon: Icons.shopping_bag,
      emptyHint: 'Add products for this event (optional)',
    );
  }

  // Grand total section showing breakdown of sub-events + products
  Widget _buildGrandTotalSection() {
    final hasSubEvents = _subEvents.isNotEmpty;
    final hasProducts = _orderItems.isNotEmpty;
    final hasServices = _serviceCharges.isNotEmpty;
    final hasEventCharges =
        _orderType == OrderType.event && _eventCharges > 0;

    // Show when any line that feeds computeTotalAmount is present (incl. charges-only).
    if (!hasSubEvents && !hasProducts && !hasServices && !hasEventCharges) {
      return const SizedBox.shrink();
    }

    final rowCount = [
      if (hasSubEvents) 1,
      if (hasProducts) 1,
      if (hasEventCharges) 1,
      if (hasServices) 1,
    ].length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.receipt_long_rounded, 'Total Summary'),
          const SizedBox(height: 16),
          if (hasSubEvents) ...[
            _buildTotalRow(
              'Sub-Events (${_subEvents.length})',
              _subEventsTotal,
              Icons.celebration,
              AppColors.secondaryText(context),
            ),
            const SizedBox(height: 10),
          ],
          if (hasProducts) ...[
            _buildTotalRow(
              'Products (${_orderItems.length})',
              _productsTotal,
              Icons.shopping_bag,
              AppColors.secondaryText(context),
            ),
            const SizedBox(height: 10),
          ],
          if (hasEventCharges) ...[
            _buildTotalRow(
              'Event Charges',
              _eventCharges,
              Icons.event_note,
              AppColors.secondaryText(context),
            ),
            const SizedBox(height: 10),
          ],
          if (hasServices) ...[
            _buildTotalRow(
              'Services (${_serviceCharges.length})',
              _serviceChargesTotal,
              Icons.handyman_outlined,
              AppColors.secondaryText(context),
            ),
            const SizedBox(height: 10),
          ],
          if (rowCount > 1)
            Divider(height: 20, color: AppColors.border(context)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Grand Total',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryText(context),
                ),
              ),
              Text(
                MoneyFormat.rupee(_totalAmount),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.actionBright(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(
    String label,
    double amount,
    IconData icon,
    Color color,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            SizedBox(width: 8),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: color,
              ),
            ),
          ],
        ),
        Text(
          MoneyFormat.rupee(amount),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }

  Widget _buildSalesOrderSection() {
    return _buildProductsWithInlineSearch(
      title: 'Products',
      icon: Icons.inventory_2,
      emptyHint: 'Add products to this order',
      showStockInfo: true,
    );
  }

  // Shared inline search box + products list widget
  Widget _buildProductsWithInlineSearch({
    required String title,
    required IconData icon,
    required String emptyHint,
    bool showStockInfo = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        children: [
          _sectionHeading(icon, title),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              AppLocalizations.of(
                LanguageService.instance.currentLanguage,
              ).productPickerHint,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.mutedText(context),
              ),
            ),
          ),
          if (_showOrderGstControls) ...[
            const SizedBox(height: 10),
            _buildOrderGstModeChips(),
          ],
          const SizedBox(height: 14),
          _buildAddProductHero(),
          const SizedBox(height: 12),
          // Quick add by code / scan (unchanged behaviour)
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.inputFill(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.flash_on_rounded,
                        color: AppTheme.amber700,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _productCodeController,
                          focusNode: _productCodeFocusNode,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.go,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primaryText(context),
                          ),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            ).quickAddByCodeOrSearch,
                            hintStyle: TextStyle(
                              color: AppColors.mutedText(context),
                              fontWeight: FontWeight.w400,
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (_) => _onProductCodeChanged(),
                          onSubmitted: (_) => _lookupProductByCode(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: AppColors.action(context),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () {
                    BarcodeScannerSheet.show(
                      context,
                      onProductScanned: _addScannedProductToOrder,
                    );
                  },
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
          // Products list
          if (_orderItems.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.scaffold(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.green.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.green.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 32,
                        color: AppTheme.green.withValues(alpha: 0.3),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      emptyHint,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppTheme.paletteFF4A5568,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 14),
              itemCount: _orderItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _orderItems[index];
                return _buildInlineOrderItemRow(item, index);
              },
            ),
          // Stock info
          if (showStockInfo && _orderItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.blue.withValues(alpha: 0.15),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppTheme.blue600, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Stock deducted when converted to bill',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppTheme.blue700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Product picker tile + round "+" (same control as the purchase screen's
  /// product card). Tap opens the stock picker; "+" creates a new product.
  Widget _buildAddProductHero() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final isDark = AppColors.isDark(context);
    final accent = AppColors.action(context);
    final hasItems = _orderItems.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Material(
            color: hasItems
                ? accent.withValues(alpha: isDark ? 0.18 : 0.08)
                : (isDark ? AppColors.inputFill(context) : AppTheme.grey100),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              onTap: _showProductSelectionSheet,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 10, 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.28 : 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        hasItems
                            ? Icons.shopping_bag_rounded
                            : Icons.inventory_2_outlined,
                        color: AppColors.actionBright(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasItems
                                ? '${_orderItems.length} • ${MoneyFormat.rupee(_productsTotal)}'
                                : l10n.selectProduct,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle(
                              fontSize: 15,
                              fontWeight: hasItems
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: hasItems
                                  ? AppColors.primaryText(context)
                                  : AppColors.mutedText(context),
                            ),
                          ),
                          Text(
                            '${_products.length} ${l10n.productsAvailableSuffix}',
                            style: AppTextStyle(
                              fontSize: 11,
                              fontFamily: 'Poppins',
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ],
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
        ),
        const SizedBox(width: 10),
        Material(
          color: isDark ? AppColors.card(context) : AppTheme.white,
          shape: CircleBorder(
            side: BorderSide(color: accent.withValues(alpha: 0.85), width: 1.4),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _showQuickAddProduct,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.add, color: AppColors.actionBright(context), size: 22),
            ),
          ),
        ),
      ],
    );
  }

  /// "+" on the product picker: create a product, then add it to the order
  /// (same add-or-increment rule as the product code field).
  Future<void> _showQuickAddProduct() async {
    final result = await QuickAddOrderSheets.product(context);
    if (result == null || !mounted) return;
    final product = result.entity;
    setState(() {
      if (!_products.any((p) => p.id == product.id)) {
        _products = [..._products, product];
      }
      if (product.indexNo > 0) {
        _productByIndexNo[product.indexNo] = product;
      }
    });
    _addProductEntityToOrder(product);
  }

  void _addProductEntityToOrder(ProductEntity product) {
    final productId = product.serverId ?? product.id.toString();
    final existingIndex = _orderItems.indexWhere(
      (item) => item.productId == productId,
    );
    setState(() {
      if (existingIndex != -1) {
        final existing = _orderItems[existingIndex];
        _orderItems[existingIndex] = existing.copyWith(
          quantity: existing.quantity + 1,
        );
      } else {
        _orderItems.add(
          _orderItemFromEntity(
            entity: product,
            quantity: 1,
            rate: product.salesPrice,
            discountPercent: 0,
          ),
        );
      }
    });
    GlassyToast.dismiss();
    GlassyToast.show(context, 'Added: ${product.name}');
  }

  // Inline order item row with quantity stepper (like billing page)
  Widget _buildInlineOrderItemRow(OrderItem item, int index) {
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
      onDismissed: (_) => _deleteOrderItem(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.isDark(context)
              ? AppColors.inputFill(context)
              : AppTheme.grey100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Index badge
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: AppColors.action(context),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Product info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.productName,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.primaryText(context),
                      height: 1.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  GestureDetector(
                    onTap: () => _showEditProductDialog(item, index),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Text(
                          MoneyFormat.rupee(item.rate),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.actionBright(context).withValues(alpha: 0.8),
                          ),
                        ),
                        Icon(
                          Icons.edit_rounded,
                          size: 10,
                          color: AppTheme.grey400,
                        ),
                        if (item.discountPercent > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.orange50,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              '${item.discountPercent.toStringAsFixed(0)}%',
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 9,
                                color: AppTheme.orange700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        if (item.cgstPercent > 0 || item.sgstPercent > 0) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: item.gstApplied
                                  ? AppTheme.orange50
                                  : AppTheme.grey100,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              item.gstApplied
                                  ? 'GST ${(item.cgstPercent + item.sgstPercent).toStringAsFixed(0)}%'
                                  : AppLocalizations.of(
                                      LanguageService.instance.currentLanguage,
                                    ).lineGstOffHint,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 9,
                                color: item.gstApplied
                                    ? AppTheme.orange700
                                    : AppColors.mutedText(context),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 28,
                            child: FittedBox(
                              child: Switch(
                                value: item.gstApplied,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: (v) {
                                  setState(() {
                                    _orderItems[index] = item.copyWith(
                                      gstApplied: v,
                                      gstMode: _gstMode == GstMode.noGst
                                          ? (item.isTaxInclusive
                                              ? GstMode.includeGst
                                              : GstMode.excludeGst)
                                          : _gstMode,
                                    );
                                  });
                                },
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            // Quantity stepper
            Container(
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.scaffold(context),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.grey.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Minus button
                  GestureDetector(
                    onTap: () {
                      if (item.quantity > 1) {
                        setState(() {
                          _orderItems[index] = item.copyWith(
                            quantity: item.quantity - 1,
                          );
                        });
                      } else {
                        _deleteOrderItem(index);
                      }
                    },
                    child: Container(
                      width: 28,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.08),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(7),
                          bottomLeft: Radius.circular(7),
                        ),
                      ),
                      child: Icon(
                        Icons.remove,
                        size: 14,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                  // Quantity display
                  Container(
                    width: 36,
                    alignment: Alignment.center,
                    child: Text(
                      '${item.quantity}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                  ),
                  // Plus button
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _orderItems[index] = item.copyWith(
                          quantity: item.quantity + 1,
                        );
                      });
                    },
                    child: Container(
                      width: 28,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.08),
                        borderRadius: BorderRadius.only(
                          topRight: Radius.circular(7),
                          bottomRight: Radius.circular(7),
                        ),
                      ),
                      child: Icon(
                        Icons.add,
                        size: 14,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            // Line total — no fixed 55px (overflowed on GST rows)
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, maxWidth: 88),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    MoneyFormat.rupee(item.total),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.accent(context),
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

  Widget _buildEventChargesSection() {
    return _buildSectionCard(
      title: 'Event Charges',
      icon: Icons.event_note,
      accentColor: AppTheme.purple,
      child: _buildTextField(
        controller: _eventChargesController,
        label: 'Additional Event Charges',
        icon: Icons.currency_rupee,
        keyboardType: TextInputType.number,
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Future<void> _openAddServiceChargePage() async {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final result = await showAppPage<_EventServiceChargeDraft>(
      context,
      _AddEventServiceChargePage(l10n: l10n),
    );
    if (result == null || !mounted) return;
    if (result.description.isEmpty || result.amount <= 0) return;
    setState(() {
      _serviceCharges.add(
        EventServiceCharge(
          id: 'svc_${DateTime.now().millisecondsSinceEpoch}',
          description: result.description,
          amount: result.amount,
        ),
      );
    });
  }

  Widget _buildServiceChargesSection() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final dark = AppColors.isDark(context);
    return Container(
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
                  l10n.otherServiceCharges,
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
                label: Text(l10n.add),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.actionBright(context),
                ),
              ),
            ],
          ),
          if (_serviceCharges.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                l10n.optionalServiceChargesHint,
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
                      tooltip: l10n.remove,
                      onPressed: () {
                        setState(() => _serviceCharges.removeAt(i));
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
                '${l10n.servicesTotal}  ₹${_serviceChargesTotal.toStringAsFixed(2)}',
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
    );
  }

  Widget _buildAdvanceSection() {
    final l10n = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    return _buildSectionCard(
      title: 'Advance Payment',
      icon: Icons.account_balance_wallet,
      accentColor: AppTheme.blue,
      child: _buildTextField(
        controller: _advanceController,
        label: 'Advance Amount Received',
        icon: Icons.currency_rupee,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        errorText: (_advanceExceedsTotal || _advanceIsInvalid)
            ? l10n.advanceCannotExceedTotal
            : null,
        onChanged: _onAdvanceChanged,
      ),
    );
  }

  Widget _buildNotesSection() {
    return _buildSectionCard(
      title: 'Notes',
      icon: Icons.note_alt_outlined,
      accentColor: AppTheme.amber700,
      child: _buildTextField(
        controller: _notesController,
        label: 'Additional Notes (Optional)',
        icon: Icons.note_add,
        maxLines: 3,
      ),
    );
  }

  Widget _buildCustomFieldsSection() {
    final eventColumns = EventOrderSettingsService.instance.activeEventColumns;
    if (eventColumns.isEmpty) return const SizedBox.shrink();

    return _buildSectionCard(
      title: 'Custom Fields',
      icon: Icons.edit_attributes,
      child: Column(
        children: eventColumns
            .map((column) => _buildCustomFieldWidget(column))
            .toList(),
      ),
    );
  }

  Widget _buildCustomFieldWidget(EventCustomColumn column) {
    switch (column.type) {
      case EventCustomColumnType.text:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildTextField(
            controller: _customTextControllers[column.id]!,
            label: column.name,
            icon: Icons.text_fields,
            required: column.isRequired,
          ),
        );
      case EventCustomColumnType.number:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildTextField(
            controller: _customTextControllers[column.id]!,
            label: column.name,
            icon: Icons.numbers,
            keyboardType: TextInputType.number,
            required: column.isRequired,
          ),
        );
      case EventCustomColumnType.decimal:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildTextField(
            controller: _customTextControllers[column.id]!,
            label: column.name,
            icon: Icons.attach_money,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            required: column.isRequired,
          ),
        );
      case EventCustomColumnType.date:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildCustomDateField(column),
        );
      case EventCustomColumnType.dropdown:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildCustomDropdownField(column),
        );
      case EventCustomColumnType.boolean:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildCustomBooleanField(column),
        );
    }
  }

  Widget _buildCustomDateField(EventCustomColumn column) {
    final dateStr = _customFieldValues[column.id] as String?;
    DateTime? selectedDate;
    if (dateStr != null && dateStr.isNotEmpty) {
      try {
        selectedDate = DateTime.parse(dateStr);
      } catch (_) {}
    }

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: selectedDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() {
            _customFieldValues[column.id] = picked.toIso8601String().split(
              'T',
            )[0];
          });
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: column.name,
          prefixIcon: const Icon(Icons.calendar_today),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          selectedDate != null
              ? DateFormat('dd/MM/yyyy').format(selectedDate)
              : 'Select Date',
          style: TextStyle(
            color: selectedDate != null ? AppTheme.black : AppColors.mutedText(context),
          ),
        ),
      ),
    );
  }

  Widget _buildCustomDropdownField(EventCustomColumn column) {
    final currentValue = _customFieldValues[column.id] as String?;
    final options = column.dropdownOptions ?? [];

    return DropdownButtonFormField<String>(
      initialValue: options.contains(currentValue) ? currentValue : null,
      decoration: InputDecoration(
        labelText: column.name,
        prefixIcon: const Icon(Icons.list),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: options.map((option) {
        return DropdownMenuItem(value: option, child: Text(option));
      }).toList(),
      onChanged: (value) {
        setState(() {
          _customFieldValues[column.id] = value;
        });
      },
      validator: column.isRequired
          ? (value) => value == null || value.isEmpty ? 'Required' : null
          : null,
    );
  }

  Widget _buildCustomBooleanField(EventCustomColumn column) {
    final value = _customFieldValues[column.id] as bool? ?? false;

    return SwitchListTile(
      title: Text(column.name, style: const AppTextStyle(fontFamily: 'Poppins')),
      value: value,
      onChanged: (newValue) {
        setState(() {
          _customFieldValues[column.id] = newValue;
        });
      },
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildOrderGstModeChips() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildOrderGstModeChip(
          label: l10n.billWithoutGst,
          mode: GstMode.noGst,
          icon: Icons.money_off_rounded,
        ),
        _buildOrderGstModeChip(
          label: l10n.includeGstInTotal,
          mode: GstMode.includeGst,
          icon: Icons.arrow_downward_rounded,
        ),
        _buildOrderGstModeChip(
          label: l10n.excludeGstFromTotal,
          mode: GstMode.excludeGst,
          icon: Icons.arrow_upward_rounded,
        ),
      ],
    );
  }

  Widget _buildOrderGstModeChip({
    required String label,
    required GstMode mode,
    required IconData icon,
  }) {
    final isSelected = _gstMode == mode;
    return GestureDetector(
      onTap: () => _setOrderGstMode(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [AppTheme.orange600, AppTheme.orange],
                )
              : null,
          color: isSelected ? null : AppColors.scaffold(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.transparent : AppColors.border(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppTheme.white : AppTheme.grey700,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? AppTheme.white
                    : AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBreakdownRow() {
    final parts = <String>[];
    if (_productsTotal > 0) {
      parts.add('Products ${MoneyFormat.rupee(_productsTotal)}');
    }
    if (_orderType == OrderType.event && _subEventsTotal > 0) {
      parts.add('Sub-events ${MoneyFormat.rupee(_subEventsTotal)}');
    }
    if (_orderType == OrderType.event && _eventCharges > 0) {
      parts.add('Event ${MoneyFormat.rupee(_eventCharges)}');
    }
    if (_serviceChargesTotal > 0) {
      parts.add('Charges ${MoneyFormat.rupee(_serviceChargesTotal)}');
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        parts.join('  ·  '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.mutedText(context),
        ),
      ),
    );
  }

  Widget _buildSummaryBar() {
    final isDark = AppColors.isDark(context);
    final dueColor = _remainingAmount > 0
        ? AppTheme.toneAmber
        : AppColors.action(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(top: BorderSide(color: AppColors.border(context))),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCompactBreakdownRow(),
              Row(
                children: [
                  _buildSummaryChip(
                    label: 'Total',
                    amount: _totalAmount,
                    icon: Icons.receipt_long_rounded,
                    color: AppColors.primaryText(context),
                  ),
                  const SizedBox(width: 8),
                  _buildSummaryChip(
                    label: 'Advance',
                    amount: _advanceAmount,
                    icon: Icons.account_balance_wallet_rounded,
                    color: AppColors.action(context),
                  ),
                  const SizedBox(width: 8),
                  _buildSummaryChip(
                    label: 'Due',
                    amount: _remainingAmount,
                    icon: Icons.payments_outlined,
                    color: dueColor,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.action(context),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.action(
                        context,
                      ).withValues(alpha: isDark ? 0.45 : 0.28),
                      blurRadius: isDark ? 22 : 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.transparent,
                    shadowColor: AppTheme.transparent,
                    disabledBackgroundColor: AppTheme.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.white,
                            ),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.white,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _isEditing ? 'Update Order' : 'Save Order',
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: AppTheme.white,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryChip({
    required String label,
    required double amount,
    required IconData icon,
    required Color color,
  }) {
    final isDark = AppColors.isDark(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppTheme.darkScaffold : AppTheme.grey100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.mutedText(context), size: 12),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              MoneyFormat.rupee(amount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    Widget? trailing,
    Color? accentColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _formCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _sectionHeading(icon, title, color: accentColor)),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    bool required = false,
    String? errorText,
  }) {
    final isDark = AppColors.isDark(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator:
              validator ??
              (required
                  ? (value) =>
                        value == null || value.isEmpty ? 'Required' : null
                  : null),
          onChanged: onChanged,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.primaryText(context),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: label,
            hintStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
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
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppTheme.error, width: 1.4),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppTheme.error, width: 1.4),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            errorText: errorText,
            errorStyle: const TextStyle(color: AppTheme.error, fontSize: 11),
          ),
        ),
      ],
    );
  }

  // ==================== DIALOGS ====================

  void _showAddSubEventDialog() {
    _showSubEventDialog();
  }

  void _showEditSubEventDialog(SubEvent subEvent, int index) {
    _showSubEventDialog(subEvent: subEvent, editIndex: index);
  }

  void _showSubEventDialog({SubEvent? subEvent, int? editIndex}) {
    final nameController = TextEditingController(text: subEvent?.name ?? '');
    final chargesController = TextEditingController(
      text: subEvent != null
          ? MoneyFormat.amount(subEvent.charges)
          : '',
    );
    final notesController = TextEditingController(text: subEvent?.notes ?? '');
    DateTime selectedDate = subEvent?.date ?? _eventDate;
    TimeOfDay selectedTime = subEvent != null
        ? TimeOfDay.fromDateTime(subEvent.date)
        : _eventTime;

    // Initialize custom field controllers for sub-event
    final subEventColumns =
        EventOrderSettingsService.instance.activeSubEventColumns;
    final dialogCustomTextControllers = <String, TextEditingController>{};
    final dialogCustomFieldValues = <String, dynamic>{};

    for (final column in subEventColumns) {
      final existingValue = subEvent?.customData[column.id];
      if (column.type == EventCustomColumnType.text ||
          column.type == EventCustomColumnType.number ||
          column.type == EventCustomColumnType.decimal) {
        dialogCustomTextControllers[column.id] = TextEditingController(
          text: existingValue?.toString() ?? column.defaultValue ?? '',
        );
      } else if (column.type == EventCustomColumnType.boolean) {
        dialogCustomFieldValues[column.id] =
            existingValue ?? (column.defaultValue == 'true');
      } else if (column.type == EventCustomColumnType.dropdown) {
        dialogCustomFieldValues[column.id] =
            existingValue ??
            column.defaultValue ??
            ((column.dropdownOptions?.isNotEmpty ?? false)
                ? column.dropdownOptions!.first
                : '');
      } else if (column.type == EventCustomColumnType.date) {
        dialogCustomFieldValues[column.id] =
            existingValue ?? column.defaultValue;
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              editIndex != null ? 'Edit Sub-Event' : 'Add Sub-Event',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Event Name *',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                      hintText: 'e.g., Haldi, Sangeet, Reception',
                      hintStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: chargesController,
                    keyboardType: TextInputType.number,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Charges *',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                      prefixText: '₹ ',
                      prefixStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Date and Time pickers in a row
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: InkWell(
                          onTap: () async {
                            // Allow selecting past dates when editing existing sub-events
                            final firstDate =
                                selectedDate.isBefore(DateTime.now())
                                ? selectedDate
                                : DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: selectedDate,
                              firstDate: firstDate,
                              lastDate: DateTime.now().add(
                                const Duration(days: 730),
                              ),
                              builder: (context, child) => Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: AppColors.pickerScheme(context),
                                ),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              setDialogState(() => selectedDate = picked);
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.scaffold(context),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  color: AppColors.mutedText(context),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  DateFormat(
                                    'dd MMM yyyy',
                                  ).format(selectedDate),
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    color: AppColors.primaryText(context),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: selectedTime,
                              builder: (context, child) => Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: AppColors.pickerScheme(context),
                                ),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              setDialogState(() => selectedTime = picked);
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.scaffold(context),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.access_time,
                                  color: AppColors.mutedText(context),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  selectedTime.format(context),
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    color: AppColors.primaryText(context),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    maxLines: 2,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.primaryText(context),
                    ),
                    decoration: InputDecoration(
                      labelText: 'Notes (Optional)',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  // Custom fields for sub-events
                  if (subEventColumns.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Custom Fields',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.secondaryText(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    ...subEventColumns.map(
                      (column) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildDialogCustomField(
                          column: column,
                          textControllers: dialogCustomTextControllers,
                          fieldValues: dialogCustomFieldValues,
                          setDialogState: setDialogState,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // Dispose text controllers
                  for (final controller in dialogCustomTextControllers.values) {
                    controller.dispose();
                  }
                  Navigator.pop(context);
                },
                child: Text(
                  'Cancel',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  final charges =
                      double.tryParse(chargesController.text) ?? 0.0;

                  if (name.isEmpty) {
                    GlassyToast.show(context, 'Please enter event name', kind: GlassyToastKind.warning);
                    return;
                  }

                  // Collect custom data for sub-event
                  final customData = <String, dynamic>{};
                  for (final column in subEventColumns) {
                    if (dialogCustomTextControllers.containsKey(column.id)) {
                      final value = dialogCustomTextControllers[column.id]!.text
                          .trim();
                      if (value.isNotEmpty) {
                        if (column.type == EventCustomColumnType.number) {
                          customData[column.id] = int.tryParse(value) ?? 0;
                        } else if (column.type ==
                            EventCustomColumnType.decimal) {
                          customData[column.id] = double.tryParse(value) ?? 0.0;
                        } else {
                          customData[column.id] = value;
                        }
                      }
                    } else if (dialogCustomFieldValues.containsKey(column.id)) {
                      final value = dialogCustomFieldValues[column.id];
                      if (value != null && value.toString().isNotEmpty) {
                        customData[column.id] = value;
                      }
                    }
                  }

                  // Combine date and time
                  final combinedDateTime = DateTime(
                    selectedDate.year,
                    selectedDate.month,
                    selectedDate.day,
                    selectedTime.hour,
                    selectedTime.minute,
                  );

                  final newSubEvent = SubEvent(
                    id: subEvent?.id ?? _uuid.v4(),
                    name: name,
                    date: combinedDateTime,
                    charges: charges,
                    notes: notesController.text.trim().isEmpty
                        ? null
                        : notesController.text.trim(),
                    customData: customData,
                  );

                  setState(() {
                    if (editIndex != null) {
                      _subEvents[editIndex] = newSubEvent;
                    } else {
                      _subEvents.add(newSubEvent);
                    }
                  });

                  // Dispose text controllers
                  for (final controller in dialogCustomTextControllers.values) {
                    controller.dispose();
                  }
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  editIndex != null ? 'Update' : 'Add',
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Build a custom field widget for dialogs (sub-event dialog)
  Widget _buildDialogCustomField({
    required EventCustomColumn column,
    required Map<String, TextEditingController> textControllers,
    required Map<String, dynamic> fieldValues,
    required void Function(void Function()) setDialogState,
  }) {
    switch (column.type) {
      case EventCustomColumnType.text:
        return TextField(
          controller: textControllers[column.id],
          style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.primaryText(context)),
          decoration: InputDecoration(
            labelText: column.isRequired ? '${column.name} *' : column.name,
            labelStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      case EventCustomColumnType.number:
        return TextField(
          controller: textControllers[column.id],
          keyboardType: TextInputType.number,
          style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.primaryText(context)),
          decoration: InputDecoration(
            labelText: column.isRequired ? '${column.name} *' : column.name,
            labelStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      case EventCustomColumnType.decimal:
        return TextField(
          controller: textControllers[column.id],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.primaryText(context)),
          decoration: InputDecoration(
            labelText: column.isRequired ? '${column.name} *' : column.name,
            labelStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      case EventCustomColumnType.date:
        final dateStr = fieldValues[column.id] as String?;
        DateTime? selectedDate;
        if (dateStr != null && dateStr.isNotEmpty) {
          try {
            selectedDate = DateTime.parse(dateStr);
          } catch (_) {}
        }
        return InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: selectedDate ?? DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (picked != null) {
              setDialogState(() {
                fieldValues[column.id] = picked.toIso8601String().split('T')[0];
              });
            }
          },
          child: Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.scaffold(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, color: AppColors.mutedText(context), size: 18),
                const SizedBox(width: 12),
                Text(
                  selectedDate != null
                      ? DateFormat('dd/MM/yyyy').format(selectedDate)
                      : column.name,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: selectedDate != null
                        ? AppColors.primaryText(context)
                        : AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
        );
      case EventCustomColumnType.dropdown:
        final options = column.dropdownOptions ?? [];
        final currentValue = fieldValues[column.id] as String?;
        return DropdownButtonFormField<String>(
          initialValue: options.contains(currentValue) ? currentValue : null,
          decoration: InputDecoration(
            labelText: column.name,
            labelStyle: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
            filled: true,
            fillColor: AppColors.scaffold(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          items: options
              .map(
                (option) => DropdownMenuItem(
                  value: option,
                  child: Text(
                    option,
                    style: const AppTextStyle(fontFamily: 'Poppins'),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            setDialogState(() {
              fieldValues[column.id] = value;
            });
          },
        );
      case EventCustomColumnType.boolean:
        final value = fieldValues[column.id] as bool? ?? false;
        return SwitchListTile(
          title: Text(column.name, style: AppTextStyle(fontFamily: 'Poppins')),
          value: value,
          onChanged: (newValue) {
            setDialogState(() {
              fieldValues[column.id] = newValue;
            });
          },
          contentPadding: EdgeInsets.zero,
        );
    }
  }

  void _deleteSubEvent(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Sub-Event?',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${_subEvents[index].name}"?',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.secondaryText(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.mutedText(context)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _subEvents.removeAt(index));
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.red,
              foregroundColor: AppTheme.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Delete',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditProductDialog(OrderItem item, int index) {
    _showProductDialog(item: item, editIndex: index);
  }

  // Show product selection sheet with tabs: Search, Code, Barcode
  void _showProductSelectionSheet() {
    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => _ProductSelectionSheet(
        products: _products,
        productByIndexNo: _productByIndexNo,
        onProductSelected: (product, quantity, rate, discount) {
          setState(() {
            _orderItems.add(
              _orderItemFromEntity(
                entity: product,
                quantity: quantity,
                rate: rate,
                discountPercent: discount,
              ),
            );
          });
        },
        onBarcodeScanned: (productData) {
          _addScannedProductToOrder(productData);
        },
        onAddNew: () {
          Navigator.pop(context);
          _showQuickAddProduct();
        },
      ),
    );
  }

  // Add scanned product from barcode to order
  void _addScannedProductToOrder(Map<String, dynamic> productData) {
    final productId = productData['productId'] as String;
    final productName = productData['productName'] as String;
    final unitPrice = (productData['unitPrice'] as num?)?.toDouble() ?? 0.0;

    // Prefer full product entity so GST/HSN rates are not dropped.
    ProductEntity? matched;
    for (final p in _products) {
      final id = p.serverId ?? 'local_${p.id}';
      if (id == productId || 'local_${p.id}' == productId) {
        matched = p;
        break;
      }
    }

    // Check if product already exists in order
    final existingIndex = _orderItems.indexWhere(
      (item) => item.productId == productId,
    );

    setState(() {
      if (existingIndex != -1) {
        // Increment quantity
        final existing = _orderItems[existingIndex];
        _orderItems[existingIndex] = existing.copyWith(
          quantity: existing.quantity + 1,
        );
      } else if (matched != null) {
        final product = matched;
        _orderItems.add(
          _orderItemFromEntity(
            entity: product,
            quantity: 1,
            rate: unitPrice > 0 ? unitPrice : product.salesPrice,
          ),
        );
      } else {
        // Fallback when product list does not yet contain the scanned item.
        _orderItems.add(
          _orderItemFromProductData(
            productId: productId,
            productName: productName,
            rate: unitPrice,
            cgstPercent:
                (productData['cgstPercent'] as num?)?.toDouble() ?? 0,
            sgstPercent:
                (productData['sgstPercent'] as num?)?.toDouble() ?? 0,
            hsnCode: productData['hsnCode'] as String?,
            saleTaxInclusive: productData['saleTaxInclusive'] as bool?,
          ),
        );
      }
    });

    // Show feedback
    GlassyToast.dismiss();
    GlassyToast.show(context, 'Added: $productName');
  }

  // Called when product code field changes - auto-submit on valid code
  void _onProductCodeChanged() {
    final codeText = _productCodeController.text.trim();
    if (codeText.isEmpty) return;

    // If code is a valid number and exists in product map, auto-add
    final code = int.tryParse(codeText);
    if (code != null && _productByIndexNo.containsKey(code)) {
      // Small delay to allow user to type more if needed
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_productCodeController.text.trim() == codeText) {
          _lookupProductByCode();
        }
      });
    }
  }

  // Lookup product by code (index number) and add to order
  void _lookupProductByCode() {
    final codeText = _productCodeController.text.trim();
    if (codeText.isEmpty) return;

    final code = int.tryParse(codeText);
    if (code == null) {
      GlassyToast.show(context, 'Invalid product code', kind: GlassyToastKind.warning);
      _productCodeController.clear();
      return;
    }

    final product = _productByIndexNo[code];
    if (product == null) {
      GlassyToast.show(context, 'Product #$code not found', kind: GlassyToastKind.warning);
      _productCodeController.clear();
      return;
    }

    // Check if product already exists in order
    final existingIndex = _orderItems.indexWhere(
      (item) => item.productId == (product.serverId ?? product.id.toString()),
    );

    setState(() {
      if (existingIndex != -1) {
        // Increment quantity
        final existing = _orderItems[existingIndex];
        _orderItems[existingIndex] = existing.copyWith(
          quantity: existing.quantity + 1,
        );
      } else {
        // Add new item
        _orderItems.add(
          _orderItemFromEntity(
            entity: product,
            quantity: 1,
            rate: product.salesPrice,
            discountPercent: 0,
          ),
        );
      }
    });

    _productCodeController.clear();
    HapticFeedback.mediumImpact();

    // Show feedback
    GlassyToast.dismiss();
    GlassyToast.show(context, 'Added: ${product.name}');
  }

  void _showProductDialog({OrderItem? item, int? editIndex}) {
    ProductEntity? selectedProduct;
    final quantityController = TextEditingController(
      text: item?.quantity.toString() ?? '1',
    );
    final rateController = TextEditingController(
      text: item != null ? MoneyFormat.amount(item.rate) : '',
    );
    final discountController = TextEditingController(
      text: item?.discountPercent.toString() ?? '0',
    );
    String searchQuery = '';

    // If editing, find the product
    if (item != null) {
      for (final p in _products) {
        if (p.serverId == item.productId || p.id.toString() == item.productId) {
          selectedProduct = p;
          break;
        }
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final filteredProducts = searchQuery.isEmpty
              ? _products
              : _products
                    .where(
                      (p) =>
                          p.name.toLowerCase().contains(
                            searchQuery.toLowerCase(),
                          ) ||
                          p.indexNo.toString().contains(searchQuery),
                    )
                    .toList();

          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              editIndex != null ? 'Edit Product' : 'Add Product',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.primaryText(context),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Product search
                    if (editIndex == null) ...[
                      TextField(
                        onChanged: (value) {
                          setDialogState(() => searchQuery = value);
                        },
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.primaryText(context),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Search Product',
                          labelStyle: AppTextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.mutedText(context),
                          ),
                          prefixIcon: Icon(
                            Icons.search,
                            color: AppColors.mutedText(context),
                          ),
                          filled: true,
                          fillColor: AppColors.scaffold(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      SizedBox(height: 8),
                      // Product list
                      Container(
                        height: 150,
                        decoration: BoxDecoration(
                          color: AppColors.scaffold(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredProducts.length,
                          itemBuilder: (context, index) {
                            final product = filteredProducts[index];
                            final isSelected =
                                selectedProduct?.id == product.id;
                            return ListTile(
                              dense: true,
                              selected: isSelected,
                              selectedTileColor: AppColors.action(
                                context,
                              ).withValues(alpha: 0.1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              title: Text(
                                product.name,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  color: isSelected
                                      ? AppColors.actionBright(context)
                                      : AppColors.primaryText(context),
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              subtitle: Text(
                                '${MoneyFormat.amount(product.salesPrice)} | Stock: ${product.currentStock}',
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  color: AppColors.mutedText(context),
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () {
                                setDialogState(() {
                                  selectedProduct = product;
                                  rateController.text =
                                      MoneyFormat.amount(product.salesPrice);
                                });
                              },
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 12),
                    ],
                    // Selected product info (for editing)
                    if (editIndex != null && item != null)
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.accentSoft(context, 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory,
                              color: AppColors.accent(context),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.productName,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  color: AppColors.primaryText(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    // Quantity
                    TextField(
                      controller: quantityController,
                      keyboardType: TextInputType.number,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.primaryText(context),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Quantity *',
                        labelStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        filled: true,
                        fillColor: AppColors.scaffold(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Rate
                    TextField(
                      controller: rateController,
                      keyboardType: TextInputType.number,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.primaryText(context),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Rate *',
                        labelStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        prefixText: '₹ ',
                        prefixStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        filled: true,
                        fillColor: AppColors.scaffold(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Discount
                    TextField(
                      controller: discountController,
                      keyboardType: TextInputType.number,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.primaryText(context),
                      ),
                      decoration: InputDecoration(
                        labelText: 'Discount %',
                        labelStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        suffixText: '%',
                        suffixStyle: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                        filled: true,
                        fillColor: AppColors.scaffold(context),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Cancel',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (editIndex == null && selectedProduct == null) {
                    GlassyToast.show(context, 'Please select a product', kind: GlassyToastKind.warning);
                    return;
                  }

                  final quantity = int.tryParse(quantityController.text) ?? 1;
                  final rate = double.tryParse(rateController.text) ?? 0.0;
                  final discount =
                      double.tryParse(discountController.text) ?? 0.0;

                  if (rate <= 0) {
                    GlassyToast.show(context, 'Please enter valid rate', kind: GlassyToastKind.warning);
                    return;
                  }

                  OrderItem newItem;
                  if (editIndex != null && item != null) {
                    // Update existing item - copyWith handles recalculations
                    newItem = item.copyWith(
                      quantity: quantity,
                      rate: rate,
                      discountPercent: discount,
                    );
                  } else {
                    // Create new item from product
                    newItem = _orderItemFromEntity(
                      entity: selectedProduct!,
                      quantity: quantity,
                      rate: rate,
                      discountPercent: discount,
                    );
                  }

                  setState(() {
                    if (editIndex != null) {
                      _orderItems[editIndex] = newItem;
                    } else {
                      _orderItems.add(newItem);
                    }
                  });
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  editIndex != null ? 'Update' : 'Add',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _deleteOrderItem(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Product?',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to remove "${_orderItems[index].productName}"?',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            color: AppColors.secondaryText(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.mutedText(context)),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _orderItems.removeAt(index));
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.red,
              foregroundColor: AppTheme.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Delete',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _viewPaymentQr() async {
    final order = widget.existingOrder;
    if (order == null) return;
    await showEventOrderPaymentQrSheet(context: context, order: order);
  }

  Future<void> _shareOrder() async {
    if (widget.existingOrder == null) return;

    setState(() => _isPdfLoading = true);
    try {
      final shop = await ShopRepository().getShopDetailsForPrint();
      await _pdfService.shareOrderAsPdf(
        order: widget.existingOrder!,
        shopDetails: shop,
      );
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e, fallback: 'Failed to share'), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isPdfLoading = false);
      }
    }
  }

  Future<void> _printOrder() async {
    if (widget.existingOrder == null) return;

    setState(() => _isPdfLoading = true);
    try {
      final shop = await ShopRepository().getShopDetailsForPrint();
      await _pdfService.printOrder(
        order: widget.existingOrder!,
        shopDetails: shop,
      );
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e, fallback: 'Failed to print'), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isPdfLoading = false);
      }
    }
  }
}

// Customer picker bottom sheet widget
class _CustomerPickerSheet extends StatefulWidget {
  final List<CustomerEntity> customers;
  final String? selectedCustomerId;
  final Function(CustomerEntity customer) onCustomerSelected;
  final VoidCallback onAddNew;

  const _CustomerPickerSheet({
    required this.customers,
    required this.onCustomerSelected,
    required this.onAddNew,
    this.selectedCustomerId,
  });

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  late List<CustomerEntity> _filteredCustomers;
  final _searchController = TextEditingController();

  late final AppLocalizations _l = AppLocalizations.of(
    LanguageService.instance.currentLanguage,
  );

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
                  c.name.toLowerCase().contains(lowerQuery) ||
                  c.mobile.toLowerCase().contains(lowerQuery) ||
                  (c.address?.toLowerCase().contains(lowerQuery) ?? false),
            )
            .toList();
      }
    });
  }

  bool _isSelected(CustomerEntity c) =>
      widget.selectedCustomerId != null &&
      widget.selectedCustomerId == (c.serverId ?? 'local_${c.id}');

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.action(context);
    return GlassDraggableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
          children: [
          AppFormSheetHeader(
            icon: Icons.person_rounded,
            title: _l.selectCustomer,
            subtitle:
                '${widget.customers.length} ${_l.customersAvailableSuffix}',
            trailing: Material(
              color: AppTheme.white.withValues(alpha: 0.16),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onAddNew,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.add, color: AppTheme.white, size: 20),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.chipFill(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _filterCustomers,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.primaryText(context),
                ),
                decoration: InputDecoration(
                  hintText: _l.searchCustomerHint,
                  hintStyle: AppTextStyle(
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.mutedText(context),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            _filterCustomers('');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.border(context)),
          // Customers list
          Expanded(
            child: _filteredCustomers.isEmpty
                ? ListView(
                    controller: controller,
                    children: [
                      const SizedBox(height: 48),
                      Icon(
                        Icons.person_off_outlined,
                        size: 56,
                        color: AppColors.mutedText(context),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          _l.noCustomersFound,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.secondaryText(context),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: TextButton.icon(
                          onPressed: widget.onAddNew,
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            _l.addNewCustomer,
                            style: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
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
                    itemCount: _filteredCustomers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final customer = _filteredCustomers[index];
                      final selected = _isSelected(customer);
                      return Material(
                        color: AppTheme.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => widget.onCustomerSelected(customer),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: selected
                                  ? accent.withValues(alpha: 0.08)
                                  : AppColors.scaffold(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? accent
                                    : AppColors.border(context),
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      customer.name.isNotEmpty
                                          ? customer.name[0].toUpperCase()
                                          : '?',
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        customer.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                          color: AppColors.primaryText(context),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        customerSubtitle(
                                          mobile: customer.mobile,
                                          address: customer.address,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: AppColors.mutedText(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (selected)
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
    );
  }
}

// Product Selection Sheet - Billing page style
class _ProductSelectionSheet extends StatefulWidget {
  final List<ProductEntity> products;
  final Map<int, ProductEntity> productByIndexNo;
  final Function(
    ProductEntity product,
    int quantity,
    double rate,
    double discount,
  )
  onProductSelected;
  final Function(Map<String, dynamic> productData) onBarcodeScanned;
  final VoidCallback onAddNew;

  const _ProductSelectionSheet({
    required this.products,
    required this.productByIndexNo,
    required this.onProductSelected,
    required this.onBarcodeScanned,
    required this.onAddNew,
  });

  @override
  State<_ProductSelectionSheet> createState() => _ProductSelectionSheetState();
}

class _ProductSelectionSheetState extends State<_ProductSelectionSheet> {
  final _searchController = TextEditingController();
  final _codeController = TextEditingController();
  final _codeFocusNode = FocusNode();
  final _quantityController = TextEditingController(text: '1');
  final _rateController = TextEditingController();
  final _discountController = TextEditingController(text: '0');

  late final AppLocalizations _l = AppLocalizations.of(
    LanguageService.instance.currentLanguage,
  );

  ProductEntity? _selectedProduct;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _codeController.dispose();
    _codeFocusNode.dispose();
    _quantityController.dispose();
    _rateController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _selectProduct(ProductEntity product) {
    setState(() {
      _selectedProduct = product;
      _rateController.text = MoneyFormat.amount(product.salesPrice);
    });
    // Show snackbar feedback
    GlassyToast.dismiss();
    GlassyToast.show(context, 'Selected: ${product.name}');
  }

  void _lookupByCode() {
    final codeText = _codeController.text.trim();
    if (codeText.isEmpty) return;

    final code = int.tryParse(codeText);
    if (code == null) {
      GlassyToast.show(context, 'Invalid code', kind: GlassyToastKind.warning);
      _codeController.clear();
      return;
    }

    final product = widget.productByIndexNo[code];
    if (product == null) {
      GlassyToast.show(context, 'Product not found #$code', kind: GlassyToastKind.warning);
      _codeController.clear();
      return;
    }

    _selectProduct(product);
    _codeController.clear();
    HapticFeedback.mediumImpact();
  }

  void _openBarcodeScanner() {
    Navigator.pop(context);
    BarcodeScannerSheet.show(
      context,
      onProductScanned: widget.onBarcodeScanned,
    );
  }

  void _addProduct() {
    if (_selectedProduct == null) {
      GlassyToast.show(context, 'Please select a product', kind: GlassyToastKind.warning);
      return;
    }

    final quantity = int.tryParse(_quantityController.text) ?? 1;
    final rate = double.tryParse(_rateController.text) ?? 0.0;
    final discount = double.tryParse(_discountController.text) ?? 0.0;

    if (rate <= 0) {
      GlassyToast.show(context, 'Please enter valid rate', kind: GlassyToastKind.warning);
      return;
    }

    widget.onProductSelected(_selectedProduct!, quantity, rate, discount);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final filteredProducts = _searchQuery.isEmpty
        ? widget.products
        : widget.products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                    p.indexNo.toString().contains(_searchQuery),
              )
              .toList();

    return GlassDraggableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
        children: [
          AppFormSheetHeader(
            icon: Icons.add_shopping_cart_rounded,
            title: _l.selectProduct,
            subtitle:
                '${widget.products.length} ${_l.productsAvailableSuffix}',
            trailing: Material(
              color: AppTheme.white.withValues(alpha: 0.16),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onAddNew,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.add, color: AppTheme.white, size: 20),
                ),
              ),
            ),
          ),
          // Combined search bar (like billing page)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.scaffold(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accentSoft(context, 0.2)),
              ),
              child: Row(
                children: [
                  // Flash icon for quick add
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppTheme.amber700, AppTheme.amber600],
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.flash_on_rounded,
                      color: AppTheme.white,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Code input field
                  Expanded(
                    child: TextField(
                      controller: _codeController,
                      focusNode: _codeFocusNode,
                      keyboardType: TextInputType.number,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter product code',
                        hintStyle: TextStyle(
                          color: AppColors.mutedText(context),
                          fontWeight: FontWeight.w400,
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onSubmitted: (_) => _lookupByCode(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Search button - scrolls to search section
                  GestureDetector(
                    onTap: () {
                      // Focus on search and trigger keyboard
                      _codeController.clear();
                      FocusScope.of(context).requestFocus(FocusNode());
                      Future.delayed(Duration(milliseconds: 100), () {
                        _searchController
                            .selection = TextSelection.fromPosition(
                          TextPosition(offset: _searchController.text.length),
                        );
                      });
                    },
                    child: Container(
                      padding: EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.search_rounded,
                        color: AppColors.accent(context),
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Barcode scan button
                  GestureDetector(
                    onTap: _openBarcodeScanner,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: AppColors.headerGradient(context),
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.barcode_reader,
                        color: AppTheme.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 12),
          // Search field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.chipFill(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.primaryText(context),
                ),
                decoration: InputDecoration(
                  hintText: _l.searchByProduct,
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
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Products list
          Expanded(
            child: filteredProducts.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 48,
                          color: AppTheme.grey400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _l.noProductsFound,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: controller,
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredProducts.length,
                    itemBuilder: (context, index) {
                      final product = filteredProducts[index];
                      final isSelected = _selectedProduct?.id == product.id;

                      return Container(
                        margin: EdgeInsets.only(bottom: 8),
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
                        child: Material(
                          color: AppTheme.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _selectProduct(product),
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  // Product index badge
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AppColors.action(context),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Center(
                                      child: Text(
                                        product.indexNo > 0
                                            ? '${product.indexNo}'
                                            : '#',
                                        style: const AppTextStyle(
                                          color: AppTheme.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  // Product details
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          product.name,
                                          style: const AppTextStyle(
                                            fontFamily: 'Poppins',
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Text(
                                              MoneyFormat.rupee(product.salesPrice),
                                              style: AppTextStyle(
                                                fontFamily: 'Poppins',
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: AppColors.accent(
                                                  context,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Stock: ${product.currentStock}',
                                              style: AppTextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 11,
                                                color: AppColors.mutedText(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Selection indicator
                                  if (isSelected)
                                    Icon(
                                      Icons.check_circle,
                                      color: AppColors.accent(context),
                                      size: 24,
                                    )
                                  else
                                    Icon(
                                      Icons.add_circle_outline,
                                      color: AppTheme.grey400,
                                      size: 24,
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
          // Selected product and add button
          if (_selectedProduct != null) _buildSelectedProductSection(),
        ],
        ),
      ),
    );
  }

  Widget _buildSelectedProductSection() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.transparent,
        border: Border(
          top: BorderSide(
            color: AppColors.action(context).withValues(alpha: 0.18),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Selected product card
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accentSoft(context, 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.accent(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedProduct!.name,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryText(context),
                          ),
                        ),
                        Text(
                          MoneyFormat.rupee(
                            double.tryParse(_rateController.text) ??
                                _selectedProduct!.salesPrice,
                          ),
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
                    onPressed: () => setState(() => _selectedProduct = null),
                    icon: const Icon(Icons.close, color: AppTheme.grey),
                    iconSize: 20,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Quantity, Rate, Discount row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: TextInputType.number,
                    style: AppTextStyle(fontFamily: 'Poppins'),
                    decoration: InputDecoration(
                      labelText: 'Qty',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _rateController,
                    keyboardType: TextInputType.number,
                    style: AppTextStyle(fontFamily: 'Poppins'),
                    decoration: InputDecoration(
                      labelText: 'Rate',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                        fontSize: 12,
                      ),
                      prefixText: '₹ ',
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _discountController,
                    keyboardType: TextInputType.number,
                    style: AppTextStyle(fontFamily: 'Poppins'),
                    decoration: InputDecoration(
                      labelText: 'Disc%',
                      labelStyle: AppTextStyle(
                        fontFamily: 'Poppins',
                        color: AppColors.mutedText(context),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: AppColors.scaffold(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Add button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _addProduct,
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(
                  _l.addToOrder,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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

class _EventServiceChargeDraft {
  final String description;
  final double amount;

  const _EventServiceChargeDraft({
    required this.description,
    required this.amount,
  });
}

/// Full-screen add form (owns its TextEditingControllers) — same pattern as
/// billing's service-charge page so disposing controllers never crashes.
class _AddEventServiceChargePage extends StatefulWidget {
  final AppLocalizations l10n;

  const _AddEventServiceChargePage({required this.l10n});

  @override
  State<_AddEventServiceChargePage> createState() =>
      _AddEventServiceChargePageState();
}

class _AddEventServiceChargePageState extends State<_AddEventServiceChargePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descController;
  late final TextEditingController _amountController;

  AppLocalizations get _l10n => widget.l10n;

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
    Navigator.of(context).pop(
      _EventServiceChargeDraft(description: description, amount: amount),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _l10n.otherServiceCharges,
            subtitle: _l10n.addServiceChargeSubtitle,
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _l10n.addServiceChargeHelp,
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
                      textCapitalization: TextCapitalization.sentences,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: _l10n.serviceDescription,
                        hintText: _l10n.serviceDescriptionHint,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return _l10n.enterServiceDescription;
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
                        labelText: _l10n.serviceChargesAmountLabel,
                        prefixText: '₹ ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (v) {
                        final amount = double.tryParse(v?.trim() ?? '');
                        if (amount == null || amount <= 0) {
                          return _l10n.enterValidAmount;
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
                      child: Text(_l10n.addServiceCharge),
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
}
