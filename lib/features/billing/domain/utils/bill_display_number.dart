/// Stable human-facing bill / invoice number that does not change after sync.
///
/// Uses the local Drift row id ([localId]), never a Firestore serverId substring,
/// so printed slips and list labels stay the same after the bill syncs.
String formatBillDisplayNumber({
  required DateTime billDate,
  required int localId,
}) {
  final dateStr = billDate
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  return 'BILL-$dateStr-$localId';
}

/// Fallback when only a string id is available (e.g. JSON-only bill).
/// Prefer [formatBillDisplayNumber] whenever the Drift local id is known.
String formatBillDisplayNumberFromId({
  required DateTime billDate,
  required String id,
}) {
  final dateStr = billDate
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  // Strip local_ prefix so local_12 and 12 render the same seed.
  var seed = id.trim();
  if (seed.toLowerCase().startsWith('local_')) {
    seed = seed.substring(6);
  }
  // Avoid truncating a Firestore uuid to 6 chars (that changed after sync).
  if (seed.length > 24) {
    seed = seed.substring(0, 8);
  }
  return 'BILL-$dateStr-${seed.toUpperCase()}';
}
