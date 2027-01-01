import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';

import 'indic_pdf_table.dart';
import 'indic_pdf_text.dart';
import 'report_style.dart';
import 'shop_print_images.dart';

/// Meaning of a status word. Warnings are printed in bold.
enum ReportTone { normal, good, warn, bad }

/// How one table row is drawn. [spacer] and [heading] belong to summary
/// blocks inside a table (e.g. "BY CATEGORY" in the expenses report).
enum ReportRowKind { normal, heading, total, spacer }

/// One figure in the strip under the report title.
class ReportStat {
  const ReportStat(this.label, this.value, {this.main = false});

  final String label;
  final String value;

  /// The figure in the black box. Without one it is the last amount.
  final bool main;
}

/// The one look shared by the report PDFs (see [ReportStyle]): shop header,
/// summary strip, table with the column names on every page, totals row, page
/// footer.
///
/// Presentation only. Callers pass finished texts and totals; nothing here
/// calculates, reads or writes bills, stock or ledger rows.
///
/// Hindi / Marathi texts are pictures in dark ink ([IndicPdfTextCache]), so
/// every background behind free text stays light.
class ReportLayout {
  ReportLayout._({
    required this.title,
    required this.description,
    required this.shop,
    required this.cellSize,
    required this.style,
    required IndicPdfTextCache indic,
    required DateTime generatedAt,
  }) : _indic = indic,
       _generatedAt = generatedAt,
       _logo = _decode(shop?.shopLogoBase64);

  final String title;
  final String description;
  final Shop? shop;

  /// Body text size of the tables; column names use the same size in bold.
  final double cellSize;
  final ReportStyle style;
  final IndicPdfTextCache _indic;
  final DateTime _generatedAt;
  final pw.ImageProvider? _logo;

  static const double _smallSize = ReportStyle.smallSize;
  static const double _nextTitleSize = 10;
  static const double _sectionSize = 12;
  static const double _statSize = 11;

  /// Name printed above the title when the shop has none yet.
  static const String _appName = 'C-Billing';

  /// Rows per table piece. package:pdf lays out everything left of a table
  /// again on each page, so one big table gets slow with many rows.
  static const int _rowsPerPiece = 12;

  static pw.ImageProvider? _decode(String? base64Image) {
    if (base64Image == null || base64Image.isEmpty) return null;
    try {
      return pw.MemoryImage(base64Decode(base64Image));
    } catch (_) {
      return null;
    }
  }

  /// Shop copy already on this device, so a report never waits for the
  /// network. Null when there is none (the header then shows the title only).
  static Future<Shop?> _loadShop() async {
    try {
      return await ShopRepository().getShopDetailsForPreview().first;
    } catch (e) {
      debugPrint('[ReportLayout] shop details not available: $e');
      return null;
    }
  }

  /// Loads everything the synchronous page builders need. [texts] are all
  /// free texts that will be drawn besides the shop header and [stats].
  static Future<ReportLayout> prepare({
    required String title,
    String? description,
    Shop? shop,
    required Iterable<Iterable<String>> tables,
    Iterable<ReportStat> stats = const [],
    Iterable<String> texts = const [],
    double cellSize = 9,
  }) async {
    final loaded = shop ?? await _loadShop();
    final ready = loaded == null ? null : await ShopPrintImages.prepare(loaded);
    final about = description?.trim() ?? '';
    final indic = await IndicPdfTable.warm(
      tables,
      extraTexts: [
        title,
        about,
        ?ready?.shopName,
        if (ready != null) _oneLine(ready.address),
        for (final s in stats) s.value,
        ...texts,
      ],
      headerFontSize: cellSize,
      cellFontSize: cellSize,
      fontSizes: const [
        _smallSize,
        _nextTitleSize,
        _statSize,
        ReportStyle.shopSize,
      ],
    );
    return ReportLayout._(
      title: title,
      description: about,
      shop: ready,
      cellSize: cellSize,
      style: await ReportStyle.load(),
      indic: indic,
      generatedAt: DateTime.now(),
    );
  }

  /// A report made of one table.
  ///
  /// [totals] maps a column to its total and is printed as the last row.
  /// Column widths and letter size follow the content, so words and figures
  /// stay in one piece also with many columns.
  /// [closing] is kept on the same page as the totals row.
  static Future<Uint8List> tableReport({
    required String title,
    String? description,
    Shop? shop,
    required List<String> headers,
    required List<List<String>> rows,
    List<ReportStat> stats = const [],
    Map<int, String> totals = const {},
    ReportRowKind Function(List<String> row)? rowKind,
    bool landscape = true,
    Iterable<String> closingTexts = const [],
    List<pw.Widget> Function(ReportLayout layout)? closing,
  }) async {
    final table = _ReportTable.of(
      headers,
      rows,
      rowKind: rowKind,
      totals: totals,
    );
    final width =
        (landscape ? PdfPageFormat.a4.height : PdfPageFormat.a4.width) -
        2 * ReportStyle.side;
    final layout = await prepare(
      title: title,
      description: description,
      shop: shop,
      tables: [table.headers, ...table.rows],
      stats: stats,
      texts: closingTexts,
      cellSize: (width / table.emWidth).clamp(5.5, 10),
    );
    return layout.save(
      landscape: landscape,
      pageHeader: (page) => [
        if (page == 1 && stats.isNotEmpty)
          layout.statStrip(stats, width: width),
        if (rows.isNotEmpty) layout._headerTable(table),
      ],
      content: [
        if (rows.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.all(36),
            child: pw.Center(
              child: pw.Text(
                'No records for this selection.',
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: ReportStyle.muted,
                ),
              ),
            ),
          )
        else
          ...layout._bodyTables(table),
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (rows.isNotEmpty && totals.isNotEmpty)
                layout._totalsRow(table, totals),
              ...?closing?.call(layout),
            ],
          ),
        ),
      ],
    );
  }

  /// Builds the pages around [content].
  Future<Uint8List> save({
    bool landscape = false,
    List<pw.Widget> Function(int pageNumber)? pageHeader,
    required List<pw.Widget> content,
  }) async {
    final doc = pw.Document(
      title: IndicPdfTable.pdfSafe(title),
      theme: style.theme,
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: ReportStyle.margin,
        maxPages: 500,
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            context.pageNumber == 1 ? _firstHeader() : _nextHeader(),
            ...?pageHeader?.call(context.pageNumber),
          ],
        ),
        footer: (context) =>
            style.footer(context.pageNumber, context.pagesCount),
        build: (_) => content,
      ),
    );
    return doc.save();
  }

  /// Free text in the right script. Sizes other than those warmed in
  /// [prepare] still print, only less sharp.
  pw.Widget text(
    String value, {
    double size = _smallSize,
    bool bold = false,
    PdfColor? color,
    pw.TextAlign? align,
    double? lineSpacing,
  }) => _draw(
    value,
    pw.TextStyle(
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color ?? ReportStyle.ink,
      lineSpacing: lineSpacing,
    ),
    align,
  );

  pw.Widget _draw(
    String value,
    pw.TextStyle textStyle, [
    pw.TextAlign? align,
  ]) => _indic.text(
    value,
    style: textStyle,
    textAlign: align,
    asciiSafe: (raw) => style.withRupee(IndicPdfTable.pdfSafe(raw)),
  );

  static String _oneLine(String value) => value
      .split(RegExp(r'[\r\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .join(', ');

  pw.Widget _firstHeader() {
    final info = shop;
    final name = info?.shopName.trim() ?? '';
    final phone = info?.phone.trim() ?? '';
    final gstin = info?.gstNumber?.trim() ?? '';
    final about = [
      if (info != null && _oneLine(info.address).isNotEmpty)
        _oneLine(info.address),
      [
        if (phone.isNotEmpty) 'Ph: $phone',
        if (gstin.isNotEmpty) 'GSTIN: $gstin',
      ].join('   |   '),
    ].where((line) => line.isNotEmpty);
    return ReportStyle.firstHeader(
      left: pw.Row(
        children: [
          if (_logo case final logo?) ...[
            pw.SizedBox(
              width: 46,
              height: 46,
              child: pw.Image(logo, fit: pw.BoxFit.contain),
            ),
            pw.SizedBox(width: 12),
          ],
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                text(
                  name.isEmpty ? _appName : name,
                  size: ReportStyle.shopSize,
                  bold: true,
                ),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.centerLeft,
                  child: _draw(title, style.titleStyle(ReportStyle.titleSize)),
                ),
                for (final line in about) ...[
                  pw.SizedBox(height: 2),
                  text(line, color: ReportStyle.muted),
                ],
              ],
            ),
          ),
        ],
      ),
      right: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          if (description.isNotEmpty) ...[
            text(
              description,
              size: description.length > 40 ? _smallSize : ReportStyle.shopSize,
              bold: true,
              align: pw.TextAlign.right,
            ),
            pw.SizedBox(height: 4),
          ],
          text(
            'Generated ${DateFormat('dd MMM yyyy, hh:mm a').format(_generatedAt)}',
            color: ReportStyle.muted,
            align: pw.TextAlign.right,
          ),
        ],
      ),
    );
  }

  pw.Widget _nextHeader() {
    final name = shop?.shopName.trim() ?? '';
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 6),
      margin: const pw.EdgeInsets.only(bottom: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: ReportStyle.ink, width: 1.5),
        ),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(child: text(title, size: _nextTitleSize, bold: true)),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: text(
              [
                name.isEmpty ? _appName : name,
                if (description.isNotEmpty) description,
              ].join('  |  '),
              color: ReportStyle.muted,
              align: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  /// The main figures of the report: name and value side by side, the most
  /// important one last in a black box. [width] is the space on the page;
  /// figures that do not fit in one line of boxes go to the next.
  pw.Widget statStrip(
    List<ReportStat> stats, {
    double width = 595 - 2 * ReportStyle.side,
  }) {
    if (stats.isEmpty) return pw.SizedBox();
    final main = stats.firstWhere(
      (s) => s.main,
      orElse: () => stats.lastWhere(
        (s) => s.value.startsWith('Rs'),
        orElse: () => stats.last,
      ),
    );
    final ordered = [...stats.where((s) => !identical(s, main)), main];
    double space(ReportStat s) =>
        _em(s.label) * _smallSize + _em(s.value) * _statSize * 1.06 + 28;
    final wanted = ordered.fold<double>(0, (t, s) => t + space(s));
    final lines = math.min((wanted / width).ceil(), ordered.length);
    final perLine = (ordered.length / lines).ceil();
    // The last line is full, so the black box always ends at the right.
    final first = ordered.length - perLine * (lines - 1);
    final rows = [
      ordered.sublist(0, first),
      for (var i = first; i < ordered.length; i += perLine)
        ordered.sublist(i, math.min(i + perLine, ordered.length)),
    ];

    pw.Widget figureOf(ReportStat s, {required bool inverse}) => pw.FittedBox(
      fit: pw.BoxFit.scaleDown,
      alignment: pw.Alignment.centerLeft,
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          text(s.label, color: inverse ? PdfColors.white : ReportStyle.muted),
          pw.SizedBox(width: 7),
          text(
            s.value,
            size: _statSize,
            bold: true,
            color: inverse ? PdfColors.white : ReportStyle.ink,
          ),
        ],
      ),
    );

    pw.Widget box(ReportStat s, int i) {
      final inverse = identical(s, main);
      final content = pw.Container(
        height: 25,
        alignment: pw.Alignment.centerLeft,
        padding: const pw.EdgeInsets.symmetric(horizontal: 9),
        decoration: inverse
            ? const pw.BoxDecoration(color: ReportStyle.ink)
            : i == 0
            ? null
            : const pw.BoxDecoration(
                border: pw.Border(
                  left: pw.BorderSide(color: ReportStyle.ink, width: 0.7),
                ),
              ),
        child: figureOf(s, inverse: inverse),
      );
      return inverse
          ? pw.SizedBox(width: math.min(space(s), width), child: content)
          : pw.Expanded(flex: space(s).round(), child: content);
    }

    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(
        children: [
          for (final (n, row) in rows.indexed) ...[
            if (n > 0) pw.SizedBox(height: 4),
            pw.Row(children: [for (final (i, s) in row.indexed) box(s, i)]),
          ],
        ],
      ),
    );
  }

  /// Rough printed width of [value] in units of its letter size.
  static double _em(String value) {
    var width = 0.0;
    for (final c in value.codeUnits) {
      width += switch (c) {
        0x20 || 0x2C || 0x2E || 0x3A || 0x7C || 0x69 || 0x6C => 0.29,
        0x4D || 0x57 || 0x6D || 0x77 || 0x25 => 0.9,
        >= 0x41 && <= 0x5A => 0.71,
        >= 0x30 && <= 0x39 => 0.66,
        _ => 0.58,
      };
    }
    return width;
  }

  pw.Widget sectionTitle(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
    child: text(value, size: _sectionSize, bold: true),
  );

  /// A table with its own column names, for documents with several tables.
  pw.Widget sectionTable(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, double>? flex,
  }) {
    final table = _ReportTable.of(headers, rows, flex: flex);
    return pw.Table(
      columnWidths: table.widths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        _headerRow(table, repeat: true),
        for (var r = 0; r < table.rows.length; r++) _bodyRow(table, r),
      ],
    );
  }

  static const pw.Border _rowLine = pw.Border(
    bottom: pw.BorderSide(color: ReportStyle.line, width: 0.6),
  );

  pw.Widget _headerTable(_ReportTable table) => pw.Table(
    columnWidths: table.widths,
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [_headerRow(table)],
  );

  List<pw.Widget> _bodyTables(_ReportTable table) => [
    for (var from = 0; from < table.rows.length; from += _rowsPerPiece)
      pw.Table(
        columnWidths: table.widths,
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          for (
            var r = from;
            r < math.min(from + _rowsPerPiece, table.rows.length);
            r++
          )
            _bodyRow(table, r),
        ],
      ),
  ];

  pw.TableRow _headerRow(_ReportTable table, {bool repeat = false}) =>
      pw.TableRow(
        repeat: repeat,
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            bottom: pw.BorderSide(color: ReportStyle.ink, width: 1.4),
          ),
        ),
        children: [
          for (var c = 0; c < table.headers.length; c++)
            _cell(table, c, table.headers[c], bold: true, scale: 0.9),
        ],
      );

  pw.TableRow _bodyRow(_ReportTable table, int r) {
    final row = table.rows[r];
    final kind = table.kinds[r];
    if (kind == ReportRowKind.spacer) {
      return pw.TableRow(
        children: [
          for (var c = 0; c < table.headers.length; c++)
            pw.SizedBox(height: cellSize),
        ],
      );
    }
    final strong = kind != ReportRowKind.normal;
    return pw.TableRow(
      decoration: strong
          ? const pw.BoxDecoration(color: ReportStyle.shade, border: _rowLine)
          : const pw.BoxDecoration(border: _rowLine),
      children: [
        for (var c = 0; c < table.headers.length; c++)
          _cell(
            table,
            c,
            c < row.length ? row[c] : '',
            bold:
                strong ||
                table.isBold(c) ||
                (table.isStatus(c) &&
                    c < row.length &&
                    const {
                      ReportTone.warn,
                      ReportTone.bad,
                    }.contains(toneOfStatus(row[c]))),
            color: table.isSerial(c) ? ReportStyle.muted : null,
          ),
      ],
    );
  }

  pw.Widget _totalsRow(_ReportTable table, Map<int, String> totals) {
    final label = List.generate(table.headers.length, (c) => c).firstWhere(
      (c) => !totals.containsKey(c) && !table.isSerial(c),
      orElse: () => 0,
    );
    const rule = pw.BorderSide(color: ReportStyle.ink, width: 1.2);
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 2),
      padding: const pw.EdgeInsets.only(bottom: 1.4),
      // A double line closes the table.
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: rule)),
      child: pw.Table(
        columnWidths: table.widths,
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: rule, bottom: rule),
            ),
            children: [
              for (var c = 0; c < table.headers.length; c++)
                _cell(
                  table,
                  c,
                  figure(totals[c] ?? (c == label ? 'Total' : '')),
                  bold: true,
                  scale: _ReportTable.totalScale,
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _cell(
    _ReportTable table,
    int c,
    String value, {
    bool bold = false,
    PdfColor? color,
    double scale = 1,
  }) {
    final align = table.isNumber(c)
        ? pw.Alignment.centerRight
        : pw.Alignment.centerLeft;
    return pw.Container(
      alignment: align,
      padding: pw.EdgeInsets.symmetric(
        horizontal: cellSize * _ReportTable.sidePadding,
        vertical: cellSize * 0.8,
      ),
      child: text(
        value,
        size: cellSize * scale,
        bold: bold,
        color: color,
        align: table.isNumber(c) ? pw.TextAlign.right : pw.TextAlign.left,
      ),
    );
  }

  // ---- texts ----

  /// Indian digit grouping with two decimals: 1234567.5 -> 12,34,567.50.
  static String money(double value) => figure(value.toStringAsFixed(2));

  /// "Rs. 12,34,567.50", for figures outside a table column.
  static String rupees(double value) => 'Rs. ${money(value)}';

  /// A quantity without needless decimals: 12.0 -> 12, 1.250 -> 1.25.
  static String quantity(num value) {
    final fixed = value.toStringAsFixed(3);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static final RegExp _figure = RegExp(
    r'^(-?)(?:Rs\.?\s*)?([\d,]*\d)(\.\d+)?(%?)$',
  );

  /// The same number in its printed form for a column: no "Rs.", Indian grouping, "12.0" as "12". Other texts come back unchanged.
  static String figure(String raw) {
    final match = _figure.firstMatch(raw.trim());
    if (match == null) return raw;
    final decimals = match[3] ?? '';
    final whole = match[2]!.replaceAll(',', '');
    final percent = match[4]!;
    // A plain whole number may be a code, so it is never regrouped.
    if (decimals.isEmpty && !raw.contains(',') && !raw.contains('Rs')) {
      return raw.trim();
    }
    if (decimals.length > 3 || decimals == '.0') {
      final exact = double.parse('$whole$decimals');
      return '${match[1]}${_grouped(quantity(exact))}$percent';
    }
    final sign = double.parse('$whole$decimals') == 0 ? '' : match[1]!;
    return '$sign${_grouped('$whole$decimals')}$percent';
  }

  static String _grouped(String number) {
    final parts = number.split('.');
    final digits = parts.first;
    if (digits.length <= 3) return number;
    final head = digits
        .substring(0, digits.length - 3)
        .replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
    return [
      '$head,${digits.substring(digits.length - 3)}',
      ...parts.skip(1),
    ].join('.');
  }

  /// Shortens a free text. Latin text wraps in its cell, so it may be long;
  /// a Hindi / Marathi text is one picture and would shrink instead.
  static String clip(String value, {required int indic, int latin = 60}) {
    final max = IndicPdfText.needsImage(value) ? indic : latin;
    return value.length <= max ? value : '${value.substring(0, max)}...';
  }

  /// "partiallyPaid" -> "Partially Paid", "In progress" -> "In Progress".
  static String statusLabel(String raw) => raw
      .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .split(' ')
      .map(
        (w) => w.isEmpty || w == 'of' || w == 'to'
            ? w
            : '${w[0].toUpperCase()}${w.substring(1)}',
      )
      .join(' ');

  static ReportTone toneOfStatus(String status) =>
      switch (status.trim().toLowerCase()) {
        'paid' ||
        'delivered' ||
        'completed' ||
        'accepted' ||
        'in stock' ||
        'ok' => ReportTone.good,
        'pending' ||
        'partially paid' ||
        'partial' ||
        'low' ||
        'low stock' => ReportTone.warn,
        'unpaid' ||
        'cancelled' ||
        'rejected' ||
        'expired' ||
        'overdue' ||
        'out of stock' => ReportTone.bad,
        _ => ReportTone.normal,
      };
}

/// Display texts, alignment and widths of one table.
class _ReportTable {
  _ReportTable._(
    this.headers,
    this.rows,
    this.kinds,
    this._numbers,
    this.widths,
    this.emWidth,
    this._amount,
  );

  final List<String> headers;
  final List<List<String>> rows;
  final List<ReportRowKind> kinds;
  final Set<int> _numbers;
  final Map<int, pw.TableColumnWidth> widths;

  /// Width the whole table needs, in units of the letter size.
  final double emWidth;

  /// The column with the main amount, or null.
  final int? _amount;

  /// Space left and right of a cell, in units of the letter size.
  static const double sidePadding = 0.6;

  /// Letters of the totals row compared with the rows above it.
  static const double totalScale = 1.05;

  /// Bold letters are a little wider.
  static const double _bold = 1.08;

  static const _statusHeaders = {'Status', 'Payment'};
  static const _serialHeaders = {'Sr', '#'};

  /// Columns with digits that are codes, not amounts.
  static const _codeHeaders = {
    'Phone',
    'Contact',
    'HSN',
    'HSN Code',
    'Bill No',
    'Batch',
    'Code',
    'Index',
    'Invoice',
    'GSTIN',
    'Order',
    'Quotation No',
  };

  /// Amount columns that stay on the right even when no row has a figure.
  static const _amountHeaders = {
    'Qty', 'Rate', 'Disc%', 'Tax', 'Amount', 'MRP', 'Order Qty', //
    'CGST %', 'SGST %', 'Paid', 'Pending', 'Discount', 'IGST',
  };

  bool isNumber(int c) => _numbers.contains(c);
  bool isStatus(int c) => _statusHeaders.contains(headers[c]);
  bool isSerial(int c) => _serialHeaders.contains(headers[c]);

  /// What a row is about, and its main amount.
  bool isBold(int c) => c == _amount || c == _nameColumn;

  /// The first column that is not a number in the list or a date.
  late final int _nameColumn = headers.indexWhere(
    (h) => !_serialHeaders.contains(h) && h != 'Date' && h != 'Month',
  );

  /// The last amount with a total, or the last amount at all.
  static int? _mainAmount(
    List<String> headers,
    Set<int> numbers,
    Map<int, String> totals,
  ) {
    bool isMain(int c) => RegExp('Total|Amount|Value').hasMatch(headers[c]);
    return totals.keys.where(isMain).lastOrNull ??
        numbers.where(isMain).lastOrNull;
  }

  static bool _empty(String v) => v.isEmpty || v == '-';

  factory _ReportTable.of(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, double>? flex,
    ReportRowKind Function(List<String> row)? rowKind,
    Map<int, String> totals = const {},
  }) {
    final kinds = [
      for (final row in rows) rowKind?.call(row) ?? ReportRowKind.normal,
    ];
    final numbers = <int>{
      for (var c = 0; c < headers.length; c++)
        if (!_serialHeaders.contains(headers[c]) &&
            !_codeHeaders.contains(headers[c]) &&
            (_allFigures(rows, c) ?? _amountHeaders.contains(headers[c])))
          c,
    };
    final shown = [
      for (final row in rows)
        [
          for (final (c, value) in row.indexed)
            if (numbers.contains(c))
              ReportLayout.figure(value)
            else if (c < headers.length && _statusHeaders.contains(headers[c]))
              ReportLayout.statusLabel(value)
            else
              value,
        ],
    ];
    final needed = [
      for (var c = 0; c < headers.length; c++)
        math.max(
          _contentWidth(headers[c], [
            for (final row in shown)
              if (c < row.length) row[c],
          ], numbers.contains(c)),
          // The totals row has larger letters.
          ReportLayout._em(ReportLayout.figure(totals[c] ?? '')) *
                  _bold *
                  totalScale +
              2 * sidePadding,
        ),
    ];
    return _ReportTable._(
      headers,
      shown,
      kinds,
      numbers,
      {
        for (var c = 0; c < headers.length; c++)
          c: pw.FlexColumnWidth(flex?[c] ?? needed[c]),
      },
      needed.fold(0, (t, w) => t + w),
      _mainAmount(headers, numbers, totals),
    );
  }

  /// Null when the column is empty.
  static bool? _allFigures(List<List<String>> rows, int c) {
    var any = false;
    for (final row in rows) {
      final value = c < row.length ? row[c].trim() : '';
      if (_empty(value)) continue;
      if (!ReportLayout._figure.hasMatch(value)) return false;
      any = true;
    }
    return any ? true : null;
  }

  /// Width a column needs, in units of the letter size. Figures and single
  /// words must not break; long free text may use two lines.
  static double _contentWidth(String header, List<String> values, bool number) {
    double width(String text) => ReportLayout._em(text) * _bold;
    var longestWord = 0.0;
    var longest = 0.0;
    for (final word in header.split(' ')) {
      longestWord = math.max(longestWord, width(word));
    }
    for (final value in values) {
      longest = math.max(longest, width(value));
      for (final word in value.split(RegExp(r'\s'))) {
        longestWord = math.max(longestWord, width(word));
      }
    }
    final wanted = number || longest <= 7.5
        ? longest
        : math.max(7.5, longest * 0.62);
    return math.max(wanted, longestWord).clamp(1.5, 16) + 2 * sidePadding;
  }
}
