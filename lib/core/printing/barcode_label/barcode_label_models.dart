// Pure models for barcode label printing (no Flutter imports besides the
// BarcodeFormat enum). Feature: barcode-labels.
import '../../services/barcode_service.dart' show BarcodeFormat;

/// Which kind of printer the labels are printed on (set from Barcode Settings,
/// same idea as the bill's POS / Normal choice).
enum BarcodePrinterType {
  /// Office / inkjet / laser printer: labels laid out in a grid on A4 sheets.
  normal,

  /// Barcode (label roll) printer: one label per page, exact label size.
  label,

  /// Bluetooth POS thermal receipt printer (ESC/POS).
  pos;

  static BarcodePrinterType fromKey(String? key) =>
      BarcodePrinterType.values.firstWhere(
        (t) => t.name == key,
        orElse: () => BarcodePrinterType.normal,
      );
}

/// How a barcode (label roll) printer receives the job.
enum LabelConnection {
  /// Installed printer driver / system print dialog (USB, Wi-Fi, desktop, web).
  driver,

  /// Bluetooth label printers that understand TSPL.
  bluetooth;

  static LabelConnection fromKey(String? key) => LabelConnection.values
      .firstWhere((t) => t.name == key, orElse: () => LabelConnection.driver);
}

/// A ready-made label size for a typical use.
class LabelPreset {
  final String id;
  final double widthMm;
  final double heightMm;
  const LabelPreset(this.id, this.widthMm, this.heightMm);
}

class LabelPresets {
  LabelPresets._();

  /// Tablet strips, small packs.
  static const strip = LabelPreset('strip', 38, 15);

  /// Small products, jewellery, cosmetics.
  static const small = LabelPreset('small', 50, 25);

  /// General products.
  static const standard = LabelPreset('standard', 60, 40);

  /// Clothes / garment hang tags (portrait).
  static const cloth = LabelPreset('cloth', 40, 60);

  /// Cartons and big boxes.
  static const large = LabelPreset('large', 100, 50);

  static const customId = 'custom';

  static const all = <LabelPreset>[strip, small, standard, cloth, large];

  static LabelPreset? byId(String? id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// User choices for barcode label printing. Persisted by
/// `BarcodeLabelSettingsService`.
class BarcodeLabelSettings {
  static const minWidthMm = 20.0;
  static const maxWidthMm = 150.0;
  static const minHeightMm = 10.0;
  static const maxHeightMm = 150.0;

  final BarcodePrinterType printerType;
  final String presetId; // a LabelPresets id or 'custom'
  final double customWidthMm;
  final double customHeightMm;
  final LabelConnection connection;

  /// Gap between labels on a label roll (TSPL), mm.
  final double gapMm;

  /// Draw a thin cut-guide border around each label on normal (A4) sheets.
  final bool cutBorder;

  final bool includePrice;
  final bool includeCompany;
  final bool includeSizeColor;
  final bool includeBatchExpiry;

  const BarcodeLabelSettings({
    this.printerType = BarcodePrinterType.normal,
    this.presetId = 'small',
    this.customWidthMm = 50,
    this.customHeightMm = 30,
    this.connection = LabelConnection.driver,
    this.gapMm = 2,
    this.cutBorder = false,
    this.includePrice = true,
    this.includeCompany = true,
    this.includeSizeColor = true,
    this.includeBatchExpiry = true,
  });

  bool get isCustom => LabelPresets.byId(presetId) == null;

  double get widthMm => isCustom
      ? customWidthMm.clamp(minWidthMm, maxWidthMm).toDouble()
      : LabelPresets.byId(presetId)!.widthMm;

  double get heightMm => isCustom
      ? customHeightMm.clamp(minHeightMm, maxHeightMm).toDouble()
      : LabelPresets.byId(presetId)!.heightMm;

  BarcodeLabelSettings copyWith({
    BarcodePrinterType? printerType,
    String? presetId,
    double? customWidthMm,
    double? customHeightMm,
    LabelConnection? connection,
    double? gapMm,
    bool? cutBorder,
    bool? includePrice,
    bool? includeCompany,
    bool? includeSizeColor,
    bool? includeBatchExpiry,
  }) => BarcodeLabelSettings(
    printerType: printerType ?? this.printerType,
    presetId: presetId ?? this.presetId,
    customWidthMm: customWidthMm ?? this.customWidthMm,
    customHeightMm: customHeightMm ?? this.customHeightMm,
    connection: connection ?? this.connection,
    gapMm: gapMm ?? this.gapMm,
    cutBorder: cutBorder ?? this.cutBorder,
    includePrice: includePrice ?? this.includePrice,
    includeCompany: includeCompany ?? this.includeCompany,
    includeSizeColor: includeSizeColor ?? this.includeSizeColor,
    includeBatchExpiry: includeBatchExpiry ?? this.includeBatchExpiry,
  );
}

/// Whole numbers print without decimals, others with two (never silently
/// rounds 99.50 up to 100).
String formatLabelAmount(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// How many characters of the company name print beside the product name.
const int labelCompanyShortChars = 5;

/// First [labelCompanyShortChars] of [company] for the sticker name row.
/// Empty / blank companies return null. Uses runes so Devanagari is not
/// split in the middle of a code point.
String? labelCompanyShort(String? company) {
  final t = company?.trim();
  if (t == null || t.isEmpty) return null;
  final runes = t.runes.toList();
  if (runes.length <= labelCompanyShortChars) return t;
  return String.fromCharCodes(runes.take(labelCompanyShortChars));
}

/// What is printed on one label.
class LabelContent {
  final String name;
  final String code;
  final BarcodeFormat format;
  final String? company;

  /// Extra details printed only when the product has them, e.g.
  /// "Size M | Color Red | AXN-32". Compartment is kept separate so the
  /// sticker can print it in the right column.
  final String? attrs;

  /// e.g. "B#12 | Exp 06/27"
  final String? meta;

  /// e.g. "Rs. 99 (MRP 120)"
  final String? priceText;

  /// Shop / store name printed at the top of the sticker.
  final String? shopName;

  /// Human product code shown in the right column (index no, else barcode).
  final String? productCode;

  /// Compartment / rack / shelf, printed in the right column when present.
  final String? compartment;

  /// Caption above the expiry date, e.g. "Expiry Date".
  final String? expiryCaption;

  /// Expiry printed as DD/MM/YYYY.
  final String? expiryValue;

  /// Batch label kept for pharmacy stickers when batch/expiry is included.
  final String? batchValue;

  const LabelContent({
    required this.name,
    required this.code,
    required this.format,
    this.company,
    this.attrs,
    this.meta,
    this.priceText,
    this.shopName,
    this.productCode,
    this.compartment,
    this.expiryCaption,
    this.expiryValue,
    this.batchValue,
  });

  /// Code printed on the sticker footer: explicit product code, else barcode.
  String get displayProductCode {
    final t = productCode?.trim();
    if (t != null && t.isNotEmpty) return t;
    return code;
  }

  factory LabelContent.build({
    required String name,
    required String code,
    required BarcodeFormat format,
    required BarcodeLabelSettings settings,
    String? company,
    String? size,
    String? color,
    String? model,
    String? composition,
    String? storageLocation,
    double? price,
    double? mrp,
    String? priceUnit,
    String? batchLabel,
    DateTime? expiry,
    String? shopName,
    String? productCode,
    String? expiryCaption,
    int? indexNo,
  }) {
    String? clean(String? s) {
      final t = s?.trim();
      return (t == null || t.isEmpty) ? null : t;
    }

    String? priceText;
    if (settings.includePrice && price != null && price > 0) {
      priceText = 'Rs. ${formatLabelAmount(price)}';
      final unit = clean(priceUnit);
      if (unit != null) priceText = '$priceText / $unit';
      if (mrp != null && mrp > price) {
        priceText = '$priceText (MRP ${formatLabelAmount(mrp)})';
      }
    }

    // Only fields the product actually has. Empty values stay off the label.
    final detailParts = <String>[
      if (settings.includeSizeColor && clean(size) != null)
        'Size ${clean(size)}',
      if (settings.includeSizeColor && clean(color) != null)
        'Color ${clean(color)}',
      if (clean(model) != null &&
          clean(model)!.toLowerCase() != name.trim().toLowerCase())
        clean(model)!,
      if (clean(composition) != null) clean(composition)!,
    ];
    final attrs = detailParts.isEmpty ? null : detailParts.join(' | ');

    String? meta;
    String? expiryValue;
    String? batchValue;
    if (settings.includeBatchExpiry) {
      // Labels print the batch without '#', so B#3 becomes B3.
      final rawBatch = clean(batchLabel)?.replaceAll('#', '').trim();
      batchValue = (rawBatch == null || rawBatch.isEmpty) ? null : rawBatch;
      if (expiry != null) {
        expiryValue =
            '${expiry.day.toString().padLeft(2, '0')}/${expiry.month.toString().padLeft(2, '0')}/${expiry.year}';
      }
      final parts = <String>[
        if (batchValue != null) batchValue,
        if (expiryValue != null) expiryValue,
      ];
      if (parts.isNotEmpty) meta = parts.join(' | ');
    }

    String? resolvedCode = clean(productCode);
    if (resolvedCode == null && indexNo != null && indexNo > 0) {
      resolvedCode = indexNo.toString();
    }

    return LabelContent(
      name: name.trim(),
      code: code,
      format: format,
      company: settings.includeCompany ? clean(company) : null,
      attrs: attrs,
      meta: meta,
      priceText: priceText,
      shopName: clean(shopName),
      productCode: resolvedCode,
      compartment: clean(storageLocation),
      expiryCaption: expiryValue == null
          ? null
          : (clean(expiryCaption) ?? 'Expiry Date'),
      expiryValue: expiryValue,
      batchValue: batchValue,
    );
  }
}
