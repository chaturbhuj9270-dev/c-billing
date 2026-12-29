import 'package:flutter/material.dart';

import '../../../../common_widgets/app_top_bar.dart';
import '../../../../common_widgets/glass_bottom_sheet.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/desktop_canvas.dart';
import '../../../dashboard/presentation/pages/web_shell.dart';
import '../../../inventory_management/presentation/pages/enhanced_product_page.dart';
import '../../../shop/presentation/pages/shop_details_page.dart';
import '../../../supplier/presentation/pages/enhanced_supplier_page.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_tally_models.dart';
import 'gst_tax_details_page.dart';

/// Guided fix checklist. Navigates to existing Shop / Products / Suppliers
/// screens — GST module stays read-only (no ledger or new collections).
class GstFixIssuesPage extends StatelessWidget {
  final GstSummaryReport report;
  final GstTallyReport? tallyReport;

  const GstFixIssuesPage({super.key, required this.report, this.tallyReport});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final issues = report.auditIssues;
    final must = issues
        .where((i) => i.severity == GstAuditSeverity.error)
        .toList();
    final should = issues
        .where((i) => i.severity == GstAuditSeverity.warning)
        .toList();
    final protect = issues
        .where((i) => i.severity == GstAuditSeverity.info)
        .toList();
    final total = issues.length;

    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: loc.gstFixIssuesTitle,
            subtitle: issues.isEmpty
                ? loc.gstAllChecksPassed
                : '$total ${loc.gstIssuesToReview}',
            onBack: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                if (issues.isEmpty)
                  _readyCard(context, loc)
                else ...[
                  if (must.isNotEmpty) ...[
                    _sectionHeader(
                      context,
                      loc.gstMustFix,
                      AppTheme.error,
                      Icons.error_rounded,
                    ),
                    ...must.map((i) => _issueCard(context, i, loc)),
                    const SizedBox(height: 12),
                  ],
                  if (should.isNotEmpty) ...[
                    _sectionHeader(
                      context,
                      loc.gstShouldFix,
                      AppTheme.amber700,
                      Icons.warning_amber_rounded,
                    ),
                    ...should.map((i) => _issueCard(context, i, loc)),
                    const SizedBox(height: 12),
                  ],
                  if (protect.isNotEmpty) ...[
                    _sectionHeader(
                      context,
                      loc.gstProtectsItc,
                      AppTheme.blue700,
                      Icons.shield_outlined,
                    ),
                    ...protect.map((i) => _issueCard(context, i, loc)),
                  ],
                ],
                const SizedBox(height: 16),
                Text(
                  loc.gstDisclaimer,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.secondaryText(context),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _readyCard(BuildContext context, AppLocalizations loc) {
    final green = AppColors.isDark(context)
        ? AppTheme.darkActionBright
        : AppTheme.green700;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: green, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              loc.gstAllChecksPassed,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title,
    Color color,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _issueCard(
    BuildContext context,
    GstAuditIssue issue,
    AppLocalizations loc,
  ) {
    final accent = issue.severity == GstAuditSeverity.error
        ? AppTheme.error
        : issue.severity == GstAuditSeverity.warning
        ? AppTheme.amber700
        : (AppColors.isDark(context) ? AppTheme.blue300 : AppTheme.blue700);

    if (DesktopCanvas.isDesktopPlatform) {
      return _desktopIssueCard(context, issue, loc, accent);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      issue.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      issue.detail,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.secondaryText(context),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: AppTheme.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => _openFixTarget(context, issue),
                        child: Text(
                          _actionLabel(issue, loc),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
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
  }

  /// Text on the left, its button on the right.
  Widget _desktopIssueCard(
    BuildContext context,
    GstAuditIssue issue,
    AppLocalizations loc,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  issue.detail,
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
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.actionBright(context),
              side: BorderSide(color: AppColors.border(context)),
              minimumSize: const Size(0, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => _openFixTarget(context, issue),
            child: Text(
              _actionLabel(issue, loc),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  String _actionLabel(GstAuditIssue issue, AppLocalizations loc) {
    switch (issue.code) {
      case 'MISSING_SHOP_GSTIN':
      case 'INVALID_SHOP_GSTIN':
        return loc.gstOpenShopDetails;
      case 'MISSING_HSN':
        return loc.gstOpenProducts;
      case 'MISSING_SUPPLIER_GSTIN':
        return loc.gstOpenSuppliers;
      case 'SALES_WITHOUT_GST':
        return loc.gstSeeTheseBills;
      case 'INVALID_CUSTOMER_GSTIN':
        return loc.gstReviewSales;
      default:
        return loc.gstFixTheseNow;
    }
  }

  Future<void> _openFixTarget(BuildContext context, GstAuditIssue issue) async {
    switch (issue.code) {
      case 'MISSING_SHOP_GSTIN':
      case 'INVALID_SHOP_GSTIN':
        if (WebShell.open(WebShell.shop)) return;
        await showAppPage(context, const ShopDetailsPage());
        break;
      case 'MISSING_HSN':
        if (WebShell.open(WebShell.products)) return;
        await showAppPage(context, const EnhancedProductPage());
        break;
      case 'MISSING_SUPPLIER_GSTIN':
        if (WebShell.open(WebShell.suppliers)) return;
        await showAppPage(context, const EnhancedSupplierPage());
        break;
      case 'SALES_WITHOUT_GST':
        await showAppPage(
          context,
          GstTaxDetailsPage(
            report: report,
            tallyReport: tallyReport,
            showWithoutGst: true,
          ),
        );
        break;
      case 'INVALID_CUSTOMER_GSTIN':
        if (WebShell.open(WebShell.invoices)) return;
        Navigator.maybePop(context);
        break;
      default:
        break;
    }
  }
}
