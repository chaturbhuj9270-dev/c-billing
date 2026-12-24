import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/printing/indic_pdf_text.dart';
import '../../../../core/printing/report_branding_footer.dart';
import '../../domain/gst_ca_workings.dart';
import '../../domain/gst_tally_models.dart';

/// "GST Report - Shop Summary" A4 PDF for the shop owner and CA,
/// rendered from [GstTallyReport] (read-only; no Drift/Firestore/ledger access).
/// Devanagari shop/party names (Gboard Marathi) are drawn via [IndicPdfTextCache].
class GstTallyPdfBuilder {
  GstTallyPdfBuilder._();

  /// Set for the duration of [build] so register tables can render Marathi.
  static IndicPdfTextCache? _activeIndic;

  static const String title = 'GST Report - Shop Summary';
  static const String subtitle =
      'Tally-style summary for the shop owner and the CA';

  static const String section1 = '1. OUTPUT TAX - GST collected on your sales';
  static const String section2 =
      '2. INPUT TAX CREDIT (ITC) - GST you paid on purchases and expenses';
  static const String section3 = '3. NET GST PAYABLE - after using your ITC';
  static const String section4 = '4. PROFIT SNAPSHOT - for the period';
  static const String section5 = '5. SALARY SUMMARY - for the period';
  static const String section6 = '6. GST SET-OFF WORKING - for your CA';
  static const String annexureTitle = 'Annexure - Registers for the period';
  static const String registerSales = 'A. Sales register';
  static const String registerPurchases = 'B. Purchase register';
  static const String registerExpenses = 'C. Expenses register';
  static const String registerSalary = 'D. Salary register (payroll)';

  static const List<String> notes = [
    'Salary has no GST. It is a cost that reduces profit (income tax), and there is no ITC on salary.',
    'GST rates now: 0%, 5%, 18% and 40% (GST 2.0 from 22 Sep 2025).',
    'ITC is not claimed where Claim ITC = No (blocked credits such as staff food). Expense GST is split 50:50 CGST/SGST (same state).',
    'Rent attracts GST only if the landlord is GST registered. Composition dealers file CMP-08 and do not use this report.',
    'Due date is for monthly GSTR-3B filers. This is a guide, not tax advice - confirm with your CA.',
  ];

  static final PdfColor _navy = PdfColor.fromHex('#1F3A5F');
  static final PdfColor _green = PdfColor.fromHex('#E2F1E4');
  static final PdfColor _altRow = PdfColor.fromHex('#FAFBFC');
  static final PdfColor _border = PdfColor.fromHex('#C9CED6');
  static const PdfColor _muted = PdfColors.grey700;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Indian digit grouping with 2 decimals, e.g. 20700000 paise -> "2,07,000.00".
  static String formatPaise(int paise) {
    final negative = paise < 0;
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final fraction = (abs % 100).toString().padLeft(2, '0');
    final digits = rupees.toString();
    String grouped;
    if (digits.length <= 3) {
      grouped = digits;
    } else {
      final last3 = digits.substring(digits.length - 3);
      var rest = digits.substring(0, digits.length - 3);
      final parts = <String>[];
      while (rest.length > 2) {
        parts.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) parts.insert(0, rest);
      grouped = '${parts.join(',')},$last3';
    }
    return '${negative ? '-' : ''}$grouped.$fraction';
  }

  /// dd-MMM-yyyy (e.g. 20-Jan-2027).
  static String formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${_months[d.month - 1]}-${d.year}';

  /// dd-MMM-yy (e.g. 02-Dec-26) for register rows.
  static String formatShortDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-${_months[d.month - 1]}-'
      '${(d.year % 100).toString().padLeft(2, '0')}';

  static String formatRate(double rate) => rate == rate.roundToDouble()
      ? '${rate.toInt()}%'
      : '${rate.toStringAsFixed(2)}%';

  /// GSTR-1 is due on the 11th of the month after the period.
  static DateTime gstr1DueDate(GstTallyReport r) =>
      DateTime(r.to.year, r.to.month + 1, 11);

  /// "No GST" for a bill saved without GST; "Mixed" when its items have
  /// different rates (the split is in the rate and HSN tables).
  static String saleRate(GstTallySaleLine s) => !s.gstCharged
      ? 'No GST'
      : s.hasMixedRates
      ? 'Mixed'
      : formatRate(s.taxParts.first.ratePercent);

  static String purchaseType(GstTallyPurchaseLine p) => p.isReturn
      ? 'Returned'
      : p.isInterstate
      ? 'Other State'
      : 'Same State';

  static String purchaseRate(GstTallyPurchaseLine p) =>
      p.gstCharged ? formatRate(p.ratePercent) : 'No GST';

  /// Rows of section 1: GST sales, then what was billed without GST.
  static List<(String, MoneyHeads)> outputRows(GstTallyReport r) {
    if (r.nonGstSales.isEmpty) {
      return [('Sales (outward supplies)', r.outputTax)];
    }
    final without = MoneyHeads(taxablePaise: r.income.nonGstSalesPaise);
    return [
      ('Sales (outward supplies) with GST', r.outputTax),
      ('Sales billed without GST', without),
      ('Total sales', r.outputTax + without),
    ];
  }

  /// Rows of section 4 before the costs.
  static List<(String, int)> incomeRows(GstTallyReport r) => [
    ('Sales (excluding GST)', r.income.gstSalesPaise),
    if (r.income.nonGstSalesPaise != 0)
      ('Add: Sales billed without GST', r.income.nonGstSalesPaise),
    if (r.income.otherChargesPaise != 0)
      (
        'Add: Other charges collected and round off',
        r.income.otherChargesPaise,
      ),
  ];

  /// Totals under the sales register: GST bills, bills without GST, all.
  static List<(String, List<GstTallySaleLine>)> saleTotals(GstTallyReport r) =>
      [
        if (!r.isComposition && r.nonGstSales.isNotEmpty) ...[
          ('With GST', r.sales),
          ('Without GST', r.nonGstSales),
        ],
        ('Total', r.allSales),
      ];

  /// ITC used per output head (output tax minus cash payable), as shown in
  /// section 3. Totals equal the credit-head ITC used.
  static MoneyHeads itcUsedAgainstOutput(GstTallyReport r) => MoneyHeads(
    cgstPaise: r.outputTax.cgstPaise - r.netPayable.cgstPaise,
    sgstPaise: r.outputTax.sgstPaise - r.netPayable.sgstPaise,
    igstPaise: r.outputTax.igstPaise - r.netPayable.igstPaise,
  );

  static String returnLabel(GstTallyReport r) => r.isComposition
      ? 'CMP-08 (quarterly, composition dealer)'
      : 'GSTR-3B (monthly, regular dealer)';

  /// [rupeeFont] must contain U+20B9; without it amounts use "Rs." because the
  /// built-in Helvetica has no rupee glyph.
  static Future<Uint8List> build(
    GstTallyReport report, {
    pw.Font? rupeeFont,
  }) async {
    final rs = rupeeFont != null ? '\u20B9' : 'Rs.';
    String money(int paise) => '$rs ${formatPaise(paise)}';
    final n = formatPaise;
    await ReportBrandingFooter.ensureLogoLoaded();

    final doc = pw.Document(
      title: title,
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        fontFallback: [?rupeeFont],
      ),
    );

    final shop = report.shopName.trim().isEmpty
        ? 'My Shop'
        : report.shopName.trim();
    final gstin = (report.shopGstin ?? '').trim().isEmpty
        ? '(enter your GSTIN)'
        : report.shopGstin!.trim();
    final periodText = '${formatDate(report.from)} to ${formatDate(report.to)}';

    final indic = IndicPdfTextCache();
    await indic.warm(
      [
        shop,
        // Meta row paints the full composite; warm it so Marathi shop names
        // do not fall through to Helvetica / strip in Expanded cells.
        'Shop name: $shop',
        for (final s in report.allSales) ...[
          s.customerName,
          for (final p in s.parts) ...[p.description, p.unit],
        ],
        for (final p in report.allPurchases) p.supplierName,
        for (final e in report.expenses) ...[e.category, e.description],
        for (final s in report.salaries) s.employeeName,
      ],
      fontSize: 8,
      fontSizes: const [8, 9.5, 11],
    );
    _activeIndic = indic;

    const metaStyle = pw.TextStyle(fontSize: 9.5);
    final sectionBarStyle = pw.TextStyle(
      fontSize: 11,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
    );

    pw.Widget sectionBar(String text) => pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      color: _navy,
      child: pw.Text(text, style: sectionBarStyle),
    );

    pw.Widget section(String text, pw.Widget table) =>
        _keepTogether(pw.Column(children: [sectionBar(text), table]));

    pw.Widget emptyNote(String text) => pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.5),
      ),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 8.5, color: _muted),
      ),
    );

    final usedAgainst = itcUsedAgainstOutput(report);
    final o = report.outputTax;
    final pay = report.netPayable;
    final cf = report.carryForward;

    final content = <pw.Widget>[
      pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 20,
          fontWeight: pw.FontWeight.bold,
          color: _navy,
        ),
      ),
      pw.SizedBox(height: 2),
      pw.Text(
        subtitle,
        style: const pw.TextStyle(fontSize: 8.5, color: _muted),
      ),
      pw.SizedBox(height: 8),
      _metaRow('Shop name: $shop', 'GSTIN: $gstin', metaStyle),
      pw.SizedBox(height: 4),
      _metaRow(
        'Period: $periodText',
        'Return: ${returnLabel(report)}',
        metaStyle,
      ),
      pw.SizedBox(height: 10),
      _highlightBox(report, money),
    ];

    final points = GstCaWorkings.points(report, money: money);
    if (points.isNotEmpty) {
      content.addAll([
        pw.SizedBox(height: 8),
        _keepTogether(_pointsBox(points)),
      ]);
    }

    // The CA tables share their rows with the Excel file.
    pw.Widget caTable(GstReportTable t) {
      final table = _table(
        headers: t.headers,
        widths: {
          for (final (i, w) in t.widths.indexed) i: pw.FlexColumnWidth(w),
        },
        rows: [
          for (final row in t.rows)
            [for (final c in row) c is int ? n(c) : '$c'],
        ],
        highlightRows: t.highlightRows,
        leftAligned: t.leftAligned,
        fontSize: t.headers.length > 7 ? 7.5 : 8.5,
      );
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          table,
          if (t.footnote != null)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2),
              child: pw.Text(
                t.footnote!,
                style: const pw.TextStyle(fontSize: 7.5, color: _muted),
              ),
            ),
        ],
      );
    }

    if (!report.isComposition) {
      final taxHeaders = [
        'Particulars',
        'Taxable Value ($rs)',
        'CGST',
        'SGST',
        'IGST',
        'Total GST',
      ];
      const taxWidths = {
        0: pw.FlexColumnWidth(3.4),
        1: pw.FlexColumnWidth(1.6),
        2: pw.FlexColumnWidth(1.3),
        3: pw.FlexColumnWidth(1.3),
        4: pw.FlexColumnWidth(1.3),
        5: pw.FlexColumnWidth(1.3),
      };
      List<String> headsRow(String label, MoneyHeads m) => [
        label,
        n(m.taxablePaise),
        n(m.cgstPaise),
        n(m.sgstPaise),
        n(m.igstPaise),
        n(m.totalGstPaise),
      ];

      content.addAll([
        section(
          section1,
          _table(
            headers: taxHeaders,
            widths: taxWidths,
            rows: [
              for (final (label, heads) in outputRows(report))
                headsRow(label, heads),
            ],
            highlightRows: report.nonGstSales.isEmpty ? const {} : const {2},
          ),
        ),
        section(
          section2,
          _table(
            headers: taxHeaders,
            widths: taxWidths,
            rows: [
              headsRow('Purchases (Claim ITC = Yes)', report.purchaseItc),
              headsRow('Expenses (Claim ITC = Yes)', report.expenseItc),
              headsRow('Total ITC available', report.totalItc),
            ],
            highlightRows: const {2},
          ),
        ),
        section(
          section3,
          _table(
            headers: const ['Particulars', 'CGST', 'SGST', 'IGST', 'Total GST'],
            widths: const {
              0: pw.FlexColumnWidth(5.0),
              1: pw.FlexColumnWidth(1.3),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.3),
              4: pw.FlexColumnWidth(1.3),
            },
            rows: [
              [
                'Output tax (from 1)',
                n(o.cgstPaise),
                n(o.sgstPaise),
                n(o.igstPaise),
                n(o.totalGstPaise),
              ],
              [
                'Less: ITC used',
                n(usedAgainst.cgstPaise),
                n(usedAgainst.sgstPaise),
                n(usedAgainst.igstPaise),
                n(usedAgainst.totalGstPaise),
              ],
              [
                'NET GST TO PAY IN CASH',
                n(pay.cgstPaise),
                n(pay.sgstPaise),
                n(pay.igstPaise),
                n(pay.totalGstPaise),
              ],
              [
                'ITC balance carried forward',
                n(cf.cgstPaise),
                n(cf.sgstPaise),
                n(cf.igstPaise),
                n(cf.totalGstPaise),
              ],
            ],
            highlightRows: const {2},
          ),
        ),
        section(
          section4,
          _amountTable(
            rs: rs,
            rows: [
              for (final (label, paise) in incomeRows(report))
                [label, n(paise)],
              [
                'Less: Purchases (stock cost, incl. GST not claimed)',
                n(report.purchaseCostPaise),
              ],
              [
                'Less: Expenses - rent, electricity etc. (incl. GST not claimed)',
                n(report.expenseCostPaise),
              ],
              ['Less: Employee salary (gross)', n(report.grossSalaryPaise)],
              ['Less: Employer PF and ESI', n(report.employerPfEsiPaise)],
              ['NET PROFIT (before income tax)', n(report.netProfitPaise)],
              [
                'Profit % of sales',
                '${report.profitPercentOfSales.toStringAsFixed(1)}%',
              ],
            ],
            highlightRows: {incomeRows(report).length + 4},
          ),
        ),
        section(
          section5,
          _amountTable(
            rs: rs,
            rows: [
              ['Gross salary', n(report.grossSalaryPaise)],
              [
                'Less: PF, ESI and TDS deducted from employees',
                n(report.employeeDeductionsPaise),
              ],
              ['Net pay to employees', n(report.netPayPaise)],
              [
                'Employer PF and ESI contribution',
                n(report.employerPfEsiPaise),
              ],
              ['Total salary cost to shop', n(report.salaryCostToShopPaise)],
              ['Employee salary entries', '${report.salaryEntryCount}'],
            ],
            highlightRows: const {4},
          ),
        ),
        section(
          section6,
          _amountTable(
            rs: rs,
            firstHeader: 'Step',
            rows: [
              for (final s in report.setOffSteps) [s.label, n(s.amountPaise)],
            ],
          ),
        ),
      ]);
    }

    for (final t in GstCaWorkings.tables(report, rate: formatRate)) {
      if (t.rows.length <= 20) {
        content.add(section(t.title, caTable(t)));
      } else {
        // A long HSN list must be able to continue on the next page.
        content.addAll([
          sectionBar(t.title),
          ...(caTable(t) as pw.Column).children,
        ]);
      }
    }

    content.addAll([
      pw.SizedBox(height: 16),
      pw.Text(
        annexureTitle,
        style: pw.TextStyle(
          fontSize: 16,
          fontWeight: pw.FontWeight.bold,
          color: _navy,
        ),
      ),
      ..._salesRegister(report, rs, sectionBar, emptyNote),
      ..._purchaseRegister(report, rs, sectionBar, emptyNote),
      ..._expenseRegister(report, rs, sectionBar, emptyNote),
      ..._salaryRegister(report, rs, sectionBar, emptyNote),
      pw.SizedBox(height: 12),
      _keepTogether(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Notes',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            for (final line in notes)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 1.5),
                child: pw.Text(
                  '- $line',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
          ],
        ),
      ),
    ]);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 26),
        header: (ctx) =>
            ReportBrandingFooter.withTopRightMark(pw.SizedBox(height: 0)),
        footer: (ctx) => ReportBrandingFooter.below(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    'GST Report - $shop | Period $periodText | A guide, not tax advice',
                    style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                  ),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                  style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                ),
              ],
            ),
          ),
        ),
        build: (_) => content,
      ),
    );

    try {
      return await doc.save();
    } finally {
      _activeIndic = null;
    }
  }

  /// MultiPage splits vertical Flex/Container children across pages; a
  /// horizontal Row cannot span, so short blocks stay on one page.
  static pw.Widget _keepTogether(pw.Widget child) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [pw.Expanded(child: child)],
  );

  static pw.Widget _metaRow(String left, String right, pw.TextStyle style) {
    final indic = _activeIndic;
    pw.Widget side(String text) => indic == null
        ? pw.Text(text, style: style)
        : indic.text(text, style: style);
    return pw.Row(
      children: [
        pw.Expanded(child: side(left)),
        pw.Expanded(child: side(right)),
      ],
    );
  }

  static pw.Widget _highlightBox(
    GstTallyReport report,
    String Function(int paise) money,
  ) {
    final labelStyle = pw.TextStyle(
      fontSize: 11,
      fontWeight: pw.FontWeight.bold,
      color: _navy,
    );
    const lineStyle = pw.TextStyle(fontSize: 9);

    final children = report.isComposition
        ? <pw.Widget>[
            pw.Text('COMPOSITION DEALER', style: labelStyle),
            pw.SizedBox(height: 4),
            pw.Text(
              report.compositionNote ??
                  'Composition dealers file CMP-08 quarterly and do not use this GSTR-3B style report.',
              style: lineStyle,
            ),
          ]
        : <pw.Widget>[
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text('GST TO PAY IN CASH', style: labelStyle),
                pw.Text(
                  money(report.netPayable.totalGstPaise),
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            for (final (label, value) in [
              (
                'CGST + SGST + IGST to pay',
                '${money(report.netPayable.cgstPaise)} + '
                    '${money(report.netPayable.sgstPaise)} + '
                    '${money(report.netPayable.igstPaise)}',
              ),
              ('File GSTR-3B and pay by', formatDate(report.gstr3bDueDate)),
              ('File GSTR-1 by', formatDate(gstr1DueDate(report))),
              ('Total sales in this period', money(report.totalSalesPaise)),
              ('GST collected on sales', money(report.outputTax.totalGstPaise)),
              (
                'Less: ITC used',
                money(itcUsedAgainstOutput(report).totalGstPaise),
              ),
            ])
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(label, style: lineStyle),
                    pw.Text(value, style: lineStyle),
                  ],
                ),
              ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('ITC balance carried forward', style: lineStyle),
                pw.Text(
                  money(report.carryForward.totalGstPaise),
                  style: lineStyle,
                ),
              ],
            ),
          ];

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: pw.BoxDecoration(
        color: _green,
        border: pw.Border.all(color: _navy, width: 1.2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  static pw.Widget _pointsBox(List<String> points) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.fromLTRB(10, 7, 10, 6),
    decoration: pw.BoxDecoration(
      color: PdfColor.fromHex('#FFF6E0'),
      border: pw.Border.all(color: PdfColor.fromHex('#D9A021'), width: 1),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          GstCaWorkings.pointsTitle,
          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 3),
        for (final (i, p) in points.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text(
              '${i + 1}. $p',
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ),
      ],
    ),
  );

  static pw.Widget _amountTable({
    required String rs,
    required List<List<String>> rows,
    String firstHeader = 'Particulars',
    Set<int> highlightRows = const {},
  }) => _table(
    headers: [firstHeader, 'Amount ($rs)'],
    widths: const {0: pw.FlexColumnWidth(7), 1: pw.FlexColumnWidth(2.6)},
    rows: rows,
    highlightRows: highlightRows,
  );

  static pw.Widget _table({
    required List<String> headers,
    required Map<int, pw.TableColumnWidth> widths,
    required List<List<String>> rows,
    Set<int> highlightRows = const {},
    Set<int> leftAligned = const {0},
    double fontSize = 8.5,
  }) {
    final indic = _activeIndic;
    pw.Widget cell(
      String text,
      int col, {
      bool bold = false,
      bool header = false,
    }) {
      final style = pw.TextStyle(
        fontSize: fontSize,
        fontWeight: bold || header ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: header ? PdfColors.white : PdfColors.black,
      );
      final align = leftAligned.contains(col)
          ? pw.TextAlign.left
          : pw.TextAlign.right;
      final child = indic == null || header
          ? pw.Text(text, textAlign: align, style: style)
          : indic.text(text, textAlign: align, style: style);
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.6),
        child: child,
      );
    }

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      columnWidths: widths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: _navy),
          children: [
            for (var c = 0; c < headers.length; c++)
              cell(headers[c], c, header: true),
          ],
        ),
        for (var r = 0; r < rows.length; r++)
          pw.TableRow(
            decoration: highlightRows.contains(r)
                ? pw.BoxDecoration(color: _green)
                : (r.isOdd ? pw.BoxDecoration(color: _altRow) : null),
            children: [
              for (var c = 0; c < rows[r].length; c++)
                cell(rows[r][c], c, bold: highlightRows.contains(r)),
            ],
          ),
      ],
    );
  }

  static List<pw.Widget> _salesRegister(
    GstTallyReport r,
    String rs,
    pw.Widget Function(String) bar,
    pw.Widget Function(String) empty,
  ) {
    final sales = r.allSales;
    if (sales.isEmpty) {
      return [bar(registerSales), empty('No sales in this period.')];
    }
    // Only shown when a bill has such amounts, so each row still adds up.
    final showOther = sales.any((s) => s.billPaise != s.totalPaise);
    int sum(List<GstTallySaleLine> l, int Function(GstTallySaleLine) f) =>
        l.fold(0, (t, s) => t + f(s));
    final totals = saleTotals(r);
    final rows = <List<String>>[
      for (final s in sales)
        [
          formatShortDate(s.date),
          s.invoiceNumber,
          s.isB2b
              ? '${s.customerName}\nGSTIN ${s.customerGstin}'
              : s.customerName,
          s.isInterstate ? 'Other State' : 'Same State',
          formatPaise(s.taxablePaise),
          saleRate(s),
          formatPaise(s.cgstPaise),
          formatPaise(s.sgstPaise),
          formatPaise(s.igstPaise),
          if (showOther) formatPaise(s.billPaise - s.totalPaise),
          formatPaise(s.billPaise),
        ],
      for (final (label, l) in totals)
        [
          label,
          '${l.length} bills',
          '',
          '',
          formatPaise(sum(l, (s) => s.taxablePaise)),
          '',
          formatPaise(sum(l, (s) => s.cgstPaise)),
          formatPaise(sum(l, (s) => s.sgstPaise)),
          formatPaise(sum(l, (s) => s.igstPaise)),
          if (showOther) formatPaise(sum(l, (s) => s.billPaise - s.totalPaise)),
          formatPaise(sum(l, (s) => s.billPaise)),
        ],
    ];
    return [
      bar(registerSales),
      _table(
        headers: [
          'Date',
          'Invoice',
          'Customer',
          'Type',
          'Taxable ($rs)',
          'Rate',
          'CGST',
          'SGST',
          'IGST',
          if (showOther) 'Other',
          'Total ($rs)',
        ],
        widths: {
          0: const pw.FlexColumnWidth(1.3),
          1: const pw.FlexColumnWidth(1.3),
          2: const pw.FlexColumnWidth(2.0),
          3: const pw.FlexColumnWidth(1.0),
          4: const pw.FlexColumnWidth(1.5),
          5: const pw.FlexColumnWidth(0.95),
          6: const pw.FlexColumnWidth(1.2),
          7: const pw.FlexColumnWidth(1.2),
          8: const pw.FlexColumnWidth(1.2),
          9: pw.FlexColumnWidth(showOther ? 1.1 : 1.5),
          if (showOther) 10: const pw.FlexColumnWidth(1.5),
        },
        rows: rows,
        highlightRows: {for (var i = sales.length; i < rows.length; i++) i},
        leftAligned: const {0, 1, 2, 3},
        fontSize: showOther ? 7 : 7.5,
      ),
    ];
  }

  static List<pw.Widget> _purchaseRegister(
    GstTallyReport r,
    String rs,
    pw.Widget Function(String) bar,
    pw.Widget Function(String) empty,
  ) {
    final purchases = r.allPurchases;
    if (purchases.isEmpty) {
      return [bar(registerPurchases), empty('No purchases in this period.')];
    }
    int sum(int Function(GstTallyPurchaseLine) f) =>
        purchases.fold(0, (t, p) => t + f(p));
    return [
      bar(registerPurchases),
      _table(
        headers: [
          'Date',
          'Bill',
          'Supplier',
          'Type',
          'Taxable ($rs)',
          'Rate',
          'CGST',
          'SGST',
          'IGST',
          'Total ($rs)',
          'ITC?',
        ],
        widths: const {
          0: pw.FlexColumnWidth(1.3),
          1: pw.FlexColumnWidth(1.0),
          2: pw.FlexColumnWidth(2.1),
          3: pw.FlexColumnWidth(1.15),
          4: pw.FlexColumnWidth(1.5),
          5: pw.FlexColumnWidth(0.95),
          6: pw.FlexColumnWidth(1.2),
          7: pw.FlexColumnWidth(1.2),
          8: pw.FlexColumnWidth(1.2),
          9: pw.FlexColumnWidth(1.5),
          10: pw.FlexColumnWidth(0.65),
        },
        rows: [
          for (final p in purchases)
            [
              formatShortDate(p.date),
              // Record ids are long; the last characters are enough to find it.
              p.billNumber.length > 10
                  ? p.billNumber.substring(p.billNumber.length - 6)
                  : p.billNumber,
              (p.supplierGstin ?? '').isEmpty
                  ? p.supplierName
                  : '${p.supplierName}\nGSTIN ${p.supplierGstin}',
              purchaseType(p),
              formatPaise(p.taxablePaise),
              purchaseRate(p),
              formatPaise(p.cgstPaise),
              formatPaise(p.sgstPaise),
              formatPaise(p.igstPaise),
              formatPaise(p.invoiceTotalPaise),
              p.claimItc ? 'Yes' : 'No',
            ],
          [
            'Total',
            '',
            '',
            '',
            formatPaise(sum((p) => p.taxablePaise)),
            '',
            formatPaise(sum((p) => p.cgstPaise)),
            formatPaise(sum((p) => p.sgstPaise)),
            formatPaise(sum((p) => p.igstPaise)),
            formatPaise(sum((p) => p.invoiceTotalPaise)),
            '',
          ],
        ],
        highlightRows: {purchases.length},
        leftAligned: const {0, 1, 2, 3},
        fontSize: 7.5,
      ),
    ];
  }

  static List<pw.Widget> _expenseRegister(
    GstTallyReport r,
    String rs,
    pw.Widget Function(String) bar,
    pw.Widget Function(String) empty,
  ) {
    if (r.expenses.isEmpty) {
      return [bar(registerExpenses), empty('No expenses in this period.')];
    }
    return [
      bar(registerExpenses),
      _table(
        headers: [
          'Date',
          'Category',
          'Description',
          'Amount ($rs)',
          'Rate',
          'GST paid',
          'Total ($rs)',
          'ITC?',
        ],
        widths: const {
          0: pw.FlexColumnWidth(1.25),
          1: pw.FlexColumnWidth(1.8),
          2: pw.FlexColumnWidth(2.6),
          3: pw.FlexColumnWidth(1.5),
          4: pw.FlexColumnWidth(0.8),
          5: pw.FlexColumnWidth(1.3),
          6: pw.FlexColumnWidth(1.5),
          7: pw.FlexColumnWidth(0.8),
        },
        rows: [
          for (final e in r.expenses)
            [
              formatShortDate(e.date),
              e.category,
              e.description,
              formatPaise(e.amountPaise),
              formatRate(e.ratePercent),
              formatPaise(e.gstPaise),
              formatPaise(e.totalPaidPaise),
              e.claimItc ? 'Yes' : 'No',
            ],
          [
            'Total',
            '',
            '',
            formatPaise(r.expenses.fold(0, (t, e) => t + e.amountPaise)),
            '',
            formatPaise(r.expenses.fold(0, (t, e) => t + e.gstPaise)),
            formatPaise(r.expenses.fold(0, (t, e) => t + e.totalPaidPaise)),
            '',
          ],
        ],
        highlightRows: {r.expenses.length},
        leftAligned: const {0, 1, 2},
        fontSize: 7.5,
      ),
    ];
  }

  static List<pw.Widget> _salaryRegister(
    GstTallyReport r,
    String rs,
    pw.Widget Function(String) bar,
    pw.Widget Function(String) empty,
  ) {
    if (r.salaries.isEmpty) {
      return [bar(registerSalary), empty('No salary entries in this period.')];
    }
    var gross = 0, pf = 0, esi = 0, tds = 0, net = 0, employer = 0, cost = 0;
    final rows = <List<String>>[];
    for (final s in r.salaries) {
      gross += s.grossPaise;
      pf += s.employeePfPaise;
      esi += s.employeeEsiPaise;
      tds += s.tdsPaise;
      net += s.netPayPaise;
      employer += s.employerCostPaise;
      cost += s.costToShopPaise;
      rows.add([
        s.monthLabel,
        s.employeeName,
        formatPaise(s.grossPaise),
        formatPaise(s.employeePfPaise),
        formatPaise(s.employeeEsiPaise),
        formatPaise(s.tdsPaise),
        formatPaise(s.netPayPaise),
        formatPaise(s.employerCostPaise),
        formatPaise(s.costToShopPaise),
      ]);
    }
    rows.add([
      'Total',
      '',
      formatPaise(gross),
      formatPaise(pf),
      formatPaise(esi),
      formatPaise(tds),
      formatPaise(net),
      formatPaise(employer),
      formatPaise(cost),
    ]);
    return [
      bar(registerSalary),
      _table(
        headers: [
          'Month',
          'Employee',
          'Gross ($rs)',
          'PF (emp)',
          'ESI (emp)',
          'TDS',
          'Net pay ($rs)',
          'Employer PF+ESI',
          'Cost to shop ($rs)',
        ],
        widths: const {
          0: pw.FlexColumnWidth(1.2),
          1: pw.FlexColumnWidth(2.0),
          2: pw.FlexColumnWidth(1.4),
          3: pw.FlexColumnWidth(1.2),
          4: pw.FlexColumnWidth(1.1),
          5: pw.FlexColumnWidth(1.0),
          6: pw.FlexColumnWidth(1.4),
          7: pw.FlexColumnWidth(1.4),
          8: pw.FlexColumnWidth(1.5),
        },
        rows: rows,
        highlightRows: {rows.length - 1},
        leftAligned: const {0, 1},
        fontSize: 7.5,
      ),
    ];
  }
}
