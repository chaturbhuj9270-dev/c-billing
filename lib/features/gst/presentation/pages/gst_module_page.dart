import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../common_widgets/app_horizontal_chip_strip.dart';
import '../../../../common_widgets/app_top_bar.dart';
import '../../../../common_widgets/glass_bottom_sheet.dart';
import '../../../../common_widgets/range_calendar_sheet.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/live_refresh_mixin.dart';
import '../../../../core/services/live_sync_service.dart';
import '../../../../core/theme/app_depth.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/desktop_canvas.dart';
import '../../../../core/ui/glassy_toast.dart';
import '../../../../core/utils/money_paise.dart';
import '../../data/services/gst_data_loader.dart';
import '../../data/services/gst_export_service.dart';
import '../../data/services/gst_tally_data_loader.dart';
import '../../domain/gst_home_figures.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_tally_models.dart';
import '../gst_export_actions.dart';
import 'gst_fix_issues_page.dart';
import '../widgets/gst_desktop_home.dart';
import 'gst_tax_details_page.dart';
import 'package:c_billing/core/ui/app_motion.dart';

/// My GST home — shop-owner friendly summary with CA export & fix checklist.
/// Read-only aggregation via [LiveRefreshMixin]; no ledger writes.
class GstModulePage extends StatefulWidget {
  final bool isEmbedded;

  /// Test seam: replaces the two database loads.
  @visibleForTesting
  final Future<(GstSummaryReport, GstTallyReport)> Function(GstPeriod)?
  loadReports;

  const GstModulePage({super.key, this.isEmbedded = false, this.loadReports});

  @override
  State<GstModulePage> createState() => _GstModulePageState();
}

class _GstModulePageState extends State<GstModulePage>
    with LiveRefreshMixin<GstModulePage> {
  @override
  Set<String> get liveRefreshEntities => const {
    'bills',
    'purchases',
    'expenses',
    'salary_slips',
  };

  GstPeriod _period = GstPeriod.fromPreset(GstPeriodPreset.thisMonth);
  GstSummaryReport? _report;
  GstTallyReport? _tallyReport;
  bool _loading = true;
  bool _exporting = false;
  int _loadSeq = 0;

  static final _inWhole = NumberFormat('#,##,##0', 'en_IN');
  static final _inExact = NumberFormat('#,##,##0.00', 'en_IN');
  static final _dueFmt = DateFormat('d MMMM yyyy');

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Export is allowed only when loaded data matches the selected top filter.
  /// Prevents sharing a stale "this month" PDF after tapping Full year / 3 months.
  bool get _canExport {
    final report = _report;
    if (_loading || _exporting || report == null) return false;
    if (!report.period.sameCalendarRange(_period)) return false;
    final tally = _tallyReport;
    if (tally == null) return true;
    return _sameDay(tally.from, _period.start) &&
        _sameDay(tally.to, _period.end);
  }

  /// Period has no GST sales/purchases/expenses/salary — UI should not look
  /// like a failed generation of a full shop summary.
  bool get _periodHasActivity {
    final tally = _tallyReport;
    if (tally != null) return tally.hasActivity;
    final report = _report;
    if (report == null) return false;
    return report.hasGstActivity;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _exportWithNilGuard({
    required GstSummaryReport report,
    required bool openSheet,
  }) async {
    if (!_canExport) return;
    if (!_periodHasActivity) {
      final loc = AppLocalizations(LanguageService.instance.currentLanguage);
      final go = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(loc.gstExportNilTitle),
          content: Text(loc.gstExportNilBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(loc.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(loc.gstExportNilConfirm),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    if (openSheet) {
      await GstExportActions.showSheet(
        context: context,
        report: report,
        tallyReport: _tallyReport,
        onExportingChanged: (v) {
          if (mounted) setState(() => _exporting = v);
        },
      );
    } else {
      await GstExportActions.export(context, report, GstExportFormat.pdf, (v) {
        if (mounted) setState(() => _exporting = v);
      }, tallyReport: _tallyReport);
    }
  }

  static Future<(GstSummaryReport, GstTallyReport)> _loadReports(
    GstPeriod period,
  ) async {
    final results = await Future.wait<Object>([
      GstDataLoader.loadReport(period),
      GstTallyDataLoader.loadReport(period),
    ]);
    return (results[0] as GstSummaryReport, results[1] as GstTallyReport);
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    final period = _period;
    if (mounted) setState(() => _loading = true);
    try {
      final (report, tally) = await (widget.loadReports ?? _loadReports)(
        period,
      );
      // A newer period tap superseded this load.
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _report = report;
        _tallyReport = tally;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() => _loading = false);
      final loc = AppLocalizations(LanguageService.instance.currentLanguage);
      GlassyToast.show(context, '${loc.gstLoadFailed}: $e', isError: true);
    }
  }

  Future<void> _onRefresh() async {
    await LiveSyncService.instance.refreshNow(
      liveRefreshEntities,
      force: true,
    );
    await _load();
  }

  Future<void> _selectPreset(GstPeriodPreset preset) async {
    if (preset == GstPeriodPreset.custom) {
      final picked = await showAppRangeCalendar(
        context: context,
        firstDate: DateTime(2017, 7, 1),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: _period.start, end: _period.end),
      );
      if (picked == null || !mounted) return;
      setState(() {
        _period = GstPeriod.fromPreset(
          GstPeriodPreset.custom,
          customStart: picked.start,
          customEnd: picked.end,
        );
        // Drop stale month data immediately so share cannot export the old range.
        _report = null;
        _tallyReport = null;
        _loading = true;
      });
    } else {
      setState(() {
        _period = GstPeriod.fromPreset(preset);
        _report = null;
        _tallyReport = null;
        _loading = true;
      });
    }
    await _load();
  }

  String _rs(double v) {
    final rounded = (v * 100).round() / 100.0;
    final hasDecimals = (rounded - rounded.truncateToDouble()).abs() > 0.001;
    return '₹${hasDecimals ? _inExact.format(rounded) : _inWhole.format(rounded)}';
  }

  Future<void> _openFix(GstSummaryReport report) async {
    await showAppPage(
      context,
      GstFixIssuesPage(report: report, tallyReport: _tallyReport),
    );
    if (mounted) await _load();
  }

  Future<void> _openTaxDetails(
    GstSummaryReport report, {
    bool showWithoutGst = false,
  }) async {
    await showAppPage(
      context,
      GstTaxDetailsPage(
        report: report,
        tallyReport: _tallyReport,
        showWithoutGst: showWithoutGst,
        onExportingChanged: (v) {
          if (mounted) setState(() => _exporting = v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final report = _report;
    final figures = report == null
        ? null
        : GstHomeFigures.resolve(report, _tallyReport);

    if (widget.isEmbedded && DesktopCanvas.wide(context)) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: _desktopBody(report, figures, loc),
      );
    }

    // Period pills stay mounted while loading so Month / 3 months / Full year
    // remain tappable; export is gated by [_canExport] so a stale month report
    // cannot be shared after the top filter changes.
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: _periodBar(loc),
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: AppColors.actionBright(context),
                      ),
                    )
                  : report == null
                  ? Center(
                      child: Text(
                        loc.gstNoRecordsInPeriod,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.actionBright(context),
                      onRefresh: _onRefresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                        children: [
                          if (_tallyReport?.isComposition == true) ...[
                            _compositionBanner(loc),
                            const SizedBox(height: 12),
                          ],
                          if (!_periodHasActivity) ...[
                            _emptyPeriodCard(report, loc),
                            const SizedBox(height: 12),
                          ] else ...[
                            if (_tallyReport?.isComposition == true)
                              _compositionHero(_tallyReport!, loc)
                            else ...[
                              _heroCard(figures!, loc),
                              if (figures.nonGstSalesCount > 0) ...[
                                const SizedBox(height: 12),
                                _withoutGstNote(report, figures, loc),
                              ],
                              const SizedBox(height: 12),
                              _howWeGotThis(figures, loc),
                            ],
                            const SizedBox(height: 12),
                            _salesPurchaseCard(
                              _tallyReport == null
                                  ? figures!
                                  : GstHomeFigures.fromTally(_tallyReport!),
                              loc,
                            ),
                            const SizedBox(height: 12),
                            _fixCard(report, loc),
                            if (_tallyReport != null &&
                                !_tallyReport!.isComposition) ...[
                              const SizedBox(height: 12),
                              _tallyProfitCard(_tallyReport!, loc),
                            ],
                            const SizedBox(height: 12),
                          ],
                          _deadlineCard(report, loc),
                          const SizedBox(height: 16),
                          _footerActions(report, loc),
                          const SizedBox(height: 12),
                          Text(
                            loc.gstDisclaimer,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText(context),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );

    if (widget.isEmbedded) {
      return Scaffold(backgroundColor: Colors.transparent, body: body);
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: loc.gstModuleTitle,
            subtitle: _period.label,
            onBack: () => Navigator.maybePop(context),
            actions: [
              AppTopBar.action(
                icon: Icons.ios_share_rounded,
                isLoading: _exporting || _loading,
                onTap: !_canExport
                    ? null
                    : () =>
                          _exportWithNilGuard(report: report!, openSheet: true),
              ),
            ],
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  /// Web and desktop: full-width page under the shell's heading.
  Widget _desktopBody(
    GstSummaryReport? report,
    GstHomeFigures? figures,
    AppLocalizations loc,
  ) {
    final export = _canExport ? report : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 2, 24, 14),
          child: GstDesktopToolbar(
            period: _period,
            loc: loc,
            busy: _exporting || _loading,
            onPeriod: _selectPreset,
            onTaxDetails: _loading || report == null
                ? null
                : () => _openTaxDetails(report),
            onMoreFormats: export == null
                ? null
                : () => _exportWithNilGuard(report: export, openSheet: true),
            onExport: export == null
                ? null
                : () => _exportWithNilGuard(report: export, openSheet: false),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(
                  child: CircularProgressIndicator(
                    color: AppColors.actionBright(context),
                  ),
                )
              : report == null
              ? Center(
                  child: Text(
                    loc.gstNoRecordsInPeriod,
                    style: TextStyle(color: AppColors.secondaryText(context)),
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.actionBright(context),
                  onRefresh: _onRefresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                    children: [
                      GstDesktopHome(
                        report: report,
                        tally: _tallyReport,
                        figures: figures!,
                        salesFigures: _tallyReport == null
                            ? figures
                            : GstHomeFigures.fromTally(_tallyReport!),
                        hasActivity: _periodHasActivity,
                        explanation: _explain(figures, loc),
                        loc: loc,
                        money: _rs,
                        onFix: () => _openFix(report),
                        onBillsWithoutGst: () =>
                            _openTaxDetails(report, showWithoutGst: true),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _periodBar(AppLocalizations loc) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: AppHorizontalChipStrip(
        framed: false,
        child: Row(
          children: [
            _periodPill(GstPeriodPreset.thisMonth, loc.gstThisMonth),
            _periodPill(GstPeriodPreset.lastMonth, loc.gstLastMonth),
            _periodPill(GstPeriodPreset.thisQuarter, loc.gstThisQuarter),
            _periodPill(GstPeriodPreset.thisFy, loc.gstThisFy),
            _periodPill(GstPeriodPreset.custom, loc.gstCustom),
          ],
        ),
      ),
    );
  }

  Widget _periodPill(GstPeriodPreset preset, String label) {
    final active = _period.preset == preset;
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: GestureDetector(
        onTap: () => _selectPreset(preset),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.action(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: active ? AppTheme.white : AppColors.secondaryText(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyPeriodCard(GstSummaryReport report, AppLocalizations loc) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 36,
            color: AppColors.secondaryText(context),
          ),
          const SizedBox(height: 10),
          Text(
            loc.gstNoRecordsInPeriod,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            loc.gstEmptyPeriodHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: AppColors.secondaryText(context),
            ),
          ),
          if (report.hasNonGstOnlySales) ...[
            const SizedBox(height: 10),
            Text(
              loc.gstNonGstOnlyHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: AppColors.actionBright(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _compositionBanner(AppLocalizations loc) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Text(
        _tallyReport?.compositionNote ?? loc.gstCompositionNote,
        style: TextStyle(
          fontSize: 13,
          height: 1.35,
          color: AppColors.primaryText(context),
        ),
      ),
    );
  }

  Widget _tallyProfitCard(GstTallyReport tally, AppLocalizations loc) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc.gstProfitTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _profitTile(
                  loc.gstPurchaseCost,
                  formatInrFromPaise(tally.purchaseCostPaise),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _profitTile(
                  loc.gstExpenseCost,
                  formatInrFromPaise(tally.expenseCostPaise),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _profitTile(
                  loc.gstSalaryCost,
                  formatInrFromPaise(tally.salaryCostToShopPaise),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _profitTile(
                  loc.gstNetProfit,
                  formatInrFromPaise(tally.netProfitPaise),
                  valueColor: tally.netProfitPaise < 0
                      ? AppTheme.error
                      : AppColors.primaryText(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profitTile(String label, String value, {Color? valueColor}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.softFill(context, 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: valueColor ?? AppColors.primaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _explain(GstHomeFigures figures, AppLocalizations loc) {
    // Without GST bills "nothing to pay" is not a safe promise.
    if (figures.nonGstSalesCount > 0 && figures.gstSalesCount == 0) {
      return loc.gstExplainNoGstBills;
    }
    final collected = _rs(figures.gstCollected);
    if (figures.hasCashPayable) {
      return loc.gstExplainPayCash
          .replaceAll('{collected}', collected)
          .replaceAll('{used}', _rs(figures.itcUsed))
          .replaceAll('{pay}', _rs(figures.cashPayable));
    }
    return (figures.carryForward > 0.005
            ? loc.gstExplainOweNothing
            : loc.gstExplainCovered)
        .replaceAll('{paid}', _rs(figures.itcAvailable))
        .replaceAll('{collected}', collected);
  }

  Widget _heroCard(GstHomeFigures figures, AppLocalizations loc) {
    final hasPayable = figures.hasCashPayable;
    final pay = hasPayable ? figures.cashPayable : 0.0;
    final credit = figures.carryForward;
    final explain = _explain(figures, loc);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.headerGradient(context),
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow(context),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  loc.gstNetPayable.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.7,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              if (!hasPayable && figures.nonGstSalesCount == 0)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      loc.gstNothingToPay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _rs(pay),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: AppTheme.white,
                letterSpacing: -0.6,
              ),
            ),
          ),
          if (hasPayable) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                _heroSplit('CGST', figures.cgstPayable),
                const SizedBox(width: 8),
                _heroSplit('SGST', figures.sgstPayable),
                const SizedBox(width: 8),
                _heroSplit('IGST', figures.igstPayable),
              ],
            ),
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 6),
          Text(
            explain,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppTheme.white.withValues(alpha: 0.88),
            ),
          ),
          if (credit > 0.005) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.greenAccent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.greenAccent.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${loc.gstItcCredit} ${_rs(credit)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.greenAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loc.gstItcCarryForwardHint,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.white.withValues(alpha: 0.75),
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

  Widget _heroSplit(String label, double value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.white.withValues(alpha: 0.8),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _rs(value),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// Composition dealers pay a flat rate on turnover, not GST minus credit.
  Widget _compositionHero(GstTallyReport tally, AppLocalizations loc) {
    final half = (tally.totalSalesPaise / 200).round() / 100;
    return _card([
      Text(
        loc.gstTotalSales,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.secondaryText(context),
        ),
      ),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _rs(tally.totalSalesPaise / 100),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryText(context),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        loc.gstCompositionTax
            .replaceAll('{tax}', _rs(half * 2))
            .replaceAll('{half}', _rs(half)),
        style: TextStyle(
          fontSize: 12.5,
          height: 1.4,
          color: AppColors.secondaryText(context),
        ),
      ),
    ]);
  }

  Widget _withoutGstNote(
    GstSummaryReport report,
    GstHomeFigures figures,
    AppLocalizations loc,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          AppTheme.amber700.withValues(alpha: 0.1),
          AppColors.card(context),
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.amber700.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_rounded, size: 19, color: AppTheme.amber700),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc.gstNoGstNoteTitle
                      .replaceAll('{count}', '${figures.nonGstSalesCount}')
                      .replaceAll('{amount}', _rs(figures.nonGstSalesValue)),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  loc.gstNoGstNoteBody,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.secondaryText(context),
                  ),
                ),
                TextButton(
                  key: const ValueKey('gst_see_bills_without_gst'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: AppColors.actionBright(context),
                  ),
                  onPressed: () =>
                      _openTaxDetails(report, showWithoutGst: true),
                  child: Text(
                    loc.gstSeeTheseBills,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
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

  Widget _fixCard(GstSummaryReport report, AppLocalizations loc) {
    final issues = report.auditIssues;
    final must = issues
        .where((i) => i.severity == GstAuditSeverity.error)
        .length;
    final should = issues
        .where((i) => i.severity == GstAuditSeverity.warning)
        .length;
    final protect = issues
        .where((i) => i.severity == GstAuditSeverity.info)
        .length;
    final green = AppColors.isDark(context)
        ? AppTheme.darkActionBright
        : AppTheme.green700;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            issues.isEmpty
                ? loc.gstAllChecksPassed
                : '${issues.length} ${loc.gstAuditChecks}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          if (issues.isEmpty)
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    loc.gstChecksReadyHint,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ),
              ],
            )
          else ...[
            if (must > 0)
              _fixBullet(
                loc.gstMustFix,
                issues
                    .where((i) => i.severity == GstAuditSeverity.error)
                    .map((i) => i.title)
                    .join(' • '),
                AppTheme.error,
              ),
            if (should > 0)
              _fixBullet(
                loc.gstShouldFix,
                issues
                    .where((i) => i.severity == GstAuditSeverity.warning)
                    .map((i) => i.title)
                    .join(' • '),
                AppTheme.amber700,
              ),
            if (protect > 0)
              _fixBullet(
                loc.gstProtectsItc,
                issues
                    .where((i) => i.severity == GstAuditSeverity.info)
                    .map((i) => i.title)
                    .join(' • '),
                AppColors.isDark(context) ? AppTheme.blue300 : AppTheme.blue700,
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _openFix(report),
                child: Text(
                  loc.gstFixTheseNow,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fixBullet(String label, String detail, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 5),
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppColors.primaryText(context),
                ),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                  TextSpan(text: detail),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border(context)),
      boxShadow: AppDepth.card(context),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  Widget _cardTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: AppColors.primaryText(context),
      ),
    ),
  );

  Widget _line(
    String label,
    String value, {
    String? sign,
    String? caption,
    bool strong = false,
    Color? color,
  }) {
    final primary = AppColors.primaryText(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (sign != null)
            Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(right: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.softFill(context, 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                sign,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: color ?? primary,
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                    color: strong ? primary : AppColors.secondaryText(context),
                  ),
                ),
                if (caption != null)
                  Text(
                    caption,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedText(context),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 15.5 : 13.5,
              fontWeight: FontWeight.w800,
              color: color ?? primary,
            ),
          ),
        ],
      ),
    );
  }

  /// Collected - credit used = to pay, so the owner can check it by eye.
  Widget _howWeGotThis(GstHomeFigures figures, AppLocalizations loc) {
    final divider = Divider(height: 14, color: AppColors.border(context));
    return _card([
      _cardTitle(loc.gstHowWeGotThis),
      _line(
        loc.gstCollectedFromCustomers,
        _rs(figures.gstCollected),
        sign: '+',
      ),
      _line(loc.gstCreditUsed, _rs(figures.itcUsed), sign: '−'),
      divider,
      _line(
        loc.gstNetPayable,
        _rs(figures.hasCashPayable ? figures.cashPayable : 0),
        sign: '=',
        strong: true,
        color: AppColors.actionBright(context),
      ),
      if (figures.carryForward > 0.005)
        _line(loc.gstItcCredit, _rs(figures.carryForward)),
    ]);
  }

  Widget _salesPurchaseCard(GstHomeFigures figures, AppLocalizations loc) {
    String bills(int n) => '$n ${loc.gstBillsWord}';
    return _card([
      _cardTitle(loc.gstSalesAndPurchases),
      if (figures.nonGstSalesCount > 0) ...[
        _line(
          '${loc.gstSales} - ${loc.gstWithGst}',
          _rs(figures.gstSalesValue),
          caption: bills(figures.gstSalesCount),
        ),
        _line(
          '${loc.gstSales} - ${loc.gstWithoutGst}',
          _rs(figures.nonGstSalesValue),
          caption: bills(figures.nonGstSalesCount),
        ),
      ],
      _line(
        loc.gstTotalSales,
        _rs(figures.salesValue),
        caption: bills(figures.salesCount),
        strong: true,
      ),
      Divider(height: 14, color: AppColors.border(context)),
      _line(
        loc.gstPurchases,
        _rs(figures.purchasesValue),
        caption: bills(figures.purchasesCount),
        strong: true,
      ),
    ]);
  }

  Widget _deadlineCard(GstSummaryReport report, AppLocalizations loc) {
    final period = report.period;
    final composition = _tallyReport?.isComposition == true;
    return _card([
      if (composition)
        _deadlineRow(loc.gstFileCmp08By, period.cmp08DueDate, loc)
      else ...[
        _deadlineRow(loc.gstFileSalesBy, period.gstr1DueDate, loc),
        Divider(height: 20, color: AppColors.border(context)),
        _deadlineRow(loc.gstFilingDue, period.gstr3bDueDate, loc),
      ],
    ]);
  }

  Widget _deadlineRow(String label, DateTime due, AppLocalizations loc) {
    final days = GstPeriod.daysUntil(due);
    final urgent = days < 7;
    final daysLabel = days < 0
        ? '${loc.gstOverdueBy} ${-days} ${loc.gstDaysWord}'
        : days == 0
        ? loc.gstDueToday
        : '$days ${loc.gstDaysLeft}';
    return Row(
      children: [
        Icon(
          Icons.event_rounded,
          color: urgent ? AppTheme.error : AppColors.actionBright(context),
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '$label ${_dueFmt.format(due)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppColors.primaryText(context),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          daysLabel,
          style: TextStyle(
            fontSize: 11.5,
            color: urgent ? AppTheme.error : AppColors.secondaryText(context),
            fontWeight: urgent ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _footerActions(GstSummaryReport report, AppLocalizations loc) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.actionBright(context),
              side: BorderSide(color: AppColors.border(context)),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => _openTaxDetails(report),
            child: Text(
              loc.gstSeeTaxDetails,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.action(context),
              foregroundColor: AppTheme.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: !_canExport
                ? null
                : () => _exportWithNilGuard(report: report, openSheet: false),
            icon: (_exporting || _loading)
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.white,
                    ),
                  )
                : const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(
              loc.gstExportReport,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: !_canExport
              ? null
              : () => _exportWithNilGuard(report: report, openSheet: true),
          child: Text(
            loc.gstMoreFormats,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
      ],
    );
  }
}
