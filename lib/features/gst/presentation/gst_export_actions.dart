import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../common_widgets/app_form_sheet.dart';
import '../../../common_widgets/file_preview_page.dart';
import '../../../common_widgets/glass_bottom_sheet.dart';
import '../../../common_widgets/report_generation_progress.dart';
import '../../../common_widgets/web_pdf_view.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/services/language_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/desktop_canvas.dart';
import '../../../core/ui/glassy_toast.dart';
import '../data/services/gst_export_service.dart';
import '../domain/gst_models.dart';
import '../domain/gst_tally_models.dart';
import 'package:c_billing/core/ui/app_motion.dart';

/// Shared export sheet + handlers for My GST screens (read-only aggregation).
class GstExportActions {
  GstExportActions._();

  /// Bundled font that contains the rupee glyph (U+20B9) for PDF amounts.
  static const String _rupeeFontAsset =
      'assets/fonts/poppins/poppins/Poppins-Regular.ttf';

  /// When [tallyReport] is provided, the PDF option exports the
  /// "GST Report - Shop Summary"; otherwise the summary-based PDF is used.
  static Future<void> showSheet({
    required BuildContext context,
    required GstSummaryReport report,
    required ValueChanged<bool> onExportingChanged,
    GstTallyReport? tallyReport,
  }) {
    final isDark = AppColors.isDark(context);
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final period = '${report.period.label}  •  FP ${report.period.fp}';
    List<Widget> tiles(BuildContext ctx) => [
      _tile(
        ctx,
        icon: Icons.picture_as_pdf_rounded,
        color: isDark ? AppTheme.toneRose : Colors.red.shade600,
        title: loc.gstExportPdfTitle,
        subtitle: loc.gstExportPdfSubtitle.replaceAll(
          '{period}',
          report.period.label,
        ),
        onTap: () {
          Navigator.pop(ctx);
          export(
            context,
            report,
            GstExportFormat.pdf,
            onExportingChanged,
            tallyReport: tallyReport,
          );
        },
      ),
      _tile(
        ctx,
        icon: Icons.table_chart_rounded,
        color: isDark
            ? AppTheme.darkActionBright
            : AppTheme.greenPrimary,
        title: loc.gstExportExcelTitle,
        subtitle: loc.gstExportExcelSubtitle,
        onTap: () {
          Navigator.pop(ctx);
          export(
            context,
            report,
            GstExportFormat.excelCsv,
            onExportingChanged,
            tallyReport: tallyReport,
          );
        },
      ),
      _tile(
        ctx,
        icon: Icons.code_rounded,
        color: isDark ? AppTheme.toneBlue : Colors.indigo.shade600,
        title: loc.gstExportTallyXmlTitle,
        subtitle: loc.gstExportTallyXmlSubtitle,
        onTap: () {
          Navigator.pop(ctx);
          export(
            context,
            report,
            GstExportFormat.tallyXml,
            onExportingChanged,
          );
        },
      ),
      _tile(
        ctx,
        icon: Icons.grid_on_rounded,
        color: isDark ? AppTheme.toneCyan : Colors.teal.shade700,
        title: loc.gstExportTallyCsvTitle,
        subtitle: loc.gstExportTallyCsvSubtitle,
        onTap: () {
          Navigator.pop(ctx);
          export(
            context,
            report,
            GstExportFormat.tallyCsv,
            onExportingChanged,
          );
        },
      ),
      _tile(
        ctx,
        icon: Icons.data_object_rounded,
        color: isDark ? AppTheme.toneAmber : Colors.deepOrange.shade600,
        title: loc.gstExportJsonTitle,
        subtitle: loc.gstExportJsonSubtitle,
        onTap: () {
          Navigator.pop(ctx);
          export(
            context,
            report,
            GstExportFormat.gstr1Json,
            onExportingChanged,
          );
        },
      ),
    ];

    if (DesktopCanvas.isDesktopPlatform) {
      return showAppBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => Column(
          children: [
            AppFormSheetHeader(
              icon: Icons.ios_share_rounded,
              title: loc.gstExportReport,
              subtitle: period,
              onClose: () => Navigator.pop(ctx),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                children: tiles(ctx),
              ),
            ),
          ],
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.sheetStyle,
      isScrollControlled: true,
      backgroundColor: AppColors.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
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
                period,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(ctx),
                ),
              ),
              const SizedBox(height: 14),
              ...tiles(ctx),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _tile(
    BuildContext ctx, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card(ctx),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border(ctx)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: AppColors.primaryText(ctx),
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.secondaryText(ctx),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.mutedText(ctx),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<pw.Font?> _loadRupeeFont() async {
    try {
      return pw.Font.ttf(await rootBundle.load(_rupeeFontAsset));
    } catch (_) {
      return null;
    }
  }

  static Future<void> export(
    BuildContext context,
    GstSummaryReport report,
    GstExportFormat format,
    ValueChanged<bool> onExportingChanged, {
    GstTallyReport? tallyReport,
  }) async {
    onExportingChanged(true);
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final progress = ReportGenerationProgress.show(
      context,
      title: loc.reportGenProgressTitle,
      initialLabel: loc.reportGenPreparing,
    );
    try {
      final fileName = GstExportService.suggestedFileName(report, format);

      if (format == GstExportFormat.pdf) {
        progress.update(0.2, loc.reportGenPreparing);
        await Future<void>.delayed(Duration.zero);
        final rupeeFont = tallyReport != null ? await _loadRupeeFont() : null;
        if (!context.mounted) return;
        progress.update(0.45, loc.reportGenBuilding);
        await Future<void>.delayed(Duration.zero);
        final bytes = tallyReport != null
            ? await GstExportService.buildTallyShopSummaryPdf(
                tallyReport,
                rupeeFont: rupeeFont,
              )
            : await GstExportService.buildPdf(report);
        if (!context.mounted) return;
        File? file;
        if (!kIsWeb) {
          progress.update(0.8, loc.reportGenSaving);
          await Future<void>.delayed(Duration.zero);
          final dir = await getTemporaryDirectory();
          file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
        }
        if (!context.mounted) return;
        progress.update(0.95, loc.reportGenOpening);
        progress.close();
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
        progress.update(0.35, loc.reportGenBuilding);
        await Future<void>.delayed(Duration.zero);
        final csv = format == GstExportFormat.excelCsv
            ? (tallyReport != null
                  ? GstExportService.buildTallyShopSummaryCsv(tallyReport)
                  : GstExportService.buildCaSummaryCsv(report))
            : GstExportService.buildTallyCsv(report);
        final bytes = Uint8List.fromList(utf8.encode(csv));
        File? file;
        if (!kIsWeb) {
          progress.update(0.8, loc.reportGenSaving);
          await Future<void>.delayed(Duration.zero);
          final dir = await getTemporaryDirectory();
          file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
        }
        if (!context.mounted) return;
        progress.update(0.95, loc.reportGenOpening);
        progress.close();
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
        progress.update(0.4, loc.reportGenBuilding);
        await Future<void>.delayed(Duration.zero);
        final content = format == GstExportFormat.tallyXml
            ? GstExportService.buildTallyXml(report)
            : GstExportService.buildGstr1Json(report);
        final bytes = Uint8List.fromList(utf8.encode(content));
        if (kIsWeb) {
          progress.update(0.9, loc.reportGenAlmostDone);
          final mime = format == GstExportFormat.tallyXml
              ? 'application/xml'
              : 'application/json';
          downloadWebBytes(bytes, fileName, mime);
          progress.close();
          if (context.mounted) {
            GlassyToast.show(context, '${loc.gstDownloaded} $fileName');
          }
        } else {
          progress.update(0.8, loc.reportGenSaving);
          await Future<void>.delayed(Duration.zero);
          final dir = await getTemporaryDirectory();
          final file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
          progress.update(0.95, loc.reportGenAlmostDone);
          progress.close();
          await Share.shareXFiles([XFile(file.path)], subject: fileName);
        }
      }
    } catch (e) {
      progress.close();
      if (context.mounted) {
        GlassyToast.show(context, '${loc.gstExportFailed}: $e', isError: true);
      }
    } finally {
      progress.close();
      onExportingChanged(false);
    }
  }
}
