import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../common_widgets/app_horizontal_chip_strip.dart';
import '../../../../common_widgets/app_top_bar.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/desktop_canvas.dart';
import '../../data/services/gst_tally_pdf_builder.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_sale_report_policy.dart';
import '../../domain/gst_tally_models.dart';
import '../gst_export_actions.dart';
import '../widgets/gst_register_table.dart';

/// CA / shop-owner tax detail view with Simple words ↔ CA terms toggle.
class GstTaxDetailsPage extends StatefulWidget {
  final GstSummaryReport report;

  /// Same report the My GST home shows, so both screens and both exports have
  /// the same figures.
  final GstTallyReport? tallyReport;

  /// Opens on the sales list of bills saved without GST.
  final bool showWithoutGst;
  final ValueChanged<bool>? onExportingChanged;

  const GstTaxDetailsPage({
    super.key,
    required this.report,
    this.tallyReport,
    this.showWithoutGst = false,
    this.onExportingChanged,
  });

  @override
  State<GstTaxDetailsPage> createState() => _GstTaxDetailsPageState();
}

class _GstTaxDetailsPageState extends State<GstTaxDetailsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool get _desktop => DesktopCanvas.isDesktopPlatform;
  bool _caTerms = false;
  int _salesFilter = 0;
  static const _withoutGst = 3;
  static const _allBills = 4;
  late final List<GstTallySaleLine> _allSales =
      widget.tallyReport?.allSales ?? const [];

  /// Purchases that are not in the GST purchase list: without GST or returned.
  late final List<GstTallyPurchaseLine> _otherPurchases = [
    for (final p in widget.tallyReport?.allPurchases ?? const [])
      if (!p.gstCharged || p.isReturn) p,
  ];
  bool _exporting = false;

  final _dateFmt = DateFormat('dd MMM yyyy');
  static final _inWhole = NumberFormat('#,##,##0', 'en_IN');
  static final _inExact = NumberFormat('#,##,##0.00', 'en_IN');

  @override
  void initState() {
    super.initState();
    _salesFilter = widget.showWithoutGst
        ? _withoutGst
        : _allSales.isNotEmpty
        ? _allBills
        : GstSaleReportPolicy.defaultSalesFilter(
            b2bCount: widget.report.b2bRows.length,
            b2csCount: widget.report.b2csRows.length,
            cdnCount: widget.report.cdnRows.length,
          );
    _tabs =
        TabController(
          length: 4,
          vsync: this,
          initialIndex: widget.showWithoutGst ? 1 : 0,
        )..addListener(() {
          if (mounted) setState(() {});
        });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _rs(double v) {
    final rounded = (v * 100).round() / 100.0;
    final hasDecimals = (rounded - rounded.truncateToDouble()).abs() > 0.001;
    return '₹${hasDecimals ? _inExact.format(rounded) : _inWhole.format(rounded)}';
  }

  GstSummaryReport get report => widget.report;

  void _setExporting(bool v) {
    setState(() => _exporting = v);
    widget.onExportingChanged?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations(LanguageService.instance.currentLanguage);
    final accent = AppColors.actionBright(context);
    final wording = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          _togglePill(loc.gstSimpleWords, !_caTerms, () {
            setState(() => _caTerms = false);
          }),
          _togglePill(loc.gstCaTerms, _caTerms, () {
            setState(() => _caTerms = true);
          }),
        ],
      ),
    );
    final tabs = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: AppHorizontalChipStrip(
        framed: false,
        child: Row(
          children: [
            _tabPill(0, loc.gstTabSummary, Icons.dashboard_outlined),
            _tabPill(
              1,
              '${loc.gstTabSales} (${_allSales.isEmpty ? report.gstSalesInvoices : _allSales.length})',
              Icons.trending_up_rounded,
            ),
            _tabPill(
              2,
              '${loc.gstTabPurchases} (${report.gstPurchaseEntries + _otherPurchases.length})',
              Icons.shopping_bag_outlined,
            ),
            _tabPill(3, loc.gstTabHsn, Icons.category_outlined),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: loc.gstTaxDetailsTitle,
            subtitle: report.period.label,
            onBack: () => Navigator.maybePop(context),
            actions: [
              AppTopBar.action(
                icon: Icons.ios_share_rounded,
                isLoading: _exporting,
                onTap: () => GstExportActions.showSheet(
                  context: context,
                  report: report,
                  tallyReport: widget.tallyReport,
                  onExportingChanged: _setExporting,
                ),
              ),
            ],
          ),
          if (_desktop)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  Expanded(child: tabs),
                  const SizedBox(width: 12),
                  SizedBox(width: 220, child: wording),
                ],
              ),
            )
          else ...[
            // Simple / CA terms toggle
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: wording,
            ),
            // Section chips
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: tabs,
            ),
          ],
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _overview(loc, accent),
                _sales(loc),
                _purchases(loc),
                _hsn(loc),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.action(context),
                    foregroundColor: AppTheme.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _exporting
                      ? null
                      : () => GstExportActions.showSheet(
                          context: context,
                          report: report,
                          tallyReport: widget.tallyReport,
                          onExportingChanged: _setExporting,
                        ),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: Text(
                    loc.gstExportReport,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _togglePill(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.action(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected
                  ? AppTheme.white
                  : AppColors.secondaryText(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabPill(int index, String label, IconData icon) {
    final selected = _tabs.index == index;
    final accent = AppColors.actionBright(context);
    return GestureDetector(
      onTap: () => _tabs.animateTo(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minWidth: 92),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.softFill(
                  context,
                  AppColors.isDark(context) ? 0.28 : 0.14,
                )
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_desktop) ...[
              Icon(
                icon,
                size: 15,
                color: selected ? accent : AppColors.mutedText(context),
              ),
              const SizedBox(height: 2),
            ],
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: _desktop ? 12.5 : 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? accent : AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tax by head from the shop summary (it also has expense credit and the
  /// month by month set-off), or from the summary report when not loaded.
  ({
    MoneyHeads collected,
    MoneyHeads credit,
    MoneyHeads net,
    double used,
    double carry,
  })
  _taxHeads() {
    final t = widget.tallyReport;
    if (t != null) {
      return (
        collected: t.outputTax,
        credit: t.totalItc,
        net: t.netPayable,
        used: t.itcUsed.totalGst,
        carry: t.carryForward.totalGst,
      );
    }
    MoneyHeads heads(double cgst, double sgst, double igst) => MoneyHeads(
      cgstPaise: (cgst * 100).round(),
      sgstPaise: (sgst * 100).round(),
      igstPaise: (igst * 100).round(),
    );
    final due = report.netPayable;
    return (
      collected: heads(
        report.outputTotals.cgst,
        report.outputTotals.sgst,
        report.outputTotals.igst,
      ),
      credit: heads(
        report.itcTotals.cgst,
        report.itcTotals.sgst,
        report.itcTotals.igst,
      ),
      net: heads(due.cgstPayable, due.sgstPayable, due.igstPayable),
      used: (report.outputTotals.totalTax - report.netPayable.totalPayable)
          .clamp(0.0, double.infinity),
      carry: due.totalCreditCarryForward,
    );
  }

  Widget _saleCard(GstTallySaleLine s, AppLocalizations loc) => _card(
    title: '${s.customerName} • ${s.invoiceNumber}',
    subtitle: [
      [_dateFmt.format(s.date), if (s.isB2b) s.customerGstin!].join(' • '),
      if (s.gstCharged)
        '${loc.gstTaxableWord} ${_rs(s.taxablePaise / 100)} • '
            '${loc.gstTaxWord} ${_rs(s.heads.totalGst)}',
    ].join('\n'),
    trailing: _rs(s.billPaise / 100),
    badge: !s.gstCharged
        ? loc.gstWithoutGst
        : s.hasMixedRates
        ? loc.gstMixedRates
        : GstTallyPdfBuilder.saleRate(s),
  );

  Widget _overview(AppLocalizations loc, Color accent) {
    final textPrimary = AppColors.primaryText(context);
    final textSecondary = AppColors.secondaryText(context);
    final border = AppColors.border(context);

    final cgstLabel = _caTerms ? 'CGST' : loc.gstCentralGst;
    final sgstLabel = _caTerms ? 'SGST' : loc.gstStateGst;
    final igstLabel = _caTerms ? 'IGST' : loc.gstOtherStateGst;
    final collectedLabel = _caTerms ? loc.gstOutputGstr31 : loc.gstYouCollected;
    final paidLabel = _caTerms ? loc.gstEligibleItc4A : loc.gstYouPaid;
    final netLabel = _caTerms ? loc.gstNetPayableCa : loc.gstNetPay;
    final (:collected, :credit, :net, :used, :carry) = _taxHeads();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _caTerms ? loc.gstByTaxHead : loc.gstByType,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _row(
                head: loc.gstColType,
                a: collectedLabel,
                b: paidLabel,
                c: netLabel,
                isHeader: true,
              ),
              Divider(height: 14, color: border),
              _row(
                head: cgstLabel,
                a: _rs(collected.cgst),
                b: _rs(credit.cgst),
                c: _rs(net.cgst),
              ),
              Divider(height: 12, color: border.withValues(alpha: 0.45)),
              _row(
                head: sgstLabel,
                a: _rs(collected.sgst),
                b: _rs(credit.sgst),
                c: _rs(net.sgst),
              ),
              Divider(height: 12, color: border.withValues(alpha: 0.45)),
              _row(
                head: igstLabel,
                a: _rs(collected.igst),
                b: _rs(credit.igst),
                c: _rs(net.igst),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.softFill(context, 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: _row(
                  head: loc.gstColTotal,
                  a: _rs(collected.totalGst),
                  b: _rs(credit.totalGst),
                  c: _rs(net.totalGst),
                  isTotal: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _caTerms ? loc.gstSetOffWorking : loc.gstHowWorkedOut,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _calcLine(
                '+',
                _caTerms ? loc.gstOutputTaxCa : loc.gstCollectedFromCustomers,
                _rs(collected.totalGst),
                textPrimary,
              ),
              _calcLine(
                '−',
                _caTerms ? loc.gstItcUsedCa : loc.gstCreditUsed,
                _rs(used),
                textPrimary,
              ),
              Divider(height: 18, color: border),
              _calcLine(
                '=',
                _caTerms ? loc.gstNetPayableCa : loc.gstCashToPay,
                _rs(net.totalGst),
                accent,
                bold: true,
              ),
              if (carry > 0.005)
                _calcLine(
                  '→',
                  _caTerms ? loc.gstCarryForwardCa : loc.gstSavedNextMonth,
                  _rs(carry),
                  textPrimary,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          loc.gstDisclaimer,
          style: TextStyle(fontSize: 11.5, color: textSecondary, height: 1.35),
        ),
      ],
    );
  }

  Widget _row({
    required String head,
    required String a,
    required String b,
    required String c,
    bool isHeader = false,
    bool isTotal = false,
  }) {
    final style = TextStyle(
      fontSize: isHeader ? 11 : 12.5,
      fontWeight: (isHeader || isTotal) ? FontWeight.w700 : FontWeight.w500,
      color: isHeader
          ? AppColors.secondaryText(context)
          : AppColors.primaryText(context),
    );
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            head,
            style: style,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(a, textAlign: TextAlign.right, style: style, maxLines: 2),
        ),
        Expanded(
          flex: 3,
          child: Text(b, textAlign: TextAlign.right, style: style, maxLines: 2),
        ),
        Expanded(
          flex: 3,
          child: Text(c, textAlign: TextAlign.right, style: style, maxLines: 2),
        ),
      ],
    );
  }

  Widget _calcLine(
    String op,
    String label,
    String value,
    Color valueColor, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.chipFill(context),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              op,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sales(AppLocalizations loc) {
    final withoutGst = widget.tallyReport?.nonGstSales ?? const [];
    final bills = _salesFilter == _withoutGst ? withoutGst : _allSales;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: AppHorizontalChipStrip(
            child: Row(
              children: [
                if (_allSales.isNotEmpty) ...[
                  _filterChip(
                    _allBills,
                    '${loc.gstAllBills} (${_allSales.length})',
                  ),
                  const SizedBox(width: 8),
                ],
                if (withoutGst.isNotEmpty) ...[
                  _filterChip(
                    _withoutGst,
                    '${loc.gstWithoutGst} (${withoutGst.length})',
                  ),
                  const SizedBox(width: 8),
                ],
                _filterChip(
                  0,
                  '${_caTerms ? 'B2B' : loc.gstBusinessCustomers} (${report.b2bRows.length})',
                ),
                const SizedBox(width: 8),
                _filterChip(
                  1,
                  '${_caTerms ? 'B2CS' : loc.gstOtherCustomers} (${report.b2csRows.length})',
                ),
                const SizedBox(width: 8),
                _filterChip(2, '${loc.gstReturns} (${report.cdnRows.length})'),
              ],
            ),
          ),
        ),
        Expanded(
          child: _salesFilter >= _withoutGst
              ? _listOrEmpty(
                  bills.isEmpty,
                  loc.gstNoBillsHere,
                  bills.length,
                  (i) => _saleCard(bills[i], loc),
                  () => _billsTable(bills, loc),
                )
              : _salesFilter == 0
              ? _listOrEmpty(
                  report.b2bRows.isEmpty,
                  loc.gstNoB2b,
                  report.b2bRows.length,
                  (i) {
                    final r = report.b2bRows[i];
                    return _card(
                      title: '${r.customerName} • ${r.invoiceNumber}',
                      subtitle:
                          '${_dateFmt.format(r.billDate)} • ${r.customerGstin}\n'
                          '${loc.gstTaxableWord} ${_rs(r.taxableValue)} • ${loc.gstTaxWord} ${_rs(r.totalTax)}'
                          ' • ${r.isInterstate ? 'IGST' : 'CGST+SGST'}',
                      trailing: _rs(r.invoiceValue),
                      badge: r.isTaxInclusive ? 'INCL' : 'EXCL',
                    );
                  },
                  () => _b2bTable(loc),
                )
              : _salesFilter == 1
              ? _listOrEmpty(
                  report.b2csRows.isEmpty,
                  loc.gstNoB2cs,
                  report.b2csRows.length,
                  (i) {
                    final r = report.b2csRows[i];
                    return _card(
                      title:
                          '${loc.gstPosLabel} ${r.placeOfSupply} • ${r.rate.toStringAsFixed(0)}%',
                      subtitle:
                          '${r.invoiceCount} ${loc.gstInvoicesWord} • ${loc.gstTaxWord} ${_rs(r.totalTax)}',
                      trailing: _rs(r.invoiceValue),
                      badge: r.supplyType,
                    );
                  },
                  () => _b2csTable(loc),
                )
              : _listOrEmpty(
                  report.cdnRows.isEmpty,
                  loc.gstNoCreditNotes,
                  report.cdnRows.length,
                  (i) {
                    final r = report.cdnRows[i];
                    return _card(
                      title: 'CN-${r.invoiceNumber} • ${r.customerName}',
                      subtitle:
                          '${_dateFmt.format(r.noteDate)} • ${loc.gstTaxWord} ${_rs(r.totalTax)}',
                      trailing: '-${_rs(r.noteValue)}',
                      badge: r.isRegistered ? 'CDNR' : 'CDNUR',
                      trailingColor: AppTheme.error,
                    );
                  },
                  () => _creditNoteTable(loc),
                ),
        ),
      ],
    );
  }

  Widget _purchases(AppLocalizations loc) {
    return _listOrEmpty(
      report.purchaseRows.isEmpty && _otherPurchases.isEmpty,
      loc.gstNoPurchaseItc,
      report.purchaseRows.length + _otherPurchases.length,
      (i) {
        if (i >= report.purchaseRows.length) {
          final p = _otherPurchases[i - report.purchaseRows.length];
          return _card(
            title: p.supplierName,
            subtitle: [
              _dateFmt.format(p.date),
              if (p.gstCharged) '${loc.gstItcWord} ${_rs(p.itcPaise / 100)}',
            ].join(' • '),
            trailing: _rs(p.invoiceTotalPaise / 100),
            badge: p.isReturn ? loc.gstReturns : loc.gstWithoutGst,
            trailingColor: p.isReturn ? AppTheme.error : null,
          );
        }
        final p = report.purchaseRows[i];
        return _card(
          title: '${p.supplierName} • ${p.productName}',
          subtitle:
              '${_dateFmt.format(p.purchaseDate)} • GSTIN ${p.supplierGstin ?? loc.gstMissing}\n'
              '${loc.gstTaxableWord} ${_rs(p.taxableValue)} • ${loc.gstItcWord} ${_rs(p.totalTax)}',
          trailing: _rs(p.invoiceValue),
          badge: p.isTaxInclusive ? 'INCL' : 'EXCL',
        );
      },
      () => _purchaseTable(loc),
    );
  }

  Widget _hsn(AppLocalizations loc) {
    return _listOrEmpty(
      report.hsnRows.isEmpty,
      loc.gstNoHsn,
      report.hsnRows.length,
      (i) {
        final h = report.hsnRows[i];
        return _card(
          title: 'HSN ${h.hsnCode} • ${h.description}',
          subtitle:
              '${loc.gstQtyShort} ${h.totalQuantity.toStringAsFixed(2)} ${h.uqc} • ${loc.gstTaxableWord} ${_rs(h.taxableValue)}',
          trailing: _rs(h.totalValue),
          badge: h.uqc,
        );
      },
      () => _hsnTable(loc),
    );
  }

  // Desktop tables. Same rows and figures as the phone cards.

  static GstColumn _col(String label, int flex, {bool end = false}) =>
      (label: label, flex: flex, end: end);

  GstRegisterTable _billsTable(
    List<GstTallySaleLine> bills,
    AppLocalizations loc,
  ) {
    return GstRegisterTable(
      columns: [
        _col(loc.date, 14),
        _col(loc.customer, 26),
        _col('GST', 15),
        _col(loc.gstTaxableWord, 14, end: true),
        _col(loc.gstTaxWord, 13, end: true),
        _col(loc.total, 15, end: true),
      ],
      count: bills.length,
      row: (i) {
        final s = bills[i];
        return [
          GstCell(_dateFmt.format(s.date)),
          GstCell(
            s.customerName,
            caption: [
              s.invoiceNumber,
              if (s.isB2b) s.customerGstin!,
            ].join(' • '),
          ),
          GstCell(
            !s.gstCharged
                ? loc.gstWithoutGst
                : s.hasMixedRates
                ? loc.gstMixedRates
                : GstTallyPdfBuilder.saleRate(s),
            badge: true,
          ),
          GstCell(s.gstCharged ? _rs(s.taxablePaise / 100) : '—'),
          GstCell(s.gstCharged ? _rs(s.heads.totalGst) : '—'),
          GstCell(_rs(s.billPaise / 100), strong: true),
        ];
      },
    );
  }

  GstRegisterTable _b2bTable(AppLocalizations loc) => GstRegisterTable(
    columns: [
      _col(loc.date, 14),
      _col(loc.customer, 26),
      _col('GST', 15),
      _col(loc.gstTaxableWord, 14, end: true),
      _col(loc.gstTaxWord, 13, end: true),
      _col(loc.total, 15, end: true),
    ],
    count: report.b2bRows.length,
    row: (i) {
      final r = report.b2bRows[i];
      return [
        GstCell(_dateFmt.format(r.billDate)),
        GstCell(
          r.customerName,
          caption: '${r.invoiceNumber} • ${r.customerGstin}',
        ),
        GstCell(
          r.isInterstate ? 'IGST' : 'CGST+SGST',
          caption: r.isTaxInclusive ? 'INCL' : 'EXCL',
        ),
        GstCell(_rs(r.taxableValue)),
        GstCell(_rs(r.totalTax)),
        GstCell(_rs(r.invoiceValue), strong: true),
      ];
    },
  );

  GstRegisterTable _b2csTable(AppLocalizations loc) => GstRegisterTable(
    columns: [
      _col(loc.gstPosLabel, 20),
      _col('GST', 12),
      _col(loc.gstColType, 14),
      _col(loc.bills, 10, end: true),
      _col(loc.gstTaxableWord, 15, end: true),
      _col(loc.gstTaxWord, 14, end: true),
      _col(loc.total, 15, end: true),
    ],
    count: report.b2csRows.length,
    row: (i) {
      final r = report.b2csRows[i];
      return [
        GstCell(r.placeOfSupply),
        GstCell('${r.rate.toStringAsFixed(0)}%'),
        GstCell(r.supplyType, badge: true),
        GstCell('${r.invoiceCount}'),
        GstCell(_rs(r.taxableValue)),
        GstCell(_rs(r.totalTax)),
        GstCell(_rs(r.invoiceValue), strong: true),
      ];
    },
  );

  GstRegisterTable _creditNoteTable(AppLocalizations loc) => GstRegisterTable(
    columns: [
      _col(loc.date, 14),
      _col(loc.customer, 26),
      _col(loc.gstColType, 13),
      _col(loc.gstTaxableWord, 14, end: true),
      _col(loc.gstTaxWord, 13, end: true),
      _col(loc.total, 16, end: true),
    ],
    count: report.cdnRows.length,
    row: (i) {
      final r = report.cdnRows[i];
      return [
        GstCell(_dateFmt.format(r.noteDate)),
        GstCell(r.customerName, caption: 'CN-${r.invoiceNumber}'),
        GstCell(r.isRegistered ? 'CDNR' : 'CDNUR', badge: true),
        GstCell(_rs(r.taxableValue)),
        GstCell(_rs(r.totalTax)),
        GstCell('-${_rs(r.noteValue)}', strong: true, color: AppTheme.error),
      ];
    },
  );

  GstRegisterTable _purchaseTable(AppLocalizations loc) => GstRegisterTable(
    columns: [
      _col(loc.date, 14),
      _col(loc.supplier, 28),
      _col('GST', 15),
      _col(loc.gstTaxableWord, 14, end: true),
      _col(loc.gstItcWord, 13, end: true),
      _col(loc.total, 15, end: true),
    ],
    count: report.purchaseRows.length + _otherPurchases.length,
    row: (i) {
      if (i >= report.purchaseRows.length) {
        final p = _otherPurchases[i - report.purchaseRows.length];
        return [
          GstCell(_dateFmt.format(p.date)),
          GstCell(p.supplierName),
          GstCell(
            p.isReturn ? loc.gstReturns : loc.gstWithoutGst,
            badge: true,
          ),
          GstCell(p.gstCharged ? _rs(p.taxablePaise / 100) : '—'),
          GstCell(p.gstCharged ? _rs(p.itcPaise / 100) : '—'),
          GstCell(
            _rs(p.invoiceTotalPaise / 100),
            strong: true,
            color: p.isReturn ? AppTheme.error : null,
          ),
        ];
      }
      final p = report.purchaseRows[i];
      return [
        GstCell(_dateFmt.format(p.purchaseDate)),
        GstCell(
          '${p.supplierName} • ${p.productName}',
          caption: 'GSTIN ${p.supplierGstin ?? loc.gstMissing}',
        ),
        GstCell(p.isTaxInclusive ? 'INCL' : 'EXCL', badge: true),
        GstCell(_rs(p.taxableValue)),
        GstCell(_rs(p.totalTax)),
        GstCell(_rs(p.invoiceValue), strong: true),
      ];
    },
  );

  GstRegisterTable _hsnTable(AppLocalizations loc) => GstRegisterTable(
    columns: [
      _col('HSN', 13),
      _col(loc.description, 26),
      _col(loc.gstQtyShort, 14, end: true),
      _col(loc.gstTaxableWord, 15, end: true),
      _col(loc.gstTaxWord, 13, end: true),
      _col(loc.total, 15, end: true),
    ],
    count: report.hsnRows.length,
    row: (i) {
      final h = report.hsnRows[i];
      return [
        GstCell(h.hsnCode),
        GstCell(h.description),
        GstCell('${h.totalQuantity.toStringAsFixed(2)} ${h.uqc}'),
        GstCell(_rs(h.taxableValue)),
        GstCell(_rs(h.totalTax)),
        GstCell(_rs(h.totalValue), strong: true),
      ];
    },
  );

  Widget _filterChip(int idx, String label) {
    final active = _salesFilter == idx;
    return GestureDetector(
      onTap: () => setState(() => _salesFilter = idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.action(context) : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? AppColors.action(context)
                : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? AppTheme.white : AppColors.secondaryText(context),
          ),
        ),
      ),
    );
  }

  Widget _listOrEmpty(
    bool empty,
    String emptyMsg,
    int count,
    Widget Function(int) builder,
    GstRegisterTable Function() table,
  ) {
    if (empty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 36,
                color: AppColors.secondaryText(context),
              ),
              const SizedBox(height: 10),
              Text(
                emptyMsg,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_desktop) return table();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
      itemCount: count,
      itemBuilder: (_, i) => builder(i),
    );
  }

  Widget _card({
    required String title,
    required String subtitle,
    required String trailing,
    required String badge,
    Color? trailingColor,
  }) {
    final accent = AppColors.actionBright(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.primaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.8,
                    height: 1.35,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                trailing,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: trailingColor ?? AppColors.primaryText(context),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
