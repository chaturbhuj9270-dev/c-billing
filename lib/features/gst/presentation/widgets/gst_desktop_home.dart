import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money_paise.dart';
import '../../domain/gst_home_figures.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_tally_models.dart';

/// Top bar of My GST on web and desktop: period on the left, actions on the
/// right. Stays in place while the page below loads or scrolls.
class GstDesktopToolbar extends StatelessWidget {
  final GstPeriod period;
  final AppLocalizations loc;
  final bool busy;
  final ValueChanged<GstPeriodPreset> onPeriod;
  final VoidCallback? onTaxDetails;
  final VoidCallback? onMoreFormats;
  final VoidCallback? onExport;

  const GstDesktopToolbar({
    super.key,
    required this.period,
    required this.loc,
    required this.busy,
    required this.onPeriod,
    required this.onTaxDetails,
    required this.onMoreFormats,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final presets = [
      (GstPeriodPreset.thisMonth, loc.gstThisMonth),
      (GstPeriodPreset.lastMonth, loc.gstLastMonth),
      (GstPeriodPreset.thisQuarter, loc.gstThisQuarter),
      (GstPeriodPreset.thisFy, loc.gstThisFy),
      (GstPeriodPreset.custom, loc.gstCustom),
    ];
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const padding = EdgeInsets.symmetric(horizontal: 16);
    const height = Size(0, 44);
    final outlined = OutlinedButton.styleFrom(
      foregroundColor: AppColors.primaryText(context),
      backgroundColor: AppColors.card(context),
      side: BorderSide(color: AppColors.border(context)),
      padding: padding,
      minimumSize: height,
      shape: shape,
    );
    const label = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 10,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.card(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border(context)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (preset, text) in presets)
                    _periodButton(context, preset, text),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: AppColors.secondaryText(context),
                ),
                const SizedBox(width: 6),
                Text(
                  period.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            Tooltip(
              message: loc.gstSeeTaxDetails,
              child: OutlinedButton.icon(
                key: const ValueKey('gst_desktop_tax_details'),
                style: outlined,
                onPressed: onTaxDetails,
                icon: const Icon(Icons.table_rows_outlined, size: 17),
                label: Text(loc.gstTaxDetailsTitle, style: label),
              ),
            ),
            Tooltip(
              message: loc.gstMoreFormats,
              child: OutlinedButton(
                key: const ValueKey('gst_desktop_more_formats'),
                style: outlined.copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                  minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
                ),
                onPressed: onMoreFormats,
                child: Icon(
                  Icons.file_download_outlined,
                  size: 19,
                  semanticLabel: loc.gstMoreFormats,
                ),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('gst_desktop_export'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.action(context),
                foregroundColor: AppTheme.white,
                padding: padding,
                minimumSize: height,
                shape: shape,
              ),
              onPressed: onExport,
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.white,
                      ),
                    )
                  : const Icon(Icons.ios_share_rounded, size: 17),
              label: Text(loc.gstExportReport, style: label),
            ),
          ],
        ),
      ],
    );
  }

  Widget _periodButton(
    BuildContext context,
    GstPeriodPreset preset,
    String text,
  ) {
    final active = period.preset == preset;
    return Material(
      color: active ? AppColors.action(context) : AppTheme.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => onPeriod(preset),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: active ? AppTheme.white : AppColors.secondaryText(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// My GST on web and desktop. Display only: every figure is handed in by the
/// page, which works it out in the same way for the phone layout.
class GstDesktopHome extends StatelessWidget {
  final GstSummaryReport report;
  final GstTallyReport? tally;

  /// Tax to pay, credit and how it was worked out.
  final GstHomeFigures figures;

  /// Sales and purchases totals.
  final GstHomeFigures salesFigures;
  final bool hasActivity;
  final String explanation;
  final AppLocalizations loc;
  final String Function(double) money;
  final VoidCallback onFix;
  final VoidCallback onBillsWithoutGst;

  const GstDesktopHome({
    super.key,
    required this.report,
    required this.tally,
    required this.figures,
    required this.salesFigures,
    required this.hasActivity,
    required this.explanation,
    required this.loc,
    required this.money,
    required this.onFix,
    required this.onBillsWithoutGst,
  });

  static const _gap = 16.0;

  bool get _composition => tally?.isComposition == true;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final sideColumn = box.maxWidth >= 1000;
        final main = _stack([
          if (_composition) _compositionBanner(context),
          if (!hasActivity)
            _empty(context)
          else ...[
            if (!_composition && figures.nonGstSalesCount > 0)
              _withoutGst(context),
            if (_composition)
              _compositionHero(context)
            else
              _pair(_hero(context), _working(context)),
            if (tally != null && !_composition)
              _pair(_sales(context), _profit(context))
            else
              _sales(context),
          ],
        ]);
        final side = [_dueDates(context), if (hasActivity) _fixes(context)];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sideColumn)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: main),
                  const SizedBox(width: _gap),
                  SizedBox(width: 340, child: _stack(side)),
                ],
              )
            else ...[
              main,
              const SizedBox(height: _gap),
              if (side.length == 2)
                _pair(side.first, side.last)
              else
                side.single,
            ],
            const SizedBox(height: 20),
            Text(
              loc.gstDisclaimer,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _stack(List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, card) in cards.indexed) ...[
        if (i > 0) const SizedBox(height: _gap),
        card,
      ],
    ],
  );

  /// Two cards of the same height next to each other. The page is never
  /// narrower than about 700 here (see DesktopCanvas.wide).
  Widget _pair(Widget a, Widget b) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: a),
        const SizedBox(width: _gap),
        Expanded(child: b),
      ],
    ),
  );

  Widget _card(BuildContext context, List<Widget> children) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border(context)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText(context),
      ),
    ),
  );

  Widget _amount(BuildContext context, String text, {Color? color}) => Text(
    text,
    textAlign: TextAlign.end,
    style: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color ?? AppColors.primaryText(context),
    ),
  );

  Widget _hero(BuildContext context) {
    final soft = AppTheme.white.withValues(alpha: 0.78);
    final credit = figures.carryForward;
    final heads = [
      ('CGST', figures.cgstPayable),
      ('SGST', figures.sgstPayable),
      ('IGST', figures.igstPayable),
    ];
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.totalCard(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.isDark(context)
              ? AppColors.border(context)
              : AppTheme.transparent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc.gstNetPayable,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: soft,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(figures.hasCashPayable ? figures.cashPayable : 0),
              style: const TextStyle(
                fontSize: 42,
                height: 1.2,
                letterSpacing: -1,
                fontWeight: FontWeight.w700,
                color: AppTheme.white,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            explanation,
            style: TextStyle(fontSize: 13.5, height: 1.45, color: soft),
          ),
          const Spacer(),
          const SizedBox(height: 16),
          if (figures.hasCashPayable)
            Row(
              children: [
                for (final (i, (name, value)) in heads.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _heroBox(name, money(value), soft)),
                ],
              ],
            ),
          if (figures.hasCashPayable && credit > 0.005)
            const SizedBox(height: 8),
          if (credit > 0.005)
            _heroBox(
              '${loc.gstItcCredit} · ${loc.gstItcCarryForwardHint}',
              money(credit),
              soft,
            ),
        ],
      ),
    );
  }

  Widget _heroBox(String label, String value, Color soft) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: AppTheme.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: soft,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.white,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _working(BuildContext context) {
    Widget step(
      IconData sign,
      String label,
      String value, {
      bool result = false,
    }) {
      final color = result
          ? AppColors.actionBright(context)
          : AppColors.primaryText(context);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.softFill(context, 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(sign, size: 17, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: result ? FontWeight.w700 : FontWeight.w500,
                  color: result
                      ? AppColors.primaryText(context)
                      : AppColors.secondaryText(context),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _amount(context, value, color: color),
          ],
        ),
      );
    }

    return _card(context, [
      _title(context, loc.gstHowWeGotThis),
      step(
        Icons.add_rounded,
        loc.gstCollectedFromCustomers,
        money(figures.gstCollected),
      ),
      step(Icons.remove_rounded, loc.gstCreditUsed, money(figures.itcUsed)),
      Divider(height: 17, color: AppColors.border(context)),
      step(
        Icons.drag_handle_rounded,
        loc.gstNetPayable,
        money(figures.hasCashPayable ? figures.cashPayable : 0),
        result: true,
      ),
      if (figures.carryForward > 0.005)
        step(
          Icons.arrow_forward_rounded,
          loc.gstItcCredit,
          money(figures.carryForward),
        ),
    ]);
  }

  Widget _sales(BuildContext context) {
    final f = salesFigures;
    Widget row(
      String label,
      String count,
      Widget amount, {
      bool header = false,
      bool strong = false,
    }) {
      final style = TextStyle(
        fontSize: header ? 12.5 : 14,
        fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
        color: strong
            ? AppColors.primaryText(context)
            : AppColors.secondaryText(context),
      );
      return Padding(
        padding: EdgeInsets.symmetric(vertical: header ? 4 : 9),
        child: Row(
          children: [
            Expanded(flex: 5, child: Text(label, style: style)),
            Expanded(
              flex: 2,
              child: Text(count, textAlign: TextAlign.end, style: style),
            ),
            Expanded(flex: 4, child: amount),
          ],
        ),
      );
    }

    final line = Divider(height: 9, color: AppColors.border(context));
    return _card(context, [
      _title(context, loc.gstSalesAndPurchases),
      row(
        loc.gstColType,
        loc.bills,
        Text(
          loc.amount,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: AppColors.secondaryText(context),
          ),
        ),
        header: true,
      ),
      line,
      if (f.nonGstSalesCount > 0) ...[
        row(
          '${loc.gstSales} - ${loc.gstWithGst}',
          '${f.gstSalesCount}',
          _amount(context, money(f.gstSalesValue)),
        ),
        row(
          '${loc.gstSales} - ${loc.gstWithoutGst}',
          '${f.nonGstSalesCount}',
          _amount(context, money(f.nonGstSalesValue)),
        ),
      ],
      row(
        loc.gstTotalSales,
        '${f.salesCount}',
        _amount(context, money(f.salesValue)),
        strong: true,
      ),
      line,
      row(
        loc.gstPurchases,
        '${f.purchasesCount}',
        _amount(context, money(f.purchasesValue)),
        strong: true,
      ),
    ]);
  }

  Widget _profit(BuildContext context) {
    final t = tally!;
    Widget tile(String label, int paise, {bool result = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.softFill(context, result ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatInrFromPaise(paise),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: result && paise < 0
                      ? AppTheme.error
                      : AppColors.primaryText(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Widget tiles(Widget a, Widget b) => Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [a, const SizedBox(width: 10), b],
      ),
    );
    return _card(context, [
      _title(context, loc.gstProfitTitle),
      tiles(
        tile(loc.gstPurchaseCost, t.purchaseCostPaise),
        tile(loc.gstExpenseCost, t.expenseCostPaise),
      ),
      const SizedBox(height: 10),
      tiles(
        tile(loc.gstSalaryCost, t.salaryCostToShopPaise),
        tile(loc.gstNetProfit, t.netProfitPaise, result: true),
      ),
    ]);
  }

  Widget _withoutGst(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    decoration: BoxDecoration(
      color: Color.alphaBlend(
        AppTheme.amber700.withValues(alpha: 0.1),
        AppColors.card(context),
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.amber700.withValues(alpha: 0.45)),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_rounded, size: 22, color: AppTheme.amber700),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.gstNoGstNoteTitle
                    .replaceAll('{count}', '${figures.nonGstSalesCount}')
                    .replaceAll('{amount}', money(figures.nonGstSalesValue)),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                loc.gstNoGstNoteBody,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        OutlinedButton(
          key: const ValueKey('gst_see_bills_without_gst'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryText(context),
            backgroundColor: AppColors.card(context),
            side: BorderSide(color: AppColors.border(context)),
            minimumSize: const Size(0, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: onBillsWithoutGst,
          child: Text(
            loc.gstSeeTheseBills,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _dueDates(BuildContext context) {
    final p = report.period;
    return _card(context, [
      _title(context, loc.gstDueDatesTitle),
      if (_composition)
        _dueDate(context, loc.gstFileCmp08By, p.cmp08DueDate)
      else ...[
        _dueDate(context, loc.gstFileSalesBy, p.gstr1DueDate),
        const SizedBox(height: 14),
        _dueDate(context, loc.gstFilingDue, p.gstr3bDueDate),
      ],
    ]);
  }

  Widget _dueDate(BuildContext context, String label, DateTime due) {
    final days = GstPeriod.daysUntil(due);
    final urgent = days < 7;
    final color = urgent ? AppTheme.error : AppColors.actionBright(context);
    return Row(
      children: [
        Container(
          width: 46,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                '${due.day}',
                style: TextStyle(
                  fontSize: 17,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              Text(
                DateFormat('MMM').format(due),
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label ${DateFormat('d MMMM yyyy').format(due)}',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
              Text(
                days < 0
                    ? '${loc.gstOverdueBy} ${-days} ${loc.gstDaysWord}'
                    : days == 0
                    ? loc.gstDueToday
                    : '$days ${loc.gstDaysLeft}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: urgent ? FontWeight.w700 : FontWeight.w500,
                  color: urgent
                      ? AppTheme.error
                      : AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fixes(BuildContext context) {
    final issues = report.auditIssues;
    final dark = AppColors.isDark(context);
    if (issues.isEmpty) {
      return _card(context, [
        _title(context, loc.gstAllChecksPassed),
        Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: dark ? AppTheme.darkActionBright : AppTheme.green700,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                loc.gstChecksReadyHint,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ],
        ),
      ]);
    }
    final groups = [
      (
        GstAuditSeverity.error,
        loc.gstMustFix,
        AppTheme.error,
        Icons.error_rounded,
      ),
      (
        GstAuditSeverity.warning,
        loc.gstShouldFix,
        AppTheme.amber700,
        Icons.warning_rounded,
      ),
      (
        GstAuditSeverity.info,
        loc.gstProtectsItc,
        dark ? AppTheme.blue300 : AppTheme.blue700,
        Icons.shield_rounded,
      ),
    ];
    return _card(context, [
      _title(context, '${issues.length} ${loc.gstAuditChecks}'),
      for (final (severity, label, color, icon) in groups)
        for (final issue in issues.where((i) => i.severity == severity))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        issue.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      const SizedBox(height: 4),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.action(context),
          foregroundColor: AppTheme.white,
          minimumSize: const Size(0, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: onFix,
        child: Text(
          loc.gstFixTheseNow,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
    ]);
  }

  Widget _compositionBanner(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.accentSoft(context, 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border(context)),
    ),
    child: Text(
      tally?.compositionNote ?? loc.gstCompositionNote,
      style: TextStyle(
        fontSize: 13.5,
        height: 1.4,
        color: AppColors.primaryText(context),
      ),
    ),
  );

  /// Composition dealers pay a flat rate on turnover, not GST minus credit.
  Widget _compositionHero(BuildContext context) {
    final sales = tally!.totalSalesPaise;
    final half = (sales / 200).round() / 100;
    return _card(context, [
      Text(
        loc.gstTotalSales,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.secondaryText(context),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        money(sales / 100),
        style: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: AppColors.primaryText(context),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        loc.gstCompositionTax
            .replaceAll('{tax}', money(half * 2))
            .replaceAll('{half}', money(half)),
        style: TextStyle(
          fontSize: 13.5,
          height: 1.4,
          color: AppColors.secondaryText(context),
        ),
      ),
    ]);
  }

  Widget _empty(BuildContext context) => _card(context, [
    const SizedBox(height: 28),
    Icon(
      Icons.receipt_long_outlined,
      size: 44,
      color: AppColors.mutedText(context),
    ),
    const SizedBox(height: 12),
    Text(
      loc.gstNoRecordsInPeriod,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryText(context),
      ),
    ),
    const SizedBox(height: 6),
    Text(
      loc.gstEmptyPeriodHint,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 13.5,
        height: 1.4,
        color: AppColors.secondaryText(context),
      ),
    ),
    if (report.hasNonGstOnlySales) ...[
      const SizedBox(height: 10),
      Text(
        loc.gstNonGstOnlyHint,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          height: 1.4,
          color: AppColors.actionBright(context),
        ),
      ),
    ],
    const SizedBox(height: 28),
  ]);
}
