// Compact "add customer" / "add product" sheets for the event and sales order
// screen (same idea as the + buttons on the purchase screen). Records are
// created through the same offline controllers + sync services as the full
// forms - no new collection, no direct Firestore writes, and nothing here
// touches the customer ledger (opening balance is always 0).
// Feature: event-order-pickers.
import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import '../../../customer/data/services/customer_sync_service.dart';
import '../../../customer/offline/controllers/customer_offline_controller.dart';
import '../../../customer/offline/entities/customer_entity.dart';
import '../../../product/data/services/product_sync_service.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../product/offline/entities/product_entity.dart';
import '../../domain/utils/event_order_quick_add_logic.dart';

/// Result of a quick add. [alreadyExisted] means an identical record was found
/// and reused instead of creating a duplicate.
class QuickAddResult<T> {
  final T entity;
  final bool alreadyExisted;
  const QuickAddResult(this.entity, {this.alreadyExisted = false});
}

class QuickAddOrderSheets {
  QuickAddOrderSheets._();

  static Future<QuickAddResult<CustomerEntity>?> customer(
    BuildContext context,
  ) async {
    final result = await showAppFormSheet<QuickAddResult<CustomerEntity>>(
      context: context,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, controller) =>
          _QuickAddBody(isCustomer: true, scrollController: controller),
    );
    if (result != null && context.mounted) {
      final l = AppLocalizations(LanguageService.instance.currentLanguage);
      GlassyToast.show(
        context,
        result.alreadyExisted
            ? l.partyAlreadyExistsSelected
            : l.customerAddedSuccessfully,
      );
    }
    return result;
  }

  static Future<QuickAddResult<ProductEntity>?> product(
    BuildContext context,
  ) async {
    final result = await showAppFormSheet<QuickAddResult<ProductEntity>>(
      context: context,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, controller) =>
          _QuickAddBody(isCustomer: false, scrollController: controller),
    );
    if (result != null && context.mounted) {
      final l = AppLocalizations(LanguageService.instance.currentLanguage);
      GlassyToast.show(
        context,
        result.alreadyExisted
            ? l.partyAlreadyExistsSelected
            : l.productAddedSuccessfully,
      );
    }
    return result;
  }
}

class _QuickAddBody extends StatefulWidget {
  final bool isCustomer;
  final ScrollController scrollController;
  const _QuickAddBody({
    required this.isCustomer,
    required this.scrollController,
  });

  @override
  State<_QuickAddBody> createState() => _QuickAddBodyState();
}

class _QuickAddBodyState extends State<_QuickAddBody> {
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController(); // customer mobile
  final _addressCtrl = TextEditingController(); // customer address
  final _salesCtrl = TextEditingController(); // product sales price
  final _purchaseCtrl = TextEditingController(); // product purchase price
  bool _saving = false;

  late final AppLocalizations _l = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );

  bool get _isCustomer => widget.isCustomer;

  bool get _canSave {
    if (_saving || _nameCtrl.text.trim().isEmpty) return false;
    if (_isCustomer) return isValidCustomerMobile(_mobileCtrl.text);
    return parsePositivePrice(_salesCtrl.text) != null &&
        parseOptionalPrice(_purchaseCtrl.text) != null;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _addressCtrl.dispose();
    _salesCtrl.dispose();
    _purchaseCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    try {
      final Object result = _isCustomer
          ? await _saveCustomer()
          : await _saveProduct();
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      GlassyToast.show(
        context,
        '${_isCustomer ? _l.errorAddingCustomer : _l.errorAddingProduct}: $e',
        isError: true,
      );
    }
  }

  Future<QuickAddResult<CustomerEntity>> _saveCustomer() async {
    final name = _nameCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final mobile = _mobileCtrl.text.trim();
    final controller = CustomerOfflineController.instance;
    // Same mobile number = same customer, never create a duplicate.
    final existing = await controller.getCustomerByMobile(mobile);
    if (existing != null) {
      return QuickAddResult(existing, alreadyExisted: true);
    }
    final address = _addressCtrl.text.trim();
    final created = await controller.addCustomer(
      name: name,
      mobile: mobile,
      address: address.isEmpty ? null : address,
    );
    CustomerSyncService.instance.syncNow();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return QuickAddResult(created);
  }

  Future<QuickAddResult<ProductEntity>> _saveProduct() async {
    final name = _nameCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final controller = ProductOfflineController.instance;
    final existing = await controller.findDuplicateProduct(name, '');
    if (existing != null) {
      return QuickAddResult(existing, alreadyExisted: true);
    }
    final created = await controller.addProduct(
      name: name,
      purchasePrice: parseOptionalPrice(_purchaseCtrl.text) ?? 0,
      salesPrice: parsePositivePrice(_salesCtrl.text) ?? 0,
      currentStock: 0,
    );
    ProductSyncService.instance.syncNow();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.product);
    return QuickAddResult(created);
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool required = false,
    TextInputType? keyboardType,
    int? maxLength,
    List<TextInputFormatter>? formatters,
    TextCapitalization capitalization = TextCapitalization.words,
    String? prefixText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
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
              if (required)
                const Text(' *', style: TextStyle(color: AppTheme.red)),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            maxLength: maxLength,
            inputFormatters:
                formatters ?? AppTextCase.formatters(capitalization),
            textCapitalization: capitalization,
            onChanged: (_) => setState(() {}),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.primaryText(context),
            ),
            decoration: InputDecoration(
              hintText: hint,
              counterText: '',
              prefixText: prefixText,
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
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final priceFormatter = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: _isCustomer
          ? Icons.person_add_alt_1_rounded
          : Icons.add_box_rounded,
      title: _isCustomer ? _l.addNewCustomer : _l.addNewProduct,
      onClose: () {
        if (!_saving) Navigator.pop(context);
      },
      footer: AppFormSheetFooter(
        cancelLabel: _l.cancel,
        onCancel: () {
          if (!_saving) Navigator.pop(context);
        },
        primaryLabel: _isCustomer ? _l.addCustomer : _l.addProduct,
        primaryIcon: Icons.add_rounded,
        primaryLoading: _saving,
        onPrimary: _canSave ? _save : null,
      ),
      body: Column(
        children: [
          AppFormSectionCard(
            title: _l.sectionBasicDetails,
            children: [
              _field(
                controller: _nameCtrl,
                label: _isCustomer ? _l.customerName : _l.productName,
                hint: _isCustomer ? _l.customerName : _l.enterProductName,
                icon: _isCustomer
                    ? Icons.person_outline_rounded
                    : Icons.inventory_2_outlined,
                required: true,
              ),
              if (_isCustomer) ...[
                _field(
                  controller: _mobileCtrl,
                  label: _l.contactNumber,
                  hint: _l.enterTenDigitNumber,
                  icon: Icons.phone_outlined,
                  required: true,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  capitalization: TextCapitalization.none,
                ),
                _field(
                  controller: _addressCtrl,
                  label: '${_l.address} (${_l.optional})',
                  hint: _l.address,
                  icon: Icons.location_on_outlined,
                ),
                if (_mobileCtrl.text.isNotEmpty &&
                    !isValidCustomerMobile(_mobileCtrl.text))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _l.enterValid10DigitPhone,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppTheme.error,
                      ),
                    ),
                  ),
              ],
            ],
          ),
          if (!_isCustomer) ...[
            const SizedBox(height: 14),
            AppFormSectionCard(
              title: _l.pricing,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        controller: _salesCtrl,
                        label: _l.salesPrice,
                        hint: '0',
                        icon: Icons.sell_outlined,
                        required: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        formatters: priceFormatter,
                        capitalization: TextCapitalization.none,
                        prefixText: '₹ ',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        controller: _purchaseCtrl,
                        label: '${_l.purchasePrice} (${_l.optional})',
                        hint: '0',
                        icon: Icons.shopping_cart_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        formatters: priceFormatter,
                        capitalization: TextCapitalization.none,
                        prefixText: '₹ ',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
