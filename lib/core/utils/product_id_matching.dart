/// Product / batch `productId` forms used across the app:
/// - Firestore server id
/// - `local_<driftId>` (UI / Product.id when unsynced)
/// - bare Drift id digits (some batch backfills / migrations)
///
/// Availability groups batches by product name and indexes both id forms;
/// billing historically compared with `==` only, which false-OOS'd real stock.
Set<String> productIdAliases(String productId) {
  final id = productId.trim();
  if (id.isEmpty) return <String>{};
  final aliases = <String>{id};
  if (id.startsWith('local_')) {
    final raw = id.substring('local_'.length);
    if (raw.isNotEmpty) aliases.add(raw);
  } else {
    aliases.add('local_$id');
  }
  return aliases;
}

bool productIdsMatch(String a, String b) {
  final left = a.trim();
  final right = b.trim();
  if (left.isEmpty || right.isEmpty) return false;
  if (left == right) return true;
  return productIdAliases(left).contains(right) ||
      productIdAliases(right).contains(left);
}

/// Drift local id from `local_N` or bare digits. Null for Firestore-style ids.
int? parseLocalProductId(String productId) {
  final raw = productId.trim();
  if (raw.isEmpty) return null;
  final digits = raw.startsWith('local_')
      ? raw.substring('local_'.length)
      : raw;
  return int.tryParse(digits);
}

/// Whether a purchase batch row belongs to [productId].
///
/// Prefer id aliases; when ids diverged after sync/backfill, fall back to a
/// case-insensitive product name match (same source of truth as Availability).
bool batchBelongsToProduct({
  required String batchProductId,
  required String productId,
  String? productName,
  String? batchProductName,
  String? productCompanyName,
  String? batchCompanyName,
}) {
  if (productIdsMatch(batchProductId, productId)) return true;

  final pname = productName?.trim().toLowerCase() ?? '';
  final bname = batchProductName?.trim().toLowerCase() ?? '';
  if (pname.isEmpty || bname.isEmpty || pname != bname) return false;

  final pco = productCompanyName?.trim().toLowerCase() ?? '';
  final bco = batchCompanyName?.trim().toLowerCase() ?? '';
  if (pco.isNotEmpty && bco.isNotEmpty && pco != bco) return false;
  return true;
}
