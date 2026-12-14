/// Medical-shop (pharmacy) sale rules. Pure Dart — no Flutter, Firestore or
/// ledger I/O. Callers apply these only when `Shop.isPharmacy` is true, so
/// general shops keep today's behaviour.
enum RxRequirement { none, recommended, required }

/// Line facts needed to check prescription rules for a bill.
class PharmacyRxLine {
  final String productName;
  final String? drugSchedule;

  const PharmacyRxLine({required this.productName, this.drugSchedule});
}

/// Outcome of [PharmacyStockPolicy.checkPrescription].
class PharmacyRxCheck {
  /// First line that cannot be sold without Rx number + patient name.
  final PharmacyRxLine? blockingLine;

  /// Schedule H lines sold without an Rx number (soft warning only).
  final List<PharmacyRxLine> warnLines;

  const PharmacyRxCheck({this.blockingLine, this.warnLines = const []});

  bool get isBlocked => blockingLine != null;
  bool get hasWarnings => warnLines.isNotEmpty;
}

class PharmacyStockPolicy {
  PharmacyStockPolicy._();

  /// A batch is expired once the calendar day after its expiry date starts;
  /// the expiry day itself is still sellable. Null expiry never expires.
  static bool isExpired(DateTime? expiry, {DateTime? now}) {
    if (expiry == null) return false;
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    final exp = DateTime(expiry.year, expiry.month, expiry.day);
    return exp.isBefore(today);
  }

  /// Batches that are not expired, order preserved.
  static List<T> filterSellableBatches<T>(
    Iterable<T> batches, {
    required DateTime? Function(T batch) expiryOf,
    DateTime? now,
  }) {
    return batches.where((b) => !isExpired(expiryOf(b), now: now)).toList();
  }

  /// MRP applies to the unit the shop priced it in: the pack when the
  /// product sells in packs (`unitsPerPack > 1`), otherwise the base unit.
  static double maxPricePerBase({
    required double mrp,
    int unitsPerPack = 1,
  }) {
    final n = unitsPerPack < 1 ? 1 : unitsPerPack;
    return mrp / n;
  }

  /// True when a per-base selling price is above MRP. No MRP (null / <= 0)
  /// never blocks.
  static bool exceedsMrp({
    required double sellingPricePerBase,
    required double? mrp,
    int unitsPerPack = 1,
  }) {
    if (mrp == null || mrp <= 0) return false;
    final ceiling = maxPricePerBase(mrp: mrp, unitsPerPack: unitsPerPack);
    return sellingPricePerBase > ceiling + 0.005;
  }

  /// Clamp a per-base selling price to the MRP ceiling.
  static double clampToMrp({
    required double sellingPricePerBase,
    required double? mrp,
    int unitsPerPack = 1,
  }) {
    if (!exceedsMrp(
      sellingPricePerBase: sellingPricePerBase,
      mrp: mrp,
      unitsPerPack: unitsPerPack,
    )) {
      return sellingPricePerBase;
    }
    return maxPricePerBase(mrp: mrp!, unitsPerPack: unitsPerPack);
  }

  /// 'schedule h1', 'Sch. H-1', ' x ' → 'H1', 'X'. Empty → null.
  static String? normalizeSchedule(String? raw) {
    if (raw == null) return null;
    var s = raw.trim().toUpperCase();
    if (s.isEmpty) return null;
    s = s.replaceFirst(RegExp(r'^SCHEDULE\s*'), '');
    s = s.replaceFirst(RegExp(r'^SCH\.?\s*'), '');
    s = s.replaceAll(RegExp(r'[\s\-_.]'), '');
    return s.isEmpty ? null : s;
  }

  /// H → recommended (soft warn); H1 / X → required (hard block).
  static RxRequirement rxRequirementFor(String? schedule) {
    switch (normalizeSchedule(schedule)) {
      case 'H':
        return RxRequirement.recommended;
      case 'H1':
      case 'X':
        return RxRequirement.required;
      default:
        return RxRequirement.none;
    }
  }

  /// Schedule H1 / X sales must appear in the H1 register.
  static bool isRegisterSchedule(String? schedule) =>
      rxRequirementFor(schedule) == RxRequirement.required;

  static bool _filled(String? v) => v != null && v.trim().isNotEmpty;

  /// H1 / X need Rx number AND patient name; H only warns when Rx is empty.
  static PharmacyRxCheck checkPrescription({
    required Iterable<PharmacyRxLine> lines,
    String? rxNumber,
    String? patientName,
  }) {
    final hasRx = _filled(rxNumber);
    final hasPatient = _filled(patientName);
    PharmacyRxLine? blocking;
    final warn = <PharmacyRxLine>[];
    for (final line in lines) {
      switch (rxRequirementFor(line.drugSchedule)) {
        case RxRequirement.required:
          if ((!hasRx || !hasPatient) && blocking == null) blocking = line;
          break;
        case RxRequirement.recommended:
          if (!hasRx) warn.add(line);
          break;
        case RxRequirement.none:
          break;
      }
    }
    return PharmacyRxCheck(blockingLine: blocking, warnLines: warn);
  }

  /// Case-insensitive composition / generic-name match for product search.
  static bool compositionMatches(String? composition, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || composition == null) return false;
    return composition.toLowerCase().contains(q);
  }
}
