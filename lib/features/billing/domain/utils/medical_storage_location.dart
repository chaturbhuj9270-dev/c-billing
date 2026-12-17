/// Medical / pharmacy compartment helpers (product-level `storageLocation`).
///
/// Pure display/seed rules — no I/O. Ledger and FIFO are untouched.
class MedicalStorageLocation {
  MedicalStorageLocation._();

  /// Prefill Add Purchase compartment from an existing product.
  /// Non-pharmacy shops always get an empty field.
  static String seedForPurchase({
    required bool isPharmacy,
    String? productStorageLocation,
  }) {
    if (!isPharmacy) return '';
    return productStorageLocation?.trim() ?? '';
  }

  /// Billing search / batch sheet show the chip only for pharmacy + non-empty.
  static bool showInBilling({
    required bool isPharmacy,
    String? storageLocation,
  }) {
    final loc = storageLocation?.trim() ?? '';
    return isPharmacy && loc.isNotEmpty;
  }

  /// Value passed into [BatchSelectionSheet] (null hides the chip).
  static String? forBatchSheet({
    required bool isPharmacy,
    String? storageLocation,
  }) {
    if (!showInBilling(
      isPharmacy: isPharmacy,
      storageLocation: storageLocation,
    )) {
      return null;
    }
    return storageLocation!.trim();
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
