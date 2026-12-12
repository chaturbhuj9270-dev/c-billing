import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../common_widgets/file_preview_page.dart';
import '../../../common_widgets/web_pdf_view.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/glassy_toast.dart';
import '../data/services/gst_export_service.dart';
import '../domain/gst_models.dart';

/// Shared export sheet + handlers for My GST screens (read-only aggregation).
class GstExportActions {
  GstExportActions._();

  static Future<void> showSheet({
    required BuildContext context,
    required GstSummaryReport report,
    required ValueChanged<bool> onExportingChanged,
  }) {
    final isDark = AppColors.isDark(context);
    return showModalBottomSheet<void>(
      context: context,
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
                'Send report to my CA',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText(ctx),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${report.period.label}  •  FP ${report.period.fp}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(ctx),
                ),
              ),
              const SizedBox(height: 14),
              _tile(
                ctx,
                icon: Icons.picture_as_pdf_rounded,
                color: isDark ? AppTheme.toneRose : Colors.red.shade600,
                title: 'CA Monthly Report (PDF)',
                subtitle: 'Tally-style 10-section report for WhatsApp / Print',
                onTap: () {
                  Navigator.pop(ctx);
                  export(context, report, GstExportFormat.pdf, onExportingChanged);
                },
              ),
              _tile(
                ctx,
                icon: Icons.table_chart_rounded,
                color: isDark ? AppTheme.darkActionBright : AppTheme.greenPrimary,
                title: 'CA Workbook (Excel CSV)',
                subtitle: 'All sections in one spreadsheet',
                onTap: () {
                  Navigator.pop(ctx);
                  export(
                    context,
                    report,
                    GstExportFormat.excelCsv,
                    onExportingChanged,
                  );
                },
              ),
              _tile(
                ctx,
                icon: Icons.code_rounded,
                color: isDark ? AppTheme.toneBlue : Colors.indigo.shade600,
                title: 'TallyPrime XML (.xml)',
                subtitle: 'Import vouchers into Tally',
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
                title: 'TallyPrime 4.0 Excel (.csv)',
                subtitle: 'Flat voucher sheet for Tally / Suvit',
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
                title: 'GSTR-1 Portal JSON (.json)',
                subtitle: 'GST Portal Offline Tool schema',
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

  static Future<void> export(
    BuildContext context,
    GstSummaryReport report,
    GstExportFormat format,
    ValueChanged<bool> onExportingChanged,
  ) async {
    onExportingChanged(true);
    try {
      final fileName = GstExportService.suggestedFileName(report, format);

      if (format == GstExportFormat.pdf) {
        final bytes = await GstExportService.buildPdf(report);
        if (!context.mounted) return;
        File? file;
        if (!kIsWeb) {
          final dir = await getTemporaryDirectory();
          file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
        }
        if (!context.mounted) return;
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
        if (!context.mounted) return;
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
        final content = format == GstExportFormat.tallyXml
            ? GstExportService.buildTallyXml(report)
            : GstExportService.buildGstr1Json(report);
        final bytes = Uint8List.fromList(utf8.encode(content));
        if (kIsWeb) {
          final mime = format == GstExportFormat.tallyXml
              ? 'application/xml'
              : 'application/json';
          downloadWebBytes(bytes, fileName, mime);
          if (context.mounted) {
            GlassyToast.show(context, 'Downloaded $fileName');
          }
        } else {
          final dir = await getTemporaryDirectory();
          final file = File('${dir.path}/$fileName');
          await file.writeAsBytes(bytes, flush: true);
          await Share.shareXFiles([XFile(file.path)], subject: fileName);
        }
      }
    } catch (e) {
      if (context.mounted) {
        GlassyToast.show(context, 'Export failed: $e');
      }
    } finally {
      onExportingChanged(false);
    }
  }
}
