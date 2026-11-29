// Compact "add customer" / "add product" sheets for the event and sales order
// screen (same idea as the + buttons on the purchase screen). Records are
// created through the same offline controllers + sync services as the full
// forms - no new collection, no direct Firestore writes, and nothing here
// touches the customer ledger (opening balance is always 0).
// Feature: event-order-pickers.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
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
    final result = await showAppBottomSheet<QuickAddResult<CustomerEntity>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (_) => const _QuickAddBody(isCustomer: true),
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
    final result = await showAppBottomSheet<QuickAddResult<ProductEntity>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (_) => const _QuickAddBody(isCustomer: false),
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
  const _QuickAddBody({required this.isCustomer});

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
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLength: maxLength,
        inputFormatters: formatters,
        textCapitalization: capitalization,
        onChanged: (_) => setState(() {}),
        style: TextStyle(
          fontFamily: 'Literata',
          color: AppColors.primaryText(context),
        ),
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          counterText: '',
          prefixText: prefixText,
          prefixIcon: Icon(icon, color: AppColors.mutedText(context)),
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
              width: 1.6,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.action(context);
    final priceFormatter = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlassSheetHandle(),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _isCustomer
                        ? Icons.person_add_alt_1_rounded
                        : Icons.add_box_rounded,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _isCustomer ? _l.addNewCustomer : _l.addNewProduct,
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
            ] else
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
            if (_isCustomer &&
                _mobileCtrl.text.isNotEmpty &&
                !isValidCustomerMobile(_mobileCtrl.text))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _l.enterValid10DigitPhone,
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontSize: 12,
                    color: AppTheme.error,
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _canSave ? _save : null,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded, size: 20),
                label: Text(
                  _isCustomer ? _l.addCustomer : _l.addProduct,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Literata',
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: AppTheme.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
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
