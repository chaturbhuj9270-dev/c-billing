import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import '../../../company/data/services/company_sync_service.dart';
import '../../../company/offline/controllers/company_offline_controller.dart';
import '../../../supplier/data/services/supplier_sync_service.dart';
import '../../../supplier/offline/controllers/supplier_offline_controller.dart';
import '../../domain/utils/quick_add_party_logic.dart';

/// Result of a quick add: the picker item to auto-select and whether an
/// identical record already existed (in which case nothing new was created).
class QuickAddPartyResult {
  final Map<String, dynamic> pickerItem;
  final bool alreadyExisted;
  const QuickAddPartyResult(this.pickerItem, {this.alreadyExisted = false});
}

enum _PartyKind { company, supplier }

/// Compact "add company / add supplier" sheet used from the add product screen
/// so a new party can be created without leaving the form. It creates records
/// through the same offline controllers + sync services as the full forms.
class QuickAddPartySheet {
  QuickAddPartySheet._();

  static Future<QuickAddPartyResult?> company(BuildContext context) =>
      _open(context, _PartyKind.company);

  static Future<QuickAddPartyResult?> supplier(BuildContext context) =>
      _open(context, _PartyKind.supplier);

  static Future<QuickAddPartyResult?> _open(
    BuildContext context,
    _PartyKind kind,
  ) async {
    final result = await showAppFormSheet<QuickAddPartyResult>(
      context: context,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (sheetContext, controller) =>
          _QuickAddPartyBody(kind: kind, scrollController: controller),
    );
    if (result != null && context.mounted) {
      final l = AppLocalizations(LanguageService.instance.currentLanguage);
      GlassyToast.show(
        context,
        result.alreadyExisted
            ? l.partyAlreadyExistsSelected
            : (kind == _PartyKind.company
                  ? l.companyAddedSuccessfully
                  : l.supplierAddedSuccessfully),
      );
    }
    return result;
  }
}

class _QuickAddPartyBody extends StatefulWidget {
  final _PartyKind kind;
  final ScrollController scrollController;
  const _QuickAddPartyBody({
    required this.kind,
    required this.scrollController,
  });

  @override
  State<_QuickAddPartyBody> createState() => _QuickAddPartyBodyState();
}

class _QuickAddPartyBodyState extends State<_QuickAddPartyBody> {
  final _nameCtrl = TextEditingController(); // company / agency name
  final _personCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  bool _saving = false;

  late final AppLocalizations _l = AppLocalizations(
    LanguageService.instance.currentLanguage,
  );

  bool get _isCompany => widget.kind == _PartyKind.company;

  bool get _canSave {
    if (_nameCtrl.text.trim().isEmpty) return false;
    return !_saving;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _personCtrl.dispose();
    _contactCtrl.dispose();
    _gstCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final contact = _contactCtrl.text.trim();
    if (!isValidOptionalMobile(contact)) {
      GlassyToast.show(context, _l.enterValid10DigitPhone, kind: GlassyToastKind.warning);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = _isCompany
          ? await _saveCompany(contact)
          : await _saveSupplier(contact);
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      GlassyToast.show(
        context,
        '${_isCompany ? _l.errorAddingCompany : _l.errorAddingSupplier}: $e',
        isError: true,
      );
    }
  }

  Future<QuickAddPartyResult> _saveCompany(String contact) async {
    final name = _nameCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final controller = CompanyOfflineController.instance;
    final existing = findPartyByName(
      await controller.getAllCompanies(),
      name,
      (c) => c.companyName,
    );
    if (existing != null) {
      return QuickAddPartyResult(
        companyPickerMap(
          id: existing.serverId ?? existing.id.toString(),
          companyName: existing.companyName,
        ),
        alreadyExisted: true,
      );
    }
    final created = await controller.addCompany(
      companyName: name,
      contact: contact,
    );
    CompanySyncService.instance.syncNow();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.company);
    return QuickAddPartyResult(
      companyPickerMap(
        id: created.serverId ?? created.id.toString(),
        companyName: created.companyName,
      ),
    );
  }

  Future<QuickAddPartyResult> _saveSupplier(String contact) async {
    final agency = _nameCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final controller = SupplierOfflineController.instance;
    final all = await controller.getAllSuppliers();
    // Older suppliers may have a middle name, which most pages leave out.
    final existing =
        findPartyByName(all, agency, (s) => '${s.firstName} ${s.lastName}') ??
        findPartyByName(all, agency, (s) => s.fullName);
    if (existing != null) {
      return QuickAddPartyResult(
        supplierPickerMap(
          id: purchaseSupplierPickerId(
            serverId: existing.serverId,
            localId: existing.id,
          ),
          firstName: existing.firstName,
          lastName: existing.lastName,
          gstNumber: existing.gstNumber,
        ),
        alreadyExisted: true,
      );
    }
    final created = await controller.addSupplier(
      firstName: agency,
      contactPerson: _personCtrl.text.trim(),
      supplierCode: '',
      contact: contact,
      gstNumber: _gstCtrl.text.trim(),
    );
    SupplierSyncService.instance.syncNow();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.supplier);
    return QuickAddPartyResult(
      supplierPickerMap(
        id: purchaseSupplierPickerId(
          serverId: created.serverId,
          localId: created.id,
        ),
        firstName: created.firstName,
        lastName: created.lastName,
        gstNumber: created.gstNumber,
      ),
    );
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
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: _isCompany ? Icons.business_rounded : Icons.person_add_rounded,
      title: _isCompany ? _l.addNewCompany : _l.addNewSupplier,
      onClose: () {
        if (!_saving) Navigator.pop(context);
      },
      footer: AppFormSheetFooter(
        cancelLabel: _l.cancel,
        onCancel: () {
          if (!_saving) Navigator.pop(context);
        },
        primaryLabel: _isCompany ? _l.addCompany : _l.addSupplier,
        primaryIcon: Icons.add_rounded,
        primaryLoading: _saving,
        onPrimary: _canSave ? _save : null,
      ),
      body: AppFormSectionCard(
        title: _l.sectionBasicDetails,
        children: [
          if (_isCompany)
            _field(
              controller: _nameCtrl,
              label: _l.companyName,
              hint: _l.enterCompanyName,
              icon: Icons.business_rounded,
              required: true,
            )
          else ...[
            _field(
              controller: _nameCtrl,
              label: _l.agencyName,
              hint: _l.enterAgencyName,
              icon: Icons.storefront_outlined,
              required: true,
            ),
            _field(
              controller: _personCtrl,
              label: '${_l.supplierPerson} (${_l.optional})',
              hint: _l.enterSupplierPerson,
              icon: Icons.person_outline_rounded,
            ),
          ],
          _field(
            controller: _contactCtrl,
            label: '${_l.contactNumber} (${_l.optional})',
            hint: _l.enterTenDigitNumber,
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            formatters: [FilteringTextInputFormatter.digitsOnly],
            capitalization: TextCapitalization.none,
          ),
          // Supplier GSTIN kept for purchase ITC / GSTR-2; company GST is not.
          if (!_isCompany)
            _field(
              controller: _gstCtrl,
              label: '${_l.gstNumber} (${_l.optional})',
              hint: _l.gstNumber,
              icon: Icons.receipt_long_outlined,
              capitalization: TextCapitalization.characters,
            ),
        ],
      ),
    );
  }
}
