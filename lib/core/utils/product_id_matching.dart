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

/// All keys under which a catalog product should be findable for stock grouping.
///
/// After sync, [Product.id] is often the Firestore server id while batches still
/// store `local_<driftId>`. Indexing only `productIdAliases(id)` misses that
/// case — callers must also pass [localId] (Drift row id) when known.
Set<String> productLookupKeys({
  required String id,
  int? localId,
  String? serverId,
}) {
  final keys = <String>{};
  keys.addAll(productIdAliases(id));
  if (localId != null) {
    keys.add('$localId');
    keys.add('local_$localId');
  }
  final sid = serverId?.trim() ?? '';
  if (sid.isNotEmpty) {
    keys.addAll(productIdAliases(sid));
  }
  return keys;
}

/// Resolve a product from an id-keyed map, trying aliases then normalized name.
T? resolveProductForBatchLookup<T>({
  required String batchProductId,
  required String normalizedProductName,
  Map<String, T>? productById,
  Map<String, T>? productByNormalizedName,
}) {
  if (productById != null) {
    final direct = productById[batchProductId];
    if (direct != null) return direct;
    for (final alias in productIdAliases(batchProductId)) {
      final hit = productById[alias];
      if (hit != null) return hit;
    }
  }
  final name = normalizedProductName.trim().toLowerCase();
  if (name.isEmpty) return null;
  return productByNormalizedName?[name];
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

/// Catalog product id from a bill-line / cart key.
///
/// Cart lines often use `{productId}_batch_{batchId}`; pack sale prices and
/// unit chips must resolve the product via the prefix only.
String billLineProductId(String productIdOrComposite) {
  final id = productIdOrComposite.trim();
  if (id.isEmpty) return id;
  const marker = '_batch_';
  final idx = id.indexOf(marker);
  if (idx <= 0) return id;
  return id.substring(0, idx);
}

/// Whether a purchase batch row belongs to [productId].
///
/// Prefer id aliases, unless both product names are present and differ.
/// Local row ids are reused after a catalog rebuild, so `local_3` can point at
/// a different product than the batch stored under that old key. When ids
/// diverged, fall back to a case-insensitive product name match (same source
/// of truth as Availability).
bool batchBelongsToProduct({
  required String batchProductId,
  required String productId,
  String? productName,
  String? batchProductName,
  String? productCompanyName,
  String? batchCompanyName,
}) {
  final pname = productName?.trim().toLowerCase() ?? '';
  final bname = batchProductName?.trim().toLowerCase() ?? '';
  final namesConflict =
      pname.isNotEmpty && bname.isNotEmpty && pname != bname;

  if (!namesConflict && productIdsMatch(batchProductId, productId)) {
    return true;
  }

  if (pname.isEmpty || bname.isEmpty || pname != bname) return false;

  final pco = productCompanyName?.trim().toLowerCase() ?? '';
  final bco = batchCompanyName?.trim().toLowerCase() ?? '';
  if (pco.isNotEmpty && bco.isNotEmpty && pco != bco) return false;
  return true;
}
