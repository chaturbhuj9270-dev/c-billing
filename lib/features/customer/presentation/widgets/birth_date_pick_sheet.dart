import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/customer/domain/birth_date_picker_flow.dart';

/// Birth date drawer: years first, then months, then the day.
/// Selection only. Does not save the customer or write the ledger.
abstract final class BirthDatePickSheet {
  static Future<DateTime?> show(
    BuildContext context, {
    required String title,
    DateTime? initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
  }) {
    final now = birthDateOnly(DateTime.now());
    final last = birthDateOnly(lastDate ?? now);
    final first = birthDateOnly(firstDate ?? DateTime(birthDateFirstYear));
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    return showAppFormSheet<DateTime>(
      context: context,
      useRootNavigator: true,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (sheetContext, controller) => _BirthDatePickBody(
        scrollController: controller,
        localizations: l,
        title: title,
        firstDate: first,
        lastDate: last.isBefore(first) ? first : last,
        initialDate: initialDate,
      ),
    );
  }
}

class _BirthDatePickBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final String title;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? initialDate;

  const _BirthDatePickBody({
    required this.scrollController,
    required this.localizations,
    required this.title,
    required this.firstDate,
    required this.lastDate,
    this.initialDate,
  });

  @override
  State<_BirthDatePickBody> createState() => _BirthDatePickBodyState();
}

class _BirthDatePickBodyState extends State<_BirthDatePickBody> {
  late final BirthDatePickerFlow _flow;
  final _focusYearKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _flow = BirthDatePickerFlow(
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      initialDate: widget.initialDate,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealFocusYear());
  }

  void _revealFocusYear() {
    final target = _focusYearKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.35,
      duration: const Duration(milliseconds: 220),
    );
  }

  String get _subtitle {
    final l = widget.localizations;
    switch (_flow.step) {
      case BirthDatePickerStep.year:
        return l.birthDateSelectYear;
      case BirthDatePickerStep.month:
        return l.birthDateSelectMonth;
      case BirthDatePickerStep.day:
        return l.birthDateSelectDay;
    }
  }

  void _onYear(int year) {
    setState(() => _flow.chooseYear(year));
  }

  void _onMonth(int month) {
    setState(() => _flow.chooseMonth(month));
  }

  void _onDay(int day) {
    final picked = _flow.chooseDay(day);
    if (picked == null) return;
    Navigator.pop(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.cake_outlined,
      title: widget.title,
      subtitle: _subtitle,
      onClose: () => Navigator.pop(context),
      footer: AppFormSheetFooter(
        cancelLabel: l.cancel,
        onCancel: () => Navigator.pop(context),
        primaryLabel: l.done,
        primaryIcon: Icons.check_rounded,
        onPrimary: _flow.confirmedDate == null
            ? null
            : () => Navigator.pop(context, _flow.confirmedDate),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StepTrail(
            localizations: l,
            flow: _flow,
            onYear: () => setState(_flow.showYears),
            onMonth: () => setState(_flow.showMonths),
          ),
          const SizedBox(height: 14),
          switch (_flow.step) {
            BirthDatePickerStep.year => _YearGrid(
              flow: _flow,
              focusYearKey: _focusYearKey,
              onYear: _onYear,
            ),
            BirthDatePickerStep.month => _MonthGrid(
              flow: _flow,
              localizations: l,
              onMonth: _onMonth,
            ),
            BirthDatePickerStep.day => _DayGrid(
              flow: _flow,
              localizations: l,
              onDay: _onDay,
            ),
          },
        ],
      ),
    );
  }
}

class _StepTrail extends StatelessWidget {
  final AppLocalizations localizations;
  final BirthDatePickerFlow flow;
  final VoidCallback onYear;
  final VoidCallback onMonth;

  const _StepTrail({
    required this.localizations,
    required this.flow,
    required this.onYear,
    required this.onMonth,
  });

  @override
  Widget build(BuildContext context) {
    final months = localizations.birthDateMonthNames;
    final yearLabel = flow.selectedYear?.toString() ?? localizations.birthDateYearStep;
    final monthLabel = flow.selectedMonth == null
        ? localizations.birthDateMonthStep
        : months[flow.selectedMonth! - 1];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _TrailChip(
          label: yearLabel,
          active: flow.step == BirthDatePickerStep.year,
          enabled: true,
          onTap: onYear,
        ),
        Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: AppColors.mutedText(context),
        ),
        _TrailChip(
          label: monthLabel,
          active: flow.step == BirthDatePickerStep.month,
          enabled: flow.selectedYear != null,
          onTap: flow.selectedYear == null ? null : onMonth,
        ),
        Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: AppColors.mutedText(context),
        ),
        _TrailChip(
          label: flow.selectedDay?.toString() ?? localizations.birthDateDayStep,
          active: flow.step == BirthDatePickerStep.day,
          enabled: flow.selectedMonth != null,
          onTap: null,
        ),
      ],
    );
  }
}

class _TrailChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback? onTap;

  const _TrailChip({
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final action = AppColors.action(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active
                ? action.withValues(alpha: 0.14)
                : AppColors.inputFill(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? action : AppColors.border(context),
            ),
          ),
          child: Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: enabled
                  ? AppColors.primaryText(context)
                  : AppColors.mutedText(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearGrid extends StatelessWidget {
  final BirthDatePickerFlow flow;
  final GlobalKey focusYearKey;
  final ValueChanged<int> onYear;

  const _YearGrid({
    required this.flow,
    required this.focusYearKey,
    required this.onYear,
  });

  @override
  Widget build(BuildContext context) {
    final years = flow.years;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: years.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.3,
      ),
      itemBuilder: (context, index) {
        final year = years[index];
        final selected = year == flow.selectedYear;
        return KeyedSubtree(
          key: year == flow.focusYear ? focusYearKey : null,
          child: _PickCell(
            label: '$year',
            selected: selected,
            enabled: flow.isYearEnabled(year),
            onTap: () => onYear(year),
          ),
        );
      },
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final BirthDatePickerFlow flow;
  final AppLocalizations localizations;
  final ValueChanged<int> onMonth;

  const _MonthGrid({
    required this.flow,
    required this.localizations,
    required this.onMonth,
  });

  @override
  Widget build(BuildContext context) {
    final names = localizations.birthDateMonthNames;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.1,
      ),
      itemBuilder: (context, index) {
        final month = index + 1;
        return _PickCell(
          label: names[index],
          selected: month == flow.selectedMonth,
          enabled: flow.isMonthEnabled(month),
          onTap: () => onMonth(month),
        );
      },
    );
  }
}

class _DayGrid extends StatelessWidget {
  final BirthDatePickerFlow flow;
  final AppLocalizations localizations;
  final ValueChanged<int> onDay;

  const _DayGrid({
    required this.flow,
    required this.localizations,
    required this.onDay,
  });

  @override
  Widget build(BuildContext context) {
    final year = flow.selectedYear!;
    final month = flow.selectedMonth!;
    final days = birthDateDaysInMonth(year, month);
    // DateTime.weekday: Monday = 1 ... Sunday = 7. Grid starts on Sunday.
    final leading = DateTime(year, month, 1).weekday % 7;
    final weekdays = localizations.birthDateWeekdayShortNames;
    return Column(
      children: [
        Row(
          children: [
            for (final name in weekdays)
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leading + days,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final day = index - leading + 1;
            return _PickCell(
              label: '$day',
              selected: day == flow.selectedDay,
              enabled: flow.isDayEnabled(day),
              onTap: () => onDay(day),
              compact: true,
            );
          },
        ),
      ],
    );
  }
}

class _PickCell extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final bool compact;

  const _PickCell({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final action = AppColors.action(context);
    final fill = selected ? action : AppColors.inputFill(context);
    final fg = !enabled
        ? AppColors.mutedText(context)
        : selected
        ? AppTheme.white
        : AppColors.primaryText(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
        child: Ink(
          decoration: BoxDecoration(
            color: enabled ? fill : AppColors.chipFill(context),
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
            border: Border.all(
              color: selected && enabled ? action : AppColors.border(context),
            ),
          ),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: compact ? 13 : 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
