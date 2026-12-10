import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../common_widgets/app_top_bar.dart';
import '../../../../common_widgets/file_preview_page.dart';
import '../../../../common_widgets/web_pdf_view.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/live_refresh_mixin.dart';
import '../../../../core/services/live_sync_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/glassy_toast.dart';
import '../../data/services/gst_data_loader.dart';
import '../../data/services/gst_export_service.dart';
import '../../domain/gst_models.dart';

class GstModulePage extends StatefulWidget {
  final bool isEmbedded;

  const GstModulePage({super.key, this.isEmbedded = false});

  @override
  State<GstModulePage> createState() => _GstModulePageState();
}

class _GstModulePageState extends State<GstModulePage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<GstModulePage> {
  @override
  Set<String> get liveRefreshEntities => const {'bills', 'purchases'};

  late final TabController _tabController;
  GstPeriod _period = GstPeriod.fromPreset(GstPeriodPreset.thisMonth);
  GstSummaryReport? _report;
  bool _loading = true;
  bool _exporting = false;
  int _salesSubFilter = 0; // 0 = B2B, 1 = B2CS, 2 = Returns

  final _dateFmt = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final report = await GstDataLoader.loadReport(_period);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      GlassyToast.show(context, 'Failed to load GST summary: $e');
    }
  }

  Future<void> _onRefresh() async {
    await LiveSyncService.instance.refreshNow(liveRefreshEntities);
    await _load();
  }

  Future<void> _selectPreset(GstPeriodPreset preset) async {
    if (preset == GstPeriodPreset.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2017, 7, 1),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: _period.start, end: _period.end),
      );
      if (picked == null) return;
      _period = GstPeriod.fromPreset(
        GstPeriodPreset.custom,
        customStart: picked.start,
        customEnd: picked.end,
      );
    } else {
      _period = GstPeriod.fromPreset(preset);
    }
    await _load();
  }

  Future<void> _handleExport(GstExportFormat format) async {
    final report = _report;
    if (report == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final fileName = GstExportService.suggestedFileName(report, format);

      if (format == GstExportFormat.pdf) {
        final bytes = await GstExportService.buildPdf(report);
        if (!mounted) return;
        File? file;
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
        }
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FilePreviewPage(
              file: file,
              bytes: bytes,
              fileName: fileName,
              fileType: FilePreviewType.pdf,
              subtitle: report.period.label,
            ),
          ),
        );
      } else if (format == GstExportFormat.excelCsv ||
          format == GstExportFormat.tallyCsv) {
        final csv = format == GstExportFormat.excelCsv
            ? GstExportService.buildCaSummaryCsv(report)
            : GstExportService.buildTallyCsv(report);
        final bytes = Uint8List.fromList(utf8.encode(csv));
        File? file;
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
        }
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FilePreviewPage(
              file: file,
              bytes: bytes,
              fileName: fileName,
              fileType: FilePreviewType.csv,
              subtitle: report.period.label,
            ),
          ),
        );
      } else {
        // TallyPrime XML or GSTR-1 JSON
        final content = format == GstExportFormat.tallyXml
            ? GstExportService.buildTallyXml(report)
            : GstExportService.buildGstr1Json(report);
        final bytes = Uint8List.fromList(utf8.encode(content));
        if (kIsWeb) {
          final mime = format == GstExportFormat.tallyXml
              ? 'application/xml'
              : 'application/json';
          downloadWebBytes(bytes, fileName, mime);
          if (mounted) {
            GlassyToast.show(context, 'Downloaded $fileName');
          }
        } else {
          final dir = await getTemporaryDirectory();
          final file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
          await Share.shareXFiles(
            [XFile(file.path)],
            subject: fileName,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        GlassyToast.show(context, 'Export failed: $e');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showExportSheet(AppLocalizations loc) {
    final isDark = AppColors.isDark(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.border(ctx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                loc.gstExportReport,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText(ctx),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_period.label}  •  FP ${_period.fp}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.secondaryText(ctx),
                ),
              ),
              const SizedBox(height: 12),
              _exportTile(
                ctx,
                icon: Icons.picture_as_pdf_rounded,
                color: isDark ? AppTheme.toneRose : Colors.red.shade600,
                title: 'CA Monthly Report (PDF)',
                subtitle: 'Executive summary, tax breakdown & registers for CA / WhatsApp',
                format: GstExportFormat.pdf,
              ),
              _exportTile(
                ctx,
                icon: Icons.table_chart_rounded,
                color: isDark ? AppTheme.darkActionBright : AppTheme.greenPrimary,
                title: 'CA Workbook (Excel CSV)',
                subtitle: 'Multi-section GSTR-3B, B2B, B2CS, HSN & Purchase ITC sheet',
                format: GstExportFormat.excelCsv,
              ),
              _exportTile(
                ctx,
                icon: Icons.code_rounded,
                color: isDark ? AppTheme.toneBlue : Colors.indigo.shade600,
                title: 'TallyPrime XML (.xml)',
                subtitle: 'Gateway of Tally → Import → Vouchers (Sales & Purchase)',
                format: GstExportFormat.tallyXml,
              ),
              _exportTile(
                ctx,
                icon: Icons.grid_on_rounded,
                color: isDark ? AppTheme.toneCyan : Colors.teal.shade700,
                title: 'TallyPrime 4.0 Excel (.csv)',
                subtitle: 'Flat voucher sheet for Tally Excel import / Suvit',
                format: GstExportFormat.tallyCsv,
              ),
              _exportTile(
                ctx,
                icon: Icons.data_object_rounded,
                color: isDark ? AppTheme.toneAmber : Colors.deepOrange.shade600,
                title: 'GSTR-1 Portal JSON (.json)',
                subtitle: 'Official GST Portal Offline Tool JSON schema',
                format: GstExportFormat.gstr1Json,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exportTile(
    BuildContext sheetCtx, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required GstExportFormat format,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: AppColors.primaryText(sheetCtx),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.secondaryText(sheetCtx),
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: AppColors.mutedText(sheetCtx),
      ),
      onTap: () {
        Navigator.of(sheetCtx).pop();
        _handleExport(format);
      },
    );
  }

  static final NumberFormat _inWhole = NumberFormat('#,##,##0', 'en_IN');
  static final NumberFormat _inExact = NumberFormat('#,##,##0.00', 'en_IN');

  String _rs(double v) {
    final rounded = (v * 100).round() / 100.0;
    final hasDecimals = (rounded - rounded.truncateToDouble()).abs() > 0.001;
    return '₹${hasDecimals ? _inExact.format(rounded) : _inWhole.format(rounded)}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final report = _report;
    final isDark = AppColors.isDark(context);
    final accent = isDark ? AppTheme.darkActionBright : AppTheme.primary;

    final body = Column(
      children: [
        // Period preset chips
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            children: [
              _periodChip(GstPeriodPreset.thisMonth, loc.gstThisMonth),
              _periodChip(GstPeriodPreset.lastMonth, loc.gstLastMonth),
              _periodChip(GstPeriodPreset.thisQuarter, loc.gstThisQuarter),
              _periodChip(GstPeriodPreset.thisFy, loc.gstThisFy),
              _periodChip(GstPeriodPreset.custom, 'Custom'),
            ],
          ),
        ),

        // 4 clean tabs
        TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: accent,
          unselectedLabelColor: AppColors.secondaryText(context),
          indicatorColor: accent,
          dividerColor: AppColors.border(context),
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5),
          tabs: [
            Tab(text: loc.gstTabSummary),
            Tab(text: loc.gstTabSales),
            Tab(text: loc.gstTabPurchases),
            Tab(text: loc.gstTabHsn),
          ],
        ),

        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : report == null
                  ? Center(
                      child: Text(
                        loc.gstNoRecordsInPeriod,
                        style: TextStyle(color: AppColors.secondaryText(context)),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _onRefresh,
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildSummaryTab(report, loc),
                          _buildSalesTab(report, loc),
                          _buildPurchasesTab(report, loc),
                          _buildHsnTab(report, loc),
                        ],
                      ),
                    ),
        ),
      ],
    );

    final topBar = AppTopBar(
      title: loc.gstModuleTitle,
      showBack: !widget.isEmbedded,
      actions: [
        if (_exporting)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            tooltip: loc.gstExportReport,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => _showExportSheet(loc),
          ),
      ],
    );

    return Scaffold(
      backgroundColor:
          widget.isEmbedded ? Colors.transparent : AppColors.scaffold(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            topBar,
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _periodChip(GstPeriodPreset preset, String label) {
    final selected = _period.preset == preset;
    final isDark = AppColors.isDark(context);
    final accent = isDark ? AppTheme.darkActionBright : AppTheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
        selected: selected,
        backgroundColor: AppColors.chipFill(context),
        selectedColor: accent.withValues(alpha: isDark ? 0.22 : 0.14),
        side: BorderSide(
          color: selected ? accent.withValues(alpha: 0.6) : AppColors.border(context),
        ),
        labelStyle: TextStyle(
          color: selected ? accent : AppColors.secondaryText(context),
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        showCheckmark: false,
        onSelected: (_) => _selectPreset(preset),
      ),
    );
  }

  Widget _buildSummaryTab(GstSummaryReport report, AppLocalizations loc) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.primaryText(context);
    final textSecondary = AppColors.secondaryText(context);
    final border = AppColors.border(context);
    final cardColor = AppColors.card(context);

    final greenAccent = isDark ? AppTheme.darkActionBright : AppTheme.green700;
    final blueAccent = isDark ? AppTheme.blue300 : AppTheme.blue700;
    final primaryBtn = isDark ? AppTheme.darkAction : AppTheme.primary;

    final hasPayable = report.netPayable.hasNetPayable;
    final netHeadlineValue = hasPayable
        ? report.netPayable.totalPayable
        : report.netPayable.totalCreditCarryForward;

    final salesSub = report.cdnRows.isNotEmpty
        ? '${report.gstSalesInvoices} invoices • ${report.cdnRows.length} returns'
        : '${report.gstSalesInvoices} invoices';

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // 1. Clean GST Overview + Breakdown Card (modeled on reference UI)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: "GST Overview" + Period pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'GST Overview',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: blueAccent.withValues(alpha: isDark ? 0.16 : 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      report.period.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: blueAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Row 1: Total Sales (incl. GST) | Total Purchases (incl. GST)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _overviewMetric(
                      label: 'Total Sales (incl. GST)',
                      value: _rs(report.outputTotals.invoiceTotal),
                      valueColor: textPrimary,
                      caption: salesSub,
                      captionColor: greenAccent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _overviewMetric(
                      label: 'Total Purchases (incl. GST)',
                      value: _rs(report.itcTotals.invoiceTotal),
                      valueColor: textPrimary,
                      caption: '${report.gstPurchaseEntries} invoices',
                      captionColor: textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Row 2: GST Collected | Eligible ITC
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _overviewMetric(
                      label: 'GST Collected',
                      value: _rs(report.outputTotals.totalTax),
                      valueColor: greenAccent,
                      caption: 'Output tax',
                      captionColor: textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _overviewMetric(
                      label: 'Eligible ITC',
                      value: _rs(report.itcTotals.totalTax),
                      valueColor: blueAccent,
                      caption: 'Input tax credit',
                      captionColor: textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Prominent Net Payable / ITC Carry-Forward Callout
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : AppTheme.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasPayable
                          ? 'ESTIMATED NET GST PAYABLE'
                          : 'ESTIMATED ITC CREDIT CARRY-FORWARD',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _rs(netHeadlineValue),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: hasPayable ? textPrimary : greenAccent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasPayable
                          ? 'Output GST – eligible ITC, before other adjustments (Rule 88A set-off).'
                          : 'Your eligible ITC exceeds output GST and carries forward to next period.',
                      style: TextStyle(
                        fontSize: 12,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // GST Breakdown Table (Tax | Collected | Eligible ITC)
              Text(
                'GST Breakdown',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              _breakdownRow(
                context,
                head: 'Tax',
                collected: 'Collected',
                itc: 'Eligible ITC',
                isHeader: true,
              ),
              Divider(height: 12, color: border),
              _breakdownRow(
                context,
                head: 'CGST',
                collected: _rs(report.outputTotals.cgst),
                itc: _rs(report.itcTotals.cgst),
              ),
              Divider(height: 12, color: border.withValues(alpha: 0.5)),
              _breakdownRow(
                context,
                head: 'SGST',
                collected: _rs(report.outputTotals.sgst),
                itc: _rs(report.itcTotals.sgst),
              ),
              Divider(height: 12, color: border.withValues(alpha: 0.5)),
              _breakdownRow(
                context,
                head: 'IGST',
                collected: _rs(report.outputTotals.igst),
                itc: _rs(report.itcTotals.igst),
              ),
              if (report.outputTotals.cessOrOther > 0 ||
                  report.itcTotals.cessOrOther > 0) ...[
                Divider(height: 12, color: border.withValues(alpha: 0.5)),
                _breakdownRow(
                  context,
                  head: 'Cess / Other',
                  collected: _rs(report.outputTotals.cessOrOther),
                  itc: _rs(report.itcTotals.cessOrOther),
                ),
              ],
              Divider(height: 14, color: border),
              _breakdownRow(
                context,
                head: 'Total',
                collected: _rs(report.outputTotals.totalTax),
                itc: _rs(report.itcTotals.totalTax),
                isTotal: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Quick Share with CA Actions (PDF + Excel / Tally / JSON)
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: primaryBtn,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _exporting ? null : () => _handleExport(GstExportFormat.pdf),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: const Text(
                  'CA PDF Report',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _exporting ? null : () => _showExportSheet(loc),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text(
                  'Excel / Tally / JSON',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. CA Checklist Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'CA Checklist',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (report.auditIssues.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: greenAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Ready',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: greenAccent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (report.auditIssues.isEmpty)
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: greenAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        loc.gstAllChecksPassed,
                        style: TextStyle(color: textSecondary, fontSize: 13),
                      ),
                    ),
                  ],
                )
              else
                ...report.auditIssues.map(
                  (issue) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          issue.severity == GstAuditSeverity.error
                              ? Icons.error_rounded
                              : issue.severity == GstAuditSeverity.warning
                                  ? Icons.warning_amber_rounded
                                  : Icons.info_outline_rounded,
                          size: 19,
                          color: issue.severity == GstAuditSeverity.error
                              ? AppTheme.error
                              : issue.severity == GstAuditSeverity.warning
                                  ? AppTheme.amber700
                                  : blueAccent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                issue.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                issue.detail,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _overviewMetric({
    required String label,
    required String value,
    required Color valueColor,
    required String caption,
    required Color captionColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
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
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          caption,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: captionColor,
          ),
        ),
      ],
    );
  }

  Widget _breakdownRow(
    BuildContext context, {
    required String head,
    required String collected,
    required String itc,
    bool isHeader = false,
    bool isTotal = false,
  }) {
    final textPrimary = AppColors.primaryText(context);
    final textSecondary = AppColors.secondaryText(context);
    final style = TextStyle(
      fontSize: isHeader ? 12.5 : 13.5,
      fontWeight: (isHeader || isTotal) ? FontWeight.w700 : FontWeight.w500,
      color: isHeader ? textSecondary : textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(head, style: style)),
          Expanded(
            flex: 3,
            child: Text(collected, textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 3,
            child: Text(itc, textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesTab(GstSummaryReport report, AppLocalizations loc) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              _subFilterChip(0, 'B2B (${report.b2bRows.length})'),
              const SizedBox(width: 8),
              _subFilterChip(1, 'B2CS (${report.b2csRows.length})'),
              const SizedBox(width: 8),
              _subFilterChip(2, 'Returns (${report.cdnRows.length})'),
            ],
          ),
        ),
        Expanded(
          child: _salesSubFilter == 0
              ? _buildB2bList(report)
              : _salesSubFilter == 1
                  ? _buildB2csList(report)
                  : _buildCdnList(report),
        ),
      ],
    );
  }

  Widget _subFilterChip(int idx, String label) {
    final active = _salesSubFilter == idx;
    final isDark = AppColors.isDark(context);
    final accent = isDark ? AppTheme.darkActionBright : AppTheme.primary;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: active,
      showCheckmark: false,
      backgroundColor: AppColors.chipFill(context),
      selectedColor: accent.withValues(alpha: isDark ? 0.22 : 0.14),
      side: BorderSide(
        color: active ? accent.withValues(alpha: 0.6) : AppColors.border(context),
      ),
      labelStyle: TextStyle(
        color: active ? accent : AppColors.secondaryText(context),
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: (_) => setState(() => _salesSubFilter = idx),
    );
  }

  Widget _registerCard({
    required String title,
    required String subtitle,
    required String trailing,
    Color? trailingColor,
    bool isThreeLine = true,
  }) {
    final textPrimary = AppColors.primaryText(context);
    final textSecondary = AppColors.secondaryText(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: ListTile(
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
            color: textPrimary,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 12, color: textSecondary),
        ),
        trailing: Text(
          trailing,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: trailingColor ?? textPrimary,
          ),
        ),
        isThreeLine: isThreeLine,
      ),
    );
  }

  Widget _emptyState(String message) {
    return Center(
      child: Text(
        message,
        style: TextStyle(fontSize: 13.5, color: AppColors.secondaryText(context)),
      ),
    );
  }

  Widget _buildB2bList(GstSummaryReport report) {
    if (report.b2bRows.isEmpty) {
      return _emptyState('No B2B GST invoices in this period');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: report.b2bRows.length,
      itemBuilder: (_, i) {
        final r = report.b2bRows[i];
        return _registerCard(
          title: '${r.customerName}  •  ${r.invoiceNumber}',
          subtitle:
              '${_dateFmt.format(r.billDate)} • GSTIN: ${r.customerGstin} • POS: ${r.placeOfSupply}\n'
              'Taxable ${_rs(r.taxableValue)} • Tax ${_rs(r.totalTax)} (${r.isInterstate ? 'IGST' : 'CGST+SGST'})',
          trailing: _rs(r.invoiceValue),
        );
      },
    );
  }

  Widget _buildB2csList(GstSummaryReport report) {
    if (report.b2csRows.isEmpty) {
      return _emptyState('No B2CS invoices in this period');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: report.b2csRows.length,
      itemBuilder: (_, i) {
        final r = report.b2csRows[i];
        return _registerCard(
          title:
              'POS ${r.placeOfSupply}  •  ${r.rate.toStringAsFixed(0)}% GST (${r.supplyType})',
          subtitle:
              '${r.invoiceCount} invoice(s) • Taxable ${_rs(r.taxableValue)} • Tax ${_rs(r.totalTax)}',
          trailing: _rs(r.invoiceValue),
          isThreeLine: false,
        );
      },
    );
  }

  Widget _buildCdnList(GstSummaryReport report) {
    if (report.cdnRows.isEmpty) {
      return _emptyState('No sales returns / credit notes in this period');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: report.cdnRows.length,
      itemBuilder: (_, i) {
        final r = report.cdnRows[i];
        return _registerCard(
          title: 'CN-${r.invoiceNumber}  •  ${r.customerName}',
          subtitle:
              '${_dateFmt.format(r.noteDate)} • ${r.isRegistered ? 'CDNR (${r.customerGstin})' : 'CDNUR'}\n'
              'Taxable ${_rs(r.taxableValue)} • Tax ${_rs(r.totalTax)}',
          trailing: '-${_rs(r.noteValue)}',
          trailingColor: AppTheme.error,
        );
      },
    );
  }

  Widget _buildPurchasesTab(GstSummaryReport report, AppLocalizations loc) {
    if (report.purchaseRows.isEmpty) {
      return _emptyState('No GST purchase entries in this period');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: report.purchaseRows.length,
      itemBuilder: (_, i) {
        final p = report.purchaseRows[i];
        return _registerCard(
          title: '${p.supplierName}  •  ${p.productName}',
          subtitle:
              '${_dateFmt.format(p.purchaseDate)} • GSTIN: ${p.supplierGstin ?? 'Missing'} • ${p.isTaxInclusive ? 'Incl' : 'Excl'}\n'
              'Taxable ${_rs(p.taxableValue)} • ITC ${_rs(p.totalTax)}',
          trailing: _rs(p.invoiceValue),
        );
      },
    );
  }

  Widget _buildHsnTab(GstSummaryReport report, AppLocalizations loc) {
    if (report.hsnRows.isEmpty) {
      return _emptyState('No HSN summary entries in this period');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: report.hsnRows.length,
      itemBuilder: (_, i) {
        final h = report.hsnRows[i];
        return _registerCard(
          title: 'HSN ${h.hsnCode}  •  ${h.totalQuantity.toStringAsFixed(2)} ${h.uqc}',
          subtitle:
              '${h.description}\n'
              'Taxable ${_rs(h.taxableValue)} • CGST ${_rs(h.cgst)} • SGST ${_rs(h.sgst)} • IGST ${_rs(h.igst)}',
          trailing: _rs(h.totalValue),
        );
      },
    );
  }
}
