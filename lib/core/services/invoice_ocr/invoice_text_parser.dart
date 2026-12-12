import '../invoice_scanner_service.dart';

/// Result of parsing OCR text, including whether a product table was detected.
class InvoiceParseResult {
  final ScannedInvoiceData data;
  final bool tableFound;

  const InvoiceParseResult({required this.data, required this.tableFound});
}

/// Pure-Dart heuristic parser for Indian-style supplier invoices.
/// Line items are taken from a product **table** only (not free-form prose).
class InvoiceTextParser {
  /// Labels that map to known invoice / line fields (not custom extras).
  static const Set<String> knownLabelKeys = {
    'invoice',
    'invoice no',
    'invoice number',
    'invoice #',
    'bill no',
    'bill number',
    'bill #',
    'receipt number',
    'date',
    'invoice date',
    'bill date',
    'due date',
    'place of supply',
    'supplier',
    'vendor',
    'seller',
    'from',
    'party',
    'party name',
    'supplier name',
    'vendor name',
    'bill to',
    'ship to',
    'address',
    'phone',
    'mobile',
    'contact',
    'gstin',
    'gst no',
    'pan',
    'email',
    'total',
    'grand total',
    'net amount',
    'tax',
    'gst',
    'cgst',
    'sgst',
    'igst',
    'discount',
    'particulars',
    'description',
    'item',
    'item description',
    'product',
    'product name',
    'qty',
    'quantity',
    'rate',
    'price',
    'list price',
    'unit price',
    'mrp',
    'amount',
    'hsn',
    'hsn code',
    'sac',
    'batch',
    'batch no',
    'batch number',
    'lot',
    'lot number',
    'expiry',
    'exp',
    'exp date',
    'expiry date',
    'mfg',
    'mfg date',
    'manufacturing date',
    'production date',
    'unit',
    'uom',
    'company',
    'brand',
    'disc',
    'disc %',
    'tax %',
  };

  /// Parse raw OCR text into structured invoice data (table items only).
  static ScannedInvoiceData parse(String rawText) =>
      parseWithMeta(rawText).data;

  /// Same as [parse] but reports whether a product table was found.
  static InvoiceParseResult parseWithMeta(String rawText) {
    final lines = rawText
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final labeled = <String, String>{};
    for (final line in lines) {
      final kv = _labeledValue(line);
      if (kv != null) {
        labeled.putIfAbsent(kv.key.toLowerCase(), () => kv.value);
      }
    }

    // "Invoice Number 0009/26-27" without colon (common OCR)
    _absorbSpacedLabels(lines, labeled);

    final invoiceNumber = _firstLabeled(labeled, [
      'invoice number',
      'invoice no',
      'invoice #',
      'bill no',
      'bill number',
      'bill #',
      'receipt number',
      'invoice',
    ]);
    final invoiceDate = ScannedInvoiceItem.parseDateSafe(
      _firstLabeled(labeled, ['invoice date', 'bill date', 'date']),
    );
    final supplierName = _firstLabeled(labeled, [
      'supplier name',
      'vendor name',
      'party name',
      'bill to',
      'supplier',
      'vendor',
      'seller',
      'party',
      'from',
    ]);
    final supplierContact = _firstLabeled(labeled, [
      'phone',
      'mobile',
      'contact',
    ]);
    final supplierAddress = _firstLabeled(labeled, ['address']);
    final totalAmount = ScannedInvoiceItem.parseDoubleSafe(
      _firstLabeled(labeled, ['grand total', 'net amount', 'total']),
    );
    final taxAmount = ScannedInvoiceItem.parseDoubleSafe(
      _firstLabeled(labeled, ['tax', 'gst', 'cgst', 'sgst', 'igst']),
    );
    final discountAmount = ScannedInvoiceItem.parseDoubleSafe(
      _firstLabeled(labeled, ['discount']),
    );

    final table = _parseProductTable(lines);
    final items = table.items;

    final invoiceExtras = <String, String>{};
    for (final entry in labeled.entries) {
      if (!_isKnownLabel(entry.key) && entry.value.trim().isNotEmpty) {
        invoiceExtras[entry.key.trim()] = entry.value.trim();
      }
    }

    for (final item in items) {
      for (final e in invoiceExtras.entries) {
        item.extraFields.putIfAbsent(e.key, () => e.value);
      }
    }

    // Prefer Total from footer tokens if labeled total missed (e.g. "Total 29,076.00")
    var resolvedTotal = totalAmount == 0 ? null : totalAmount;
    resolvedTotal ??= _findFooterTotal(lines);

    final data = ScannedInvoiceData(
      invoiceNumber: invoiceNumber,
      invoiceDate: invoiceDate,
      supplierName: supplierName,
      supplierContact: supplierContact,
      supplierAddress: supplierAddress,
      totalAmount: resolvedTotal,
      taxAmount: taxAmount == 0 ? null : taxAmount,
      discountAmount: discountAmount == 0 ? null : discountAmount,
      items: items,
      extraFields: invoiceExtras,
    );

    return InvoiceParseResult(data: data, tableFound: table.tableFound);
  }

  /// Merge multi-page parse results: header from first page with data, items concatenated.
  static ScannedInvoiceData mergePages(List<ScannedInvoiceData> pages) {
    if (pages.isEmpty) {
      return ScannedInvoiceData(items: []);
    }
    final base = pages.first;
    final allItems = <ScannedInvoiceItem>[];
    final extras = Map<String, String>.from(base.extraFields);
    for (final page in pages) {
      allItems.addAll(page.items);
      extras.addAll(page.extraFields);
      base.invoiceNumber ??= page.invoiceNumber;
      base.invoiceDate ??= page.invoiceDate;
      base.supplierName ??= page.supplierName;
      base.supplierContact ??= page.supplierContact;
      base.supplierAddress ??= page.supplierAddress;
      base.totalAmount ??= page.totalAmount;
      base.taxAmount ??= page.taxAmount;
      base.discountAmount ??= page.discountAmount;
    }
    return ScannedInvoiceData(
      invoiceNumber: base.invoiceNumber,
      invoiceDate: base.invoiceDate,
      supplierName: base.supplierName,
      supplierContact: base.supplierContact,
      supplierAddress: base.supplierAddress,
      totalAmount: base.totalAmount,
      taxAmount: base.taxAmount,
      discountAmount: base.discountAmount,
      items: allItems,
      extraFields: extras,
      imageBytes: base.imageBytes,
    );
  }

  /// Slug for custom column / field ids (letters, digits, underscore).
  static String slugifyFieldKey(String label) {
    final cleaned = label
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    if (cleaned.isEmpty) return 'field';
    if (RegExp(r'^\d').hasMatch(cleaned)) return 'f_$cleaned';
    return cleaned;
  }

  // --------------------------------------------------------------------------- Table parsing ---------------------------------------------------------------------------

  static ({List<ScannedInvoiceItem> items, bool tableFound}) _parseProductTable(
    List<String> lines,
  ) {
    final headerIndex = _findItemsHeaderIndex(lines);
    if (headerIndex < 0) {
      // No header: only accept clear GST tabular rows (sno + HSN + qty…); never free prose.
      final dense = <ScannedInvoiceItem>[];
      for (final line in lines) {
        if (_isTableStopLine(line)) break;
        final item = _parseDenseGstRow(line);
        if (item != null) dense.add(item);
      }
      if (dense.isEmpty) {
        return (items: <ScannedInvoiceItem>[], tableFound: false);
      }
      return (items: dense, tableFound: true);
    }

    final columnMap = _mapHeaderColumns(lines[headerIndex]);
    final items = <ScannedInvoiceItem>[];

    for (var i = headerIndex + 1; i < lines.length; i++) {
      final line = lines[i];
      if (_isTableStopLine(line)) break;
      if (_looksLikeHeaderOnly(line) || _isEmptySerialRow(line)) continue;

      // Prefer dense GST-row parsing when the line has S.No + HSN + qty
      // (space-split headers like "Item Description" mis-align column indexes).
      ScannedInvoiceItem? item = _parseDenseGstRow(line);
      if (item == null &&
          (columnMap.containsKey('name') || columnMap.containsKey('qty'))) {
        item = _itemFromColumnLine(line, columnMap);
      }

      if (item != null && item.productName.trim().isNotEmpty) {
        items.add(item);
      }
    }

    return (items: items, tableFound: true);
  }

  static bool _isEmptySerialRow(String line) {
    final t = line.trim();
    return RegExp(r'^\d{1,3}\.?$').hasMatch(t) ||
        RegExp(r'^\d{1,3}\s*[|]\s*$').hasMatch(t);
  }

  static bool _isTableStopLine(String line) {
    final lower = line.toLowerCase().trim();
    if (_looksLikeFooter(lower)) return true;
    if (lower.contains('tax summary')) return true;
    if (lower.contains('hsn wise') || lower.contains('hsn-wise')) return true;
    if (lower.contains('amount in words')) return true;
    if (lower.contains('bank details')) return true;
    if (lower.contains('terms and condition')) return true;
    // Tax-summary header row
    if (lower.contains('taxable') &&
        (lower.contains('igst') || lower.contains('cgst') || lower.contains('hsn'))) {
      return true;
    }
    return false;
  }

  static int _findItemsHeaderIndex(List<String> lines) {
    for (var i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (_isTableStopLine(lower) && !lower.contains('description')) {
        // Don't treat tax-summary as product header
      }
      final hasName =
          lower.contains('particular') ||
          lower.contains('description') ||
          lower.contains('product') ||
          lower.contains('item name') ||
          lower.contains('item description') ||
          RegExp(r'\bitem\b').hasMatch(lower);
      final hasQty = lower.contains('qty') || lower.contains('quantity');
      final hasRate =
          lower.contains('rate') ||
          lower.contains('price') ||
          lower.contains('mrp') ||
          lower.contains('amount') ||
          lower.contains('list');
      if (hasName && (hasQty || hasRate)) {
        // Prefer product table over "Tax Summary" / HSN-only headers
        if (lower.contains('tax summary') || lower.contains('taxable amount')) {
          continue;
        }
        return i;
      }
    }

    // Header split across consecutive OCR lines (common with bordered tables)
    for (var i = 0; i < lines.length - 1; i++) {
      final combined = '${lines[i]} ${lines[i + 1]}'.toLowerCase();
      final hasName =
          combined.contains('description') ||
          combined.contains('particular') ||
          combined.contains('item');
      final hasQty = combined.contains('qty') || combined.contains('quantity');
      final hasRate =
          combined.contains('rate') ||
          combined.contains('mrp') ||
          combined.contains('list price') ||
          combined.contains('amount');
      if (hasName && hasQty && hasRate && !combined.contains('tax summary')) {
        return i;
      }
    }
    return -1;
  }

  static Map<String, int> _mapHeaderColumns(String headerLine) {
    final parts = _splitColumns(headerLine);
    final map = <String, int>{};
    for (var i = 0; i < parts.length; i++) {
      final p = parts[i].toLowerCase().trim();
      if (p.contains('particular') ||
          p.contains('description') ||
          p.contains('product') ||
          p == 'item' ||
          p.contains('item name') ||
          p.contains('item description')) {
        map.putIfAbsent('name', () => i);
      } else if (p.contains('hsn') || p.contains('sac')) {
        map.putIfAbsent('hsn', () => i);
      } else if (p.contains('qty') || p.contains('quantity')) {
        map.putIfAbsent('qty', () => i);
      } else if (p.contains('list price') || p == 'list') {
        map.putIfAbsent('rate', () => i);
      } else if (p == 'rate' || p.contains('unit price') || p == 'price') {
        map.putIfAbsent('rate', () => i);
      } else if (p.contains('mrp') || p.contains('sale')) {
        map.putIfAbsent('mrp', () => i);
      } else if (p.contains('disc')) {
        map.putIfAbsent('disc', () => i);
      } else if (p.contains('tax') && (p.contains('%') || p == 'tax' || p.startsWith('tax'))) {
        map.putIfAbsent('gst', () => i);
      } else if (p.contains('amount') || p == 'value') {
        map.putIfAbsent('amount', () => i);
      } else if (p.contains('cgst')) {
        map.putIfAbsent('cgst', () => i);
      } else if (p.contains('sgst')) {
        map.putIfAbsent('sgst', () => i);
      } else if (p.contains('igst')) {
        map.putIfAbsent('gst', () => i);
      } else if (p.contains('batch') || p.contains('lot')) {
        map.putIfAbsent('batch', () => i);
      } else if (p.contains('exp')) {
        map.putIfAbsent('expiry', () => i);
      } else if (p.contains('mfg') || p.contains('production')) {
        map.putIfAbsent('mfg', () => i);
      } else if (p.contains('unit') || p == 'uom') {
        map.putIfAbsent('unit', () => i);
      } else if (p.contains('company') || p.contains('brand')) {
        map.putIfAbsent('company', () => i);
      } else if (p.contains('s.no') ||
          p.contains('sr') ||
          p == 'no' ||
          p == 'sno' ||
          p == '#') {
        map.putIfAbsent('sno', () => i);
      } else if (!_isKnownLabel(p) && p.length > 1) {
        map.putIfAbsent('extra:$p', () => i);
      }
    }
    return map;
  }

  static ScannedInvoiceItem? _itemFromColumnLine(
    String line,
    Map<String, int> columns,
  ) {
    final parts = _splitColumns(line);
    if (parts.isEmpty) return null;

    String? cell(String key) {
      final idx = columns[key];
      if (idx == null || idx >= parts.length) return null;
      return parts[idx].trim();
    }

    // When OCR loses alignment, fall through to dense parser
    if (parts.length + 1 < columns.length) {
      return null;
    }

    var name = cell('name');
    // Sometimes S.No lands in name when columns shift
    if (name != null && RegExp(r'^\d{1,3}$').hasMatch(name)) {
      name = null;
    }
    if (name == null || name.isEmpty || _looksLikeHeaderOnly(name)) {
      return null;
    }
    if (RegExp(r'^[\d.,]+$').hasMatch(name)) return null;

    var qty = ScannedInvoiceItem.parseDoubleSafe(cell('qty'));
    var rate = ScannedInvoiceItem.parseDoubleSafe(cell('rate'));
    final amount = ScannedInvoiceItem.parseDoubleSafe(cell('amount'));
    if (qty <= 0 && amount > 0 && rate > 0) {
      qty = amount / rate;
    }
    if (rate <= 0 && amount > 0 && qty > 0) {
      rate = amount / qty;
    }
    if (qty <= 0) return null;
    if (rate <= 0) return null;

    double? cgst = _nullableDouble(cell('cgst'));
    double? sgst = _nullableDouble(cell('sgst'));
    final gst = _nullableDouble(cell('gst'));
    if (gst != null && cgst == null && sgst == null) {
      cgst = gst / 2;
      sgst = gst / 2;
    }

    final extras = <String, String>{};
    for (final entry in columns.entries) {
      if (entry.key.startsWith('extra:')) {
        final label = entry.key.substring(6);
        final v = cell(entry.key);
        if (v != null && v.isNotEmpty) extras[label] = v;
      }
    }

    return ScannedInvoiceItem(
      productName: name,
      companyName: cell('company'),
      quantity: qty,
      purchasePrice: rate,
      salesPrice: _nullableDouble(cell('mrp')),
      unit: cell('unit'),
      hsnCode: cell('hsn'),
      productionDate: ScannedInvoiceItem.parseDateSafe(cell('mfg')),
      expiryDate: ScannedInvoiceItem.parseDateSafe(cell('expiry')),
      cgstPercent: cgst,
      sgstPercent: sgst,
      batchNumber: cell('batch'),
      extraFields: extras,
    );
  }

  /// Dense single-line GST row, e.g.
  /// `1 FR PVC Copper Wire 1.5 sq mm (90 m), Red 854449 10.00 Coil 1850.00 1450.00 5.00 18.00 16254.50`
  ///
  /// Uses HSN as an anchor so decimals inside the product name (1.5 sq mm) are not treated as qty.
  static ScannedInvoiceItem? _parseDenseGstRow(String line) {
    final trimmed = line.trim();
    if (trimmed.length < 8) return null;
    if (_isTableStopLine(trimmed) || _looksLikeHeaderOnly(trimmed)) return null;
    if (_isEmptySerialRow(trimmed)) return null;

    final tokens = trimmed
        .split(RegExp(r'\s+'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.length < 4) return null;

    var start = 0;
    if (RegExp(r'^\d{1,3}$').hasMatch(tokens[0])) {
      start = 1;
    }
    if (start >= tokens.length) return null;

    // HSN: 4–8 digit integer immediately followed by qty (a number).
    // Do not treat sizes like "1200 mm" as HSN — next token must be numeric qty.
    var hsnIdx = -1;
    for (var i = start; i < tokens.length - 1; i++) {
      if (!RegExp(r'^\d{4,8}$').hasMatch(tokens[i])) continue;
      if (!_isNumberToken(tokens[i + 1])) continue;
      // Prefer 6–8 digit HSN (GST) over 4-digit measurements that happen
      // to be followed by another number.
      if (tokens[i].length >= 6) {
        hsnIdx = i;
        break;
      }
      hsnIdx = i; // keep 4-digit candidate; continue for a better match
    }

    if (hsnIdx < 0) {
      return _parseSimpleQtyRateRow(tokens, start);
    }

    final name = tokens.sublist(start, hsnIdx).join(' ').trim();
    if (name.length < 2) return null;
    if (_looksLikeFooter(name) || _isTableStopLine(name)) return null;

    final hsn = tokens[hsnIdx];
    final rest = tokens.sublist(hsnIdx + 1);
    if (rest.isEmpty) return null;

    var i = 0;
    if (!_isNumberToken(rest[i])) return null;
    final qty = _parseNum(rest[i])!;
    i++;
    if (qty <= 0) return null;

    String? unit;
    if (i < rest.length && _isUnitToken(rest[i])) {
      unit = rest[i].replaceAll(RegExp(r'\.+$'), '');
      i++;
    }

    final nums = <double>[];
    for (; i < rest.length; i++) {
      if (_isNumberToken(rest[i])) {
        nums.add(_parseNum(rest[i])!);
      }
    }
    if (nums.isEmpty) return null;

    double rate;
    double? mrp;
    double? taxPct;
    if (nums.length >= 5) {
      // mrp, list, disc%, tax%, amount
      mrp = nums[0];
      rate = nums[1];
      taxPct = nums[3];
    } else if (nums.length == 4) {
      // mrp, list, tax%, amount  OR  mrp, list, disc, amount
      mrp = nums[0];
      rate = nums[1];
      if (nums[2] <= 100) taxPct = nums[2];
    } else if (nums.length == 3) {
      // rate, tax%, amount  OR  mrp, rate, amount
      if (nums[1] <= 40 && nums[2] > nums[0]) {
        rate = nums[0];
        taxPct = nums[1];
      } else {
        mrp = nums[0];
        rate = nums[1];
      }
    } else if (nums.length == 2) {
      rate = nums[0];
    } else {
      rate = nums.first / qty;
    }

    if (rate <= 0) {
      final amount = nums.last;
      if (amount > 0 && qty > 0) {
        rate = amount / qty;
      }
    }
    if (rate <= 0) return null;

    double? cgst;
    double? sgst;
    if (taxPct != null && taxPct > 0) {
      cgst = taxPct / 2;
      sgst = taxPct / 2;
    }

    return ScannedInvoiceItem(
      productName: name,
      quantity: qty,
      purchasePrice: rate,
      salesPrice: mrp,
      unit: unit,
      hsnCode: hsn,
      cgstPercent: cgst,
      sgstPercent: sgst,
    );
  }

  /// Rows like `Alpha Tab  2  10  20` after a Particulars/Qty/Rate header (no HSN).
  static ScannedInvoiceItem? _parseSimpleQtyRateRow(
    List<String> tokens,
    int start,
  ) {
    if (tokens.length - start < 3) return null;

    // Walk from the right: amount, rate, qty — name is the rest
    final numsFromRight = <double>[];
    var cut = tokens.length;
    for (var i = tokens.length - 1; i >= start; i--) {
      if (_isNumberToken(tokens[i])) {
        numsFromRight.add(_parseNum(tokens[i])!);
        cut = i;
        if (numsFromRight.length >= 3) break;
      } else if (numsFromRight.isNotEmpty) {
        break;
      }
    }
    if (numsFromRight.length < 2) return null;

    final name = tokens.sublist(start, cut).join(' ').trim();
    if (name.length < 2) return null;
    if (_looksLikeFooter(name) || _isTableStopLine(name)) return null;
    // Reject if name is only numbers / too short product signal
    if (!RegExp(r'[A-Za-z]').hasMatch(name)) return null;

    // numsFromRight is reversed: [amount, rate, qty] or [amount, rate]
    final rev = numsFromRight;
    double qty;
    double rate;
    if (rev.length >= 3) {
      qty = rev[2];
      rate = rev[1];
    } else {
      qty = rev[1];
      rate = rev[0];
    }
    if (qty <= 0 || rate <= 0) return null;

    return ScannedInvoiceItem(
      productName: name,
      quantity: qty,
      purchasePrice: rate,
    );
  }

  static bool _isNumberToken(String t) {
    final cleaned = t.replaceAll(',', '').replaceAll('%', '');
    return double.tryParse(cleaned) != null;
  }

  static double? _parseNum(String t) {
    final cleaned = t.replaceAll(',', '').replaceAll('%', '');
    return double.tryParse(cleaned);
  }

  static bool _isUnitToken(String t) {
    if (_isNumberToken(t)) return false;
    final s = t.replaceAll('.', '');
    if (s.isEmpty || s.length > 12) return false;
    return RegExp(r'^[A-Za-z%]+$').hasMatch(s);
  }

  // --------------------------------------------------------------------------- Helpers ---------------------------------------------------------------------------

  static void _absorbSpacedLabels(
    List<String> lines,
    Map<String, String> labeled,
  ) {
    final patterns = <RegExp, String>{
      RegExp(
        r'invoice\s*(?:number|no\.?|#)\s*[:.]?\s*(.+)$',
        caseSensitive: false,
      ): 'invoice number',
      RegExp(
        r'invoice\s*date\s*[:.]?\s*(.+)$',
        caseSensitive: false,
      ): 'invoice date',
      RegExp(r'^date\s*[:.]?\s*(.+)$', caseSensitive: false): 'date',
      RegExp(
        r'(?:mobile|phone)\s*[:.]?\s*([+\d\s\-]+)$',
        caseSensitive: false,
      ): 'phone',
    };
    for (final line in lines) {
      for (final e in patterns.entries) {
        final m = e.key.firstMatch(line.trim());
        if (m != null) {
          labeled.putIfAbsent(e.value, () => m.group(1)!.trim());
        }
      }
    }
  }

  static double? _findFooterTotal(List<String> lines) {
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (!(lower.contains('total') || lower.contains('grand'))) continue;
      if (lower.contains('taxable')) continue;
      final m = RegExp(
        r'(?:grand\s*)?total\s*[:.]?\s*₹?\s*([\d,]+(?:\.\d+)?)',
        caseSensitive: false,
      ).firstMatch(line);
      if (m != null) {
        final v = ScannedInvoiceItem.parseDoubleSafe(m.group(1));
        if (v > 0) return v;
      }
    }
    return null;
  }

  static bool _isKnownLabel(String key) {
    final k = key.toLowerCase().trim();
    if (knownLabelKeys.contains(k)) return true;
    for (final known in knownLabelKeys) {
      if (k == known || k.startsWith('$known ') || k.endsWith(' $known')) {
        return true;
      }
    }
    return false;
  }

  static String? _firstLabeled(Map<String, String> labeled, List<String> keys) {
    for (final key in keys) {
      final v = labeled[key];
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    for (final key in keys) {
      for (final entry in labeled.entries) {
        if (entry.key.contains(key) && entry.value.trim().isNotEmpty) {
          return entry.value.trim();
        }
      }
    }
    return null;
  }

  static ({String key, String value})? _labeledValue(String line) {
    final colon = RegExp(r'^(.{2,40}?)\s*[:：]\s*(.+)$').firstMatch(line);
    if (colon != null) {
      return (key: colon.group(1)!.trim(), value: colon.group(2)!.trim());
    }
    return null;
  }

  static List<String> _splitColumns(String line) {
    if (line.contains('|')) {
      return line
          .split('|')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (line.contains('\t')) {
      return line
          .split('\t')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final parts = line
        .split(RegExp(r'\s{2,}'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length >= 3) return parts;
    return line.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  }

  static bool _looksLikeFooter(String line) {
    final lower = line.toLowerCase();
    return lower.contains('grand total') ||
        lower.contains('net amount') ||
        RegExp(r'^total\b').hasMatch(lower) ||
        lower.contains('amount in words') ||
        lower.contains('thank you') ||
        lower.contains('authorised sign') ||
        lower.contains('authorized sign') ||
        lower.contains('bank details') ||
        lower.contains('terms and condition') ||
        lower.contains('receiver\'s signature') ||
        lower.contains('for business name');
  }

  static bool _looksLikeHeaderOnly(String line) {
    final lower = line.toLowerCase().trim();
    return lower == 'particulars' ||
        lower == 'description' ||
        lower == 'item description' ||
        lower == 'qty' ||
        lower == 'rate' ||
        lower == 'amount' ||
        lower == 'list price' ||
        lower == 'mrp' ||
        lower.startsWith('s.no') ||
        lower.startsWith('sr.') ||
        lower == 'hsn' ||
        lower == 'unit' ||
        lower == 'disc %' ||
        lower == 'tax %';
  }

  static double? _nullableDouble(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final v = ScannedInvoiceItem.parseDoubleSafe(raw);
    return v == 0 ? null : v;
  }
}
