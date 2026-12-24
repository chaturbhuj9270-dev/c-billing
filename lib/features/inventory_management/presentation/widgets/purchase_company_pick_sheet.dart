import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart';

/// AppFormSheet company picker for Purchase (search + quick-add).
///
/// Returns the same picker map shape used by [PurchasePage] (`id`, `companyName`).
abstract final class PurchaseCompanyPickSheet {
  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required List<Map<String, dynamic>> companies,
    String? selectedId,
  }) {
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    return showAppFormSheet<Map<String, dynamic>>(
      context: context,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (sheetContext, controller) => _PurchaseCompanyPickBody(
        scrollController: controller,
        localizations: l,
        companies: companies,
        selectedId: selectedId,
      ),
    );
  }
}

class _PurchaseCompanyPickBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final List<Map<String, dynamic>> companies;
  final String? selectedId;

  const _PurchaseCompanyPickBody({
    required this.scrollController,
    required this.localizations,
    required this.companies,
    this.selectedId,
  });

  @override
  State<_PurchaseCompanyPickBody> createState() =>
      _PurchaseCompanyPickBodyState();
}

class _PurchaseCompanyPickBodyState extends State<_PurchaseCompanyPickBody> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return widget.companies;
    return widget.companies.where((c) {
      final name = (c['companyName'] as String? ?? '').toLowerCase();
      return name.contains(q);
    }).toList();
  }

  Future<void> _quickAdd() async {
    final result = await QuickAddPartySheet.company(context);
    if (result == null || !mounted) return;
    Navigator.of(context).pop(result.pickerItem);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.apartment_rounded,
      title: l.selectCompany,
      subtitle: '${widget.companies.length} ${l.companiesAvailable}',
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.addNewCompany,
          icon: Icons.add_business_rounded,
          expanded: true,
          onPressed: _quickAdd,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: l.searchByCompany,
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppColors.scaffold(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          if (_filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.business_outlined,
                    size: 40,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _searchCtrl.text.trim().isEmpty
                        ? l.noCompaniesAvailable
                        : l.noCompaniesFound,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._filtered.map((company) {
              final id = company['id']?.toString();
              final selected =
                  id != null &&
                  widget.selectedId != null &&
                  id == widget.selectedId;
              final action = AppColors.action(context);
              final name = company['companyName']?.toString() ?? '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context, company),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? action.withValues(alpha: 0.08)
                            : AppColors.card(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? action : AppColors.border(context),
                          width: selected ? 1.5 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.black.withValues(
                              alpha:
                                  AppColors.isDark(context) ? 0.22 : 0.04,
                            ),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: action.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                name.isNotEmpty
                                    ? name.substring(0, 1).toUpperCase()
                                    : 'C',
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: AppColors.actionBright(context),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              name,
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.primaryText(context),
                              ),
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.chevron_right_rounded,
                            color: selected
                                ? AppColors.actionBright(context)
                                : AppColors.mutedText(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
