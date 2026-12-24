import '../../../core/gst/gst_utils.dart';
import 'gst_summary_engine.dart';
import 'gst_tally_models.dart';

/// One ready-made table of the shop summary. The PDF and the Excel file draw
/// the same tables, so their figures cannot differ. Int cells are paise.
class GstReportTable {
  final String title;
  final List<String> headers;
  final List<List<Object>> rows;
  final Set<int> highlightRows;
  final Set<int> leftAligned;

  /// Relative column widths (PDF).
  final List<double> widths;
  final String? footnote;

  const GstReportTable({
    required this.title,
    required this.headers,
    required this.rows,
    required this.widths,
    this.highlightRows = const {},
    this.leftAligned = const {0},
    this.footnote,
  });
}

/// The workings a CA would otherwise do by hand from the registers: does the
/// total match the bills, tax by rate, return tables and HSN. Read-only.
abstract final class GstCaWorkings {
  static const String checkTitle =
      '7. SALES CHECK - every bill of the period is counted';
  static const String rateTitle = '8. SALES BY GST RATE';
  static const String gstr3bTitle = '9. GSTR-3B WORKING - ready to fill';
  static const String gstr1Title = '10. GSTR-1 WORKING - ready to fill';
  static const String hsnTitle = '11. HSN SUMMARY (GSTR-1 table 12)';
  static const String monthTitle = '12. MONTH BY MONTH - tax and credit';
  static const String compositionTitle = 'CMP-08 WORKING - composition dealer';
  static const String pointsTitle = 'CHECK BEFORE FILING';

  static List<GstReportTable> tables(
    GstTallyReport r, {
    required String Function(double) rate,
  }) => r.isComposition
      ? [_composition(r)]
      : [
          _salesCheck(r),
          _byRate(r, rate),
          _gstr3b(r),
          _gstr1(r),
          if (_hsnRows(r).isNotEmpty) _hsn(r, rate),
          if (r.monthlySetOff.length > 1) _months(r),
        ];

  /// Plain-language points that need the owner or the CA.
  static List<String> points(
    GstTallyReport r, {
    required String Function(int paise) money,
  }) {
    if (r.isComposition) return const [];
    final noHsn = {
      for (final s in r.sales)
        for (final p in s.parts)
          if (p.hsnCode.isEmpty) p.description,
    }.length;
    final riskyCredit = r.purchases
        .where(
          (p) =>
              p.claimItc &&
              !p.isReturn &&
              !GstUtils.isValidGstinFormat(p.supplierGstin),
        )
        .toList();
    final goodsWithoutGst = r.nonGstPurchases.where((p) => !p.isReturn).length;
    return [
      if (!GstUtils.isValidGstinFormat(r.shopGstin))
        'Shop GSTIN is missing or not valid. Add it in Shop Details.',
      if (r.nonGstSales.isNotEmpty)
        '${r.nonGstSales.length} sale bill(s) worth ${money(r.nonGstSalesPaise)} were saved without GST. '
            'No tax is counted on them here. If these goods are taxable, GST is still due - confirm with your CA.',
      if (noHsn > 0) '$noHsn product(s) sold with GST have no HSN code.',
      if (riskyCredit.isNotEmpty)
        '${riskyCredit.length} purchase(s) with credit of '
            '${money(riskyCredit.fold(0, (t, p) => t + p.itcPaise))} have no valid supplier GSTIN. '
            'Match them with GSTR-2B before claiming.',
      if (goodsWithoutGst > 0)
        '$goodsWithoutGst purchase(s) were entered without GST, so no credit is taken on them.',
      if (r.unmatchedPurchaseReturns > 0)
        '${r.unmatchedPurchaseReturns} purchase return(s) belong to purchases outside this period. '
            'Their credit is not reversed here.',
    ];
  }

  static List<Object> _heads(MoneyHeads m) => [
    m.taxablePaise,
    m.cgstPaise,
    m.sgstPaise,
    m.igstPaise,
  ];

  static MoneyHeads _sum(Iterable<MoneyHeads> all) =>
      all.fold(const MoneyHeads(), (a, b) => a + b);

  static bool _taxed(GstTallyTaxPart p) =>
      p.ratePercent > 0 || p.heads.totalGstPaise > 0;

  static GstReportTable _salesCheck(GstTallyReport r) {
    final o = r.outputTax;
    final cess = r.sales.fold(0, (t, s) => t + s.cessPaise);
    final goodsWithoutGst = r.nonGstSales.fold(0, (t, s) => t + s.totalPaise);
    final other = r.allSales.fold(0, (t, s) => t + s.otherChargesPaise);
    final rows = <List<Object>>[
      ['Total of all sale bills', '', r.totalSalesPaise + r.salesReturnsPaise],
      ['Less: goods returned by customers', '', r.salesReturnsPaise],
      ['NET SALES', '${r.allSales.length}', r.totalSalesPaise],
      ['GST bills - value before GST', '${r.sales.length}', o.taxablePaise],
      ['GST bills - GST charged', '', o.totalGstPaise],
      if (cess != 0) ['GST bills - cess / other tax', '', cess],
      ['Bills without GST', '${r.nonGstSales.length}', goodsWithoutGst],
      ['Other charges and round off', '', other],
      [
        'TOTAL (equals net sales)',
        '',
        o.taxablePaise + o.totalGstPaise + cess + goodsWithoutGst + other,
      ],
    ];
    return GstReportTable(
      title: checkTitle,
      headers: const ['Particulars', 'Bills', 'Amount'],
      rows: rows,
      widths: const [6, 1, 2.6],
      highlightRows: {2, rows.length - 1},
      footnote:
          'Other charges are labour, delivery and similar amounts added to bills. The app does not calculate GST on them.',
    );
  }

  static GstReportTable _byRate(
    GstTallyReport r,
    String Function(double) rate,
  ) {
    final byRate = <double, MoneyHeads>{};
    for (final s in r.sales) {
      for (final p in s.taxParts) {
        byRate[p.ratePercent] =
            (byRate[p.ratePercent] ?? const MoneyHeads()) + p.heads;
      }
    }
    final withoutGst = _sum(r.nonGstSales.map((s) => s.heads));
    List<Object> row(String label, MoneyHeads m) => [
      label,
      ..._heads(m),
      m.totalGstPaise,
    ];
    final rows = <List<Object>>[
      for (final k in byRate.keys.toList()..sort()) row(rate(k), byRate[k]!),
      if (r.nonGstSales.isNotEmpty) row('Bills without GST', withoutGst),
      row('Total', r.outputTax + withoutGst),
    ];
    return GstReportTable(
      title: rateTitle,
      headers: const [
        'GST rate',
        'Taxable value',
        'CGST',
        'SGST',
        'IGST',
        'Total GST',
      ],
      rows: rows,
      widths: const [3.4, 1.6, 1.3, 1.3, 1.3, 1.3],
      highlightRows: {rows.length - 1},
    );
  }

  static GstReportTable _gstr3b(GstTallyReport r) {
    final parts = [for (final s in r.sales) ...s.taxParts];
    final interB2c = _sum([
      for (final s in r.sales)
        if (s.isInterstate && !s.isB2b)
          for (final p in s.taxParts)
            if (_taxed(p)) p.heads,
    ]);
    final o = r.outputTax;
    final pay = r.netPayable;
    MoneyHeads tax(MoneyHeads m) => MoneyHeads(
      cgstPaise: m.cgstPaise,
      sgstPaise: m.sgstPaise,
      igstPaise: m.igstPaise,
    );
    List<Object> row(String no, String label, MoneyHeads m, {bool v = true}) =>
        [no, label, v ? m.taxablePaise : '', ..._heads(m).skip(1)];
    final rows = <List<Object>>[
      row(
        '3.1(a)',
        'Taxable sales',
        _sum(parts.where(_taxed).map((p) => p.heads)),
      ),
      row(
        '3.1(c)',
        'Nil rated / exempt sales (0% items on GST bills)',
        _sum(parts.where((p) => !_taxed(p)).map((p) => p.heads)),
      ),
      if (r.nonGstSales.isNotEmpty)
        row(
          'CA to decide',
          'Bills without GST: 3.1(a), (c) or (e)',
          _sum(r.nonGstSales.map((s) => s.heads)),
        ),
      row('3.2', 'Of 3.1(a): other-state sales, no customer GSTIN', interB2c),
      row(
        '4(A)(5)',
        'Input tax credit, after goods returned to suppliers',
        r.totalItc,
        v: false,
      ),
      if (r.nonGstPurchases.isNotEmpty)
        row(
          '5',
          'Purchases without GST (CA to classify)',
          _sum(
            r.nonGstPurchases.map(
              (p) => MoneyHeads(taxablePaise: p.taxablePaise),
            ),
          ),
        ),
      row('6.1', 'Tax payable', tax(o), v: false),
      row(
        '6.1',
        'Paid from input tax credit',
        MoneyHeads(
          cgstPaise: o.cgstPaise - pay.cgstPaise,
          sgstPaise: o.sgstPaise - pay.sgstPaise,
          igstPaise: o.igstPaise - pay.igstPaise,
        ),
        v: false,
      ),
      row('6.1', 'TAX TO PAY IN CASH', tax(pay), v: false),
    ];
    return GstReportTable(
      title: gstr3bTitle,
      headers: const ['Table', 'Details', 'Value', 'CGST', 'SGST', 'IGST'],
      rows: rows,
      widths: const [1.4, 4.4, 1.5, 1.3, 1.3, 1.3],
      highlightRows: {rows.length - 1},
      leftAligned: const {0, 1},
      footnote: r.monthlySetOff.length > 1
          ? 'GSTR-3B is filed for one month. Choose a single month to fill the return.'
          : null,
    );
  }

  static GstReportTable _gstr1(GstTallyReport r) {
    const largeInvoice = GstSummaryEngine.b2clThreshold * 100;
    bool large(GstTallySaleLine s) =>
        !s.isB2b && s.isInterstate && s.billPaise > largeInvoice;
    List<Object> row(
      String no,
      String label,
      bool Function(GstTallySaleLine) test, {
      bool taxed = true,
    }) {
      final matching = [
        for (final s in r.sales)
          if (test(s) && s.taxParts.any((p) => _taxed(p) == taxed)) s,
      ];
      return [
        no,
        label,
        '${matching.length}',
        ..._heads(
          _sum([
            for (final s in matching)
              for (final p in s.taxParts)
                if (_taxed(p) == taxed) p.heads,
          ]),
        ),
      ];
    }

    final all = r.allSales;
    final rows = <List<Object>>[
      row('4A', 'B2B: customer has GSTIN', (s) => s.isB2b),
      row('5', 'B2C large: other state, above Rs. 1 lakh', large),
      row('7', 'B2C others: all other customers', (s) => !s.isB2b && !large(s)),
      row('8', 'Nil rated / exempt (0% items)', (_) => true, taxed: false),
      ['Total', '', '${r.sales.length}', ..._heads(r.outputTax)],
    ];
    return GstReportTable(
      title: gstr1Title,
      headers: const [
        'Table',
        'Details',
        'Bills',
        'Taxable',
        'CGST',
        'SGST',
        'IGST',
      ],
      rows: rows,
      widths: const [1.0, 4.2, 0.8, 1.6, 1.3, 1.3, 1.3],
      highlightRows: {rows.length - 1},
      leftAligned: const {0, 1},
      footnote: [
        if (all.isNotEmpty)
          'Table 13: ${all.length} bill(s), ${all.first.invoiceNumber} to ${all.last.invoiceNumber}.',
        'Amounts are after customer returns. A bill with taxable and 0% items is counted in both rows.',
      ].join(' '),
    );
  }

  static List<_HsnTotal> _hsnRows(GstTallyReport r) {
    final map = <String, _HsnTotal>{};
    for (final s in r.sales) {
      for (final p in s.parts) {
        final key = '${p.hsnCode}|${p.unit.toLowerCase()}|${p.ratePercent}';
        final row = map.putIfAbsent(key, () => _HsnTotal(p));
        row.quantity += p.quantity;
        row.heads += p.heads;
      }
    }
    return map.values.toList()..sort((a, b) {
      final byCode = a.first.hsnCode.compareTo(b.first.hsnCode);
      return byCode != 0
          ? byCode
          : a.first.ratePercent.compareTo(b.first.ratePercent);
    });
  }

  static GstReportTable _hsn(GstTallyReport r, String Function(double) rate) {
    final hsn = _hsnRows(r);
    String quantity(double q) =>
        q == q.roundToDouble() ? '${q.toInt()}' : q.toStringAsFixed(2);
    final rows = <List<Object>>[
      for (final h in hsn)
        [
          h.first.hsnCode.isEmpty ? 'Missing' : h.first.hsnCode,
          h.first.description,
          '${quantity(h.quantity)} ${h.first.unit}'.trim(),
          rate(h.first.ratePercent),
          ..._heads(h.heads),
        ],
      ['Total', '', '', '', ..._heads(_sum(hsn.map((h) => h.heads)))],
    ];
    return GstReportTable(
      title: hsnTitle,
      headers: const [
        'HSN',
        'Goods',
        'Quantity',
        'Rate',
        'Taxable',
        'CGST',
        'SGST',
        'IGST',
      ],
      rows: rows,
      widths: const [1.2, 2.8, 1.3, 0.8, 1.5, 1.2, 1.2, 1.2],
      highlightRows: {rows.length - 1},
      leftAligned: const {0, 1, 2},
    );
  }

  static GstReportTable _months(GstTallyReport r) {
    final rows = <List<Object>>[
      for (final m in r.monthlySetOff)
        [
          m.label,
          m.outputTax.totalGstPaise,
          m.openingCredit.totalGstPaise,
          m.itc.totalGstPaise,
          m.netPayable.totalGstPaise,
          m.carryForward.totalGstPaise,
        ],
      [
        'Total',
        r.outputTax.totalGstPaise,
        '',
        r.totalItc.totalGstPaise,
        r.netPayable.totalGstPaise,
        '',
      ],
    ];
    return GstReportTable(
      title: monthTitle,
      headers: const [
        'Month',
        'GST collected',
        'Old credit',
        'New credit',
        'Pay in cash',
        'Credit left',
      ],
      rows: rows,
      widths: const [1.6, 1.6, 1.5, 1.5, 1.6, 1.5],
      highlightRows: {rows.length - 1},
    );
  }

  static GstReportTable _composition(GstTallyReport r) {
    final turnover = r.totalSalesPaise;
    final half = (turnover / 200).round();
    return GstReportTable(
      title: compositionTitle,
      headers: const ['Particulars', 'Amount'],
      rows: [
        ['Total of all sale bills', turnover + r.salesReturnsPaise],
        ['Less: goods returned by customers', r.salesReturnsPaise],
        ['TURNOVER', turnover],
        ['CGST at 0.5%', half],
        ['SGST at 0.5%', half],
        ['TAX AT 1% (traders and manufacturers)', half * 2],
      ],
      widths: const [7, 2.6],
      highlightRows: const {2, 5},
      footnote:
          'Restaurants (5%) and service providers (6%) pay a different rate. For traders, exempt goods are left out of the turnover. Confirm with your CA.',
    );
  }
}

class _HsnTotal {
  final GstTallyTaxPart first;
  double quantity = 0;
  MoneyHeads heads = const MoneyHeads();

  _HsnTotal(this.first);
}
