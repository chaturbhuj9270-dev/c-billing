import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';

/// Drawer list of purchase units. Selection only; never writes stock or ledger.
abstract final class PurchaseUnitPickSheet {
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required List<String> units,
    String? selected,
  }) {
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    return showAppFormSheet<String>(
      context: context,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (sheetContext, controller) => _PurchaseUnitPickBody(
        scrollController: controller,
        localizations: l,
        title: title,
        units: units,
        selected: selected,
      ),
    );
  }
}

class _PurchaseUnitPickBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final String title;
  final List<String> units;
  final String? selected;

  const _PurchaseUnitPickBody({
    required this.scrollController,
    required this.localizations,
    required this.title,
    required this.units,
    this.selected,
  });

  @override
  State<_PurchaseUnitPickBody> createState() => _PurchaseUnitPickBodyState();
}

class _PurchaseUnitPickBodyState extends State<_PurchaseUnitPickBody> {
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

  List<String> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return widget.units;
    return widget.units
        .where((u) => u.toLowerCase().contains(q))
        .toList(growable: false);
  }

  bool _isSelected(String unit) {
    final selected = widget.selected?.trim() ?? '';
    if (selected.isEmpty) return false;
    return PurchaseSettingsService.unitNamesMatch(unit, selected);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    final filtered = _filtered;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.straighten_rounded,
      title: widget.title,
      subtitle: l.selectUnit,
      onClose: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              color: AppColors.fieldText(context),
            ),
            decoration: InputDecoration(
              hintText: l.searchUnits,
              hintStyle: AppTextStyle(
                fontFamily: 'Poppins',
                color: AppColors.fieldHint(context),
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: AppColors.secondaryText(context),
              ),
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
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.straighten_rounded,
                    size: 40,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _searchCtrl.text.trim().isEmpty
                        ? l.noUnitsAvailable
                        : l.noUnitsFound,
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
            ...filtered.map((unit) {
              final selected = _isSelected(unit);
              final action = AppColors.action(context);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context, unit),
                    borderRadius: BorderRadius.circular(14),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: selected
                            ? action.withValues(alpha: 0.12)
                            : AppColors.inputFill(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? action : AppColors.border(context),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.straighten_rounded,
                              size: 20,
                              color: selected
                                  ? AppColors.actionBright(context)
                                  : AppColors.mutedText(context),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                unit,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryText(context),
                                ),
                              ),
                            ),
                          ],
                        ),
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
