import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';

import 'indic_pdf_table.dart';
import 'indic_pdf_text.dart';
import 'report_branding_footer.dart';
import 'shop_print_images.dart';

/// Meaning of a figure or status word. Only decides its colour.
enum ReportTone { normal, good, warn, bad }

/// How one table row is drawn. [spacer] and [heading] belong to summary
/// blocks inside a table (e.g. "BY CATEGORY" in the expenses report).
enum ReportRowKind { normal, heading, total, spacer }

/// One figure in the strip under the report title.
class ReportStat {
  const ReportStat(this.label, this.value, {this.tone = ReportTone.normal});

  final String label;
  final String value;
  final ReportTone tone;
}

/// The one look shared by the report PDFs: shop header, summary strip, table
/// with the column names on every page, totals row, page footer.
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
  final IndicPdfTextCache _indic;
  final DateTime _generatedAt;
  final pw.ImageProvider? _logo;

  static final PdfColor accent = _color(AppTheme.greenPrimary);
  static final PdfColor _ink = _color(AppTheme.lightText);
  static final PdfColor _muted = _color(AppTheme.grey700);
  static final PdfColor _line = _color(AppTheme.grey300);
  static final PdfColor _stripe = _color(AppTheme.grey50);
  static final PdfColor _tint = _color(AppTheme.lightScaffold);

  static const double _titleSize = 15;
  static const double _shopSize = 14;
  static const double _smallSize = 8;
  static const double _statSize = 11;

  /// Rows per table piece. package:pdf lays out everything left of a table
  /// again on each page, so one big table gets slow with many rows.
  static const int _rowsPerPiece = 12;

  static PdfColor _color(Color color) => PdfColor.fromInt(color.toARGB32());

  static PdfColor _toneColor(ReportTone tone) => switch (tone) {
    ReportTone.normal => _ink,
    ReportTone.good => _color(AppTheme.green800),
    ReportTone.warn => _color(AppTheme.orange900),
    ReportTone.bad => _color(AppTheme.red800),
  };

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
    double cellSize = 7.5,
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
      fontSizes: const [_smallSize, 10, _statSize, _shopSize, _titleSize],
    );
    await ReportBrandingFooter.ensureLogoLoaded();
    return ReportLayout._(
      title: title,
      description: about,
      shop: ready,
      cellSize: cellSize,
      indic: indic,
      generatedAt: DateTime.now(),
    );
  }

  /// A report made of one table.
  ///
  /// [totals] maps a column to its total and is printed as the last row.
  /// [flex] gives relative column widths; without it they follow the content.
  /// [closing] is kept on the same page as the totals row.
  static Future<Uint8List> tableReport({
    required String title,
    String? description,
    Shop? shop,
    required List<String> headers,
    required List<List<String>> rows,
    List<ReportStat> stats = const [],
    Map<int, String> totals = const {},
    Map<int, double>? flex,
    ReportRowKind Function(List<String> row)? rowKind,
    bool landscape = true,
    Iterable<String> closingTexts = const [],
    List<pw.Widget> Function(ReportLayout layout)? closing,
  }) async {
    final table = _ReportTable.of(headers, rows, flex: flex, rowKind: rowKind);
    final layout = await prepare(
      title: title,
      description: description,
      shop: shop,
      tables: [table.headers, ...table.rows],
      stats: stats,
      texts: closingTexts,
      cellSize: headers.length > 13
          ? 6.5
          : headers.length > 10
          ? 7
          : 7.5,
    );
    return layout.save(
      landscape: landscape,
      pageHeader: (page) => [
        if (page == 1 && stats.isNotEmpty) layout.statStrip(stats),
        if (rows.isNotEmpty) layout._headerTable(table),
      ],
      content: [
        if (rows.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.all(36),
            child: pw.Center(
              child: pw.Text(
                'No records for this selection.',
                style: pw.TextStyle(fontSize: 11, color: _muted),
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
    final doc = pw.Document(title: IndicPdfTable.pdfSafe(title));
    doc.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(24, 16, 24, 14),
        maxPages: 500,
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        header: (context) => ReportBrandingFooter.withTopRightMark(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              context.pageNumber == 1 ? _firstHeader() : _nextHeader(),
              ...?pageHeader?.call(context.pageNumber),
            ],
          ),
        ),
        footer: (context) => ReportBrandingFooter.below(
          _pageFooter(context.pageNumber, context.pagesCount),
        ),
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
  }) => _indic.text(
    value,
    style: pw.TextStyle(
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color ?? _ink,
      lineSpacing: lineSpacing,
    ),
    textAlign: align,
    asciiSafe: IndicPdfTable.pdfSafe,
  );

  static String _oneLine(String value) => value
      .split(RegExp(r'[\r\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .join(', ');

  pw.Widget _firstHeader() {
    final info = shop;
    final name = info?.shopName.trim() ?? '';
    final address = info == null ? '' : _oneLine(info.address);
    final phone = info?.phone.trim() ?? '';
    final gstin = info?.gstNumber?.trim() ?? '';
    final contact = [
      if (phone.isNotEmpty) 'Ph: $phone',
      if (gstin.isNotEmpty) 'GSTIN: $gstin',
    ].join('   |   ');
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: accent, width: 1.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (_logo case final logo?) ...[
            pw.SizedBox(
              width: 40,
              height: 40,
              child: pw.Image(logo, fit: pw.BoxFit.contain),
            ),
            pw.SizedBox(width: 10),
          ],
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (name.isNotEmpty) text(name, size: _shopSize, bold: true),
                if (address.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  text(address, color: _muted),
                ],
                if (contact.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  text(contact, color: _muted),
                ],
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Expanded(
            flex: 5,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                text(
                  title,
                  size: _titleSize,
                  bold: true,
                  color: accent,
                  align: pw.TextAlign.right,
                ),
                if (description.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  text(description, bold: true, align: pw.TextAlign.right),
                ],
                pw.SizedBox(height: 2),
                text(
                  'Generated ${DateFormat('dd MMM yyyy, hh:mm a').format(_generatedAt)}',
                  color: _muted,
                  align: pw.TextAlign.right,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _nextHeader() {
    final name = shop?.shopName.trim() ?? '';
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        children: [
          pw.Expanded(child: name.isEmpty ? pw.SizedBox() : text(name)),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                text(title, bold: true, color: accent),
                if (description.isNotEmpty) ...[
                  pw.SizedBox(width: 8),
                  pw.Flexible(child: text(description, color: _muted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _pageFooter(int page, int pages) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 8),
    padding: const pw.EdgeInsets.only(top: 4),
    decoration: pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        text('All amounts are in Rs.', color: _muted),
        text('Page $page of $pages', color: _muted),
      ],
    ),
  );

  /// Equal boxes with the main figures of the report.
  pw.Widget statStrip(List<ReportStat> stats) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.symmetric(vertical: 7),
    decoration: pw.BoxDecoration(
      color: _tint,
      borderRadius: pw.BorderRadius.circular(5),
    ),
    child: pw.Row(
      children: [
        for (final (i, s) in stats.indexed)
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6),
              decoration: i == 0
                  ? null
                  : pw.BoxDecoration(
                      border: pw.Border(
                        left: pw.BorderSide(color: _line, width: 0.8),
                      ),
                    ),
              child: pw.Column(
                children: [
                  text(s.label, color: _muted, align: pw.TextAlign.center),
                  pw.SizedBox(height: 3),
                  pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    child: text(
                      s.value,
                      size: _statSize,
                      bold: true,
                      color: _toneColor(s.tone),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  pw.Widget sectionTitle(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
    child: text(value, size: _statSize, bold: true, color: accent),
  );

  /// A table with its own column names, for documents with several tables.
  pw.Widget sectionTable(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, double>? flex,
  }) {
    final table = _ReportTable.of(headers, rows, flex: flex);
    return pw.Table(
      border: _tableBorder,
      columnWidths: table.widths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        _headerRow(table, repeat: true),
        for (var r = 0; r < table.rows.length; r++) _bodyRow(table, r),
      ],
    );
  }

  static final pw.TableBorder _tableBorder = pw.TableBorder(
    bottom: pw.BorderSide(color: _line, width: 0.5),
    horizontalInside: pw.BorderSide(color: _line, width: 0.5),
  );

  pw.Widget _headerTable(_ReportTable table) => pw.Table(
    columnWidths: table.widths,
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [_headerRow(table)],
  );

  List<pw.Widget> _bodyTables(_ReportTable table) => [
    for (var from = 0; from < table.rows.length; from += _rowsPerPiece)
      pw.Table(
        border: _tableBorder,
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
        decoration: pw.BoxDecoration(
          color: _tint,
          border: pw.Border(
            top: pw.BorderSide(color: accent, width: 0.8),
            bottom: pw.BorderSide(color: accent, width: 0.8),
          ),
        ),
        children: [
          for (var c = 0; c < table.headers.length; c++)
            _cell(table, c, table.headers[c], bold: true, color: accent),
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
          ? pw.BoxDecoration(color: _tint)
          : r.isOdd
          ? pw.BoxDecoration(color: _stripe)
          : null,
      children: [
        for (var c = 0; c < table.headers.length; c++)
          _cell(
            table,
            c,
            c < row.length ? row[c] : '',
            bold: strong,
            color: kind == ReportRowKind.heading
                ? accent
                : table.isStatus(c)
                ? _toneColor(toneOfStatus(row[c]))
                : null,
          ),
      ],
    );
  }

  pw.Widget _totalsRow(_ReportTable table, Map<int, String> totals) {
    final label = List.generate(table.headers.length, (c) => c).firstWhere(
      (c) => !totals.containsKey(c) && !table.isSerial(c),
      orElse: () => 0,
    );
    return pw.Table(
      columnWidths: table.widths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: _tint,
            border: pw.Border(
              top: pw.BorderSide(color: accent, width: 0.8),
              bottom: pw.BorderSide(color: accent, width: 0.8),
            ),
          ),
          children: [
            for (var c = 0; c < table.headers.length; c++)
              _cell(
                table,
                c,
                figure(totals[c] ?? (c == label ? 'TOTAL' : '')),
                bold: true,
              ),
          ],
        ),
      ],
    );
  }

  pw.Widget _cell(
    _ReportTable table,
    int c,
    String value, {
    bool bold = false,
    PdfColor? color,
  }) {
    final align = table.isNumber(c)
        ? pw.Alignment.centerRight
        : pw.Alignment.centerLeft;
    return pw.Container(
      alignment: align,
      // A text right after a figure needs a visible gap.
      padding: pw.EdgeInsets.fromLTRB(
        c > 0 && table.isNumber(c - 1) && !table.isNumber(c) ? 9 : 3,
        4,
        3,
        4,
      ),
      child: text(
        value,
        size: cellSize,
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

  /// The same number in its printed form: no "Rs." (the footer says it),
  /// Indian grouping, "12.0" as "12". Other texts come back unchanged.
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
  );

  final List<String> headers;
  final List<List<String>> rows;
  final List<ReportRowKind> kinds;
  final Set<int> _numbers;
  final Map<int, pw.TableColumnWidth> widths;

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

  static bool _empty(String v) => v.isEmpty || v == '-';

  factory _ReportTable.of(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, double>? flex,
    ReportRowKind Function(List<String> row)? rowKind,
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
    return _ReportTable._(headers, shown, kinds, numbers, {
      for (var c = 0; c < headers.length; c++)
        c: pw.FlexColumnWidth(
          flex?[c] ?? _contentFlex(headers[c], shown, c, numbers.contains(c)),
        ),
    });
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

  /// Letters a column needs. Figures and single words must not break; long
  /// free text may use two lines.
  static double _contentFlex(
    String header,
    List<List<String>> rows,
    int c,
    bool number,
  ) {
    var longestWord = 0;
    var longest = 0;
    for (final word in header.split(' ')) {
      longestWord = math.max(longestWord, word.length + 1);
    }
    for (final row in rows) {
      if (c >= row.length) continue;
      longest = math.max(longest, row[c].length);
      for (final word in row[c].split(' ')) {
        longestWord = math.max(longestWord, word.length);
      }
    }
    final wanted = number || longest <= 12
        ? longest.toDouble()
        : math.max(12.0, longest * 0.62);
    return math.max(wanted, longestWord.toDouble()).clamp(3, 28) + 2;
  }
}
