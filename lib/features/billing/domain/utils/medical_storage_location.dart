/// Product compartment / section helpers (`storageLocation`).
///
/// Available for **all shop types** (Medical, Hardware, Supermart, Other).
/// Pure display/seed rules — no I/O. Ledger and FIFO are untouched.
class MedicalStorageLocation {
  MedicalStorageLocation._();

  /// Prefill Add Purchase compartment from an existing product (any shop).
  static String seedForPurchase({
    String? productStorageLocation,
    @Deprecated('Location is for all shop types; ignored') bool? isPharmacy,
  }) {
    return productStorageLocation?.trim() ?? '';
  }

  /// Billing search / batch sheet: show when location is non-empty (any shop).
  static bool showInBilling({
    String? storageLocation,
    @Deprecated('Location is for all shop types; ignored') bool? isPharmacy,
  }) {
    return trimmedOrNull(storageLocation) != null;
  }

  /// Value passed into [BatchSelectionSheet] (null hides the chip).
  static String? forBatchSheet({
    String? storageLocation,
    @Deprecated('Location is for all shop types; ignored') bool? isPharmacy,
  }) {
    return trimmedOrNull(storageLocation);
  }

  /// Stock / Track stock cards: show compartment whenever set (any shop type).
  static bool showOnStockCard(String? storageLocation) {
    return trimmedOrNull(storageLocation) != null;
  }

  /// Trimmed compartment label, or null when empty / whitespace.
  static String? trimmedOrNull(String? storageLocation) {
    final loc = storageLocation?.trim() ?? '';
    return loc.isEmpty ? null : loc;
  }
}
