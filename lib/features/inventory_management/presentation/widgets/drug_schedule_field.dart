import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/domain/utils/pharmacy_stock_policy.dart';
import 'package:flutter/material.dart';

/// Drug schedule of a medicine: None, H, H1 or X. Medical shops only.
/// Feature: pharmacy-medical-shop.
class DrugScheduleField extends StatelessWidget {
  const DrugScheduleField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.localizations,
  });

  static const List<String> _schedules = ['H', 'H1', 'X'];

  final String? value;
  final ValueChanged<String?> onChanged;
  final AppLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    final selected = PharmacyStockPolicy.normalizeSchedule(value);
    final action = AppColors.action(context);
    Widget chip(String label, String? schedule) {
      final on = selected == schedule;
      return ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        selectedColor: action.withValues(alpha: 0.16),
        backgroundColor: AppColors.inputFill(context),
        side: BorderSide(color: on ? action : AppColors.border(context)),
        labelStyle: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on
              ? AppColors.actionBright(context)
              : AppColors.primaryText(context),
        ),
        onSelected: (_) => onChanged(schedule),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          localizations.drugSchedule,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip(localizations.drugScheduleNone, null),
            for (final schedule in _schedules) chip(schedule, schedule),
            // Typed on the Products page, for example G.
            if (selected != null && !_schedules.contains(selected))
              chip(selected, selected),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          localizations.drugScheduleHint,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            color: AppColors.mutedText(context),
          ),
        ),
      ],
    );
  }
}
