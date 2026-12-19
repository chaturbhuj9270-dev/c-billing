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

String? _catalogProductName(dynamic product) {
  try {
    final name = product?.name;
    if (name is String) {
      final trimmed = name.trim().toLowerCase();
      if (trimmed.isNotEmpty) return trimmed;
    }
  } catch (_) {}
  return null;
}

/// True when the catalog row and the batch both have names and those names differ.
/// Reused Drift ids (`local_2`) can point at a different product than the batch.
bool catalogNameConflictsWithBatch(
  dynamic product,
  String normalizedBatchName,
) {
  final catalog = _catalogProductName(product);
  final batch = normalizedBatchName.trim().toLowerCase();
  return catalog != null && batch.isNotEmpty && catalog != batch;
}

String? _catalogCompanyName(dynamic product) {
  try {
    final company = product?.companyName;
    if (company is String) {
      final trimmed = company.trim().toLowerCase();
      if (trimmed.isNotEmpty) return trimmed;
    }
  } catch (_) {}
  return null;
}

/// Resolve a product from an id-keyed map, trying aliases then normalized name.
/// An id hit is ignored when both names are present and differ, so a reused
/// `local_<id>` cannot attach another product's stock row.
/// When several catalog rows share a name, [batchCompanyName] picks the match.
T? resolveProductForBatchLookup<T>({
  required String batchProductId,
  required String normalizedProductName,
  String? batchCompanyName,
  Map<String, T>? productById,
  Map<String, T>? productByNormalizedName,
  Iterable<T>? catalogProducts,
}) {
  if (productById != null) {
    T? idHit = productById[batchProductId];
    if (idHit == null) {
      for (final alias in productIdAliases(batchProductId)) {
        final hit = productById[alias];
        if (hit != null) {
          idHit = hit;
          break;
        }
      }
    }
    if (idHit != null &&
        !catalogNameConflictsWithBatch(idHit, normalizedProductName)) {
      return idHit;
    }
  }
  final name = normalizedProductName.trim().toLowerCase();
  if (name.isEmpty) return null;

  if (catalogProducts != null) {
    final matches = <T>[];
    for (final product in catalogProducts) {
      if (_catalogProductName(product) == name) matches.add(product);
    }
    if (matches.isEmpty) return productByNormalizedName?[name];
    final batchCompany = batchCompanyName?.trim().toLowerCase() ?? '';
    if (batchCompany.isNotEmpty) {
      final companyMatches = matches.where((product) {
        final company = _catalogCompanyName(product);
        return company == null || company == batchCompany;
      }).toList();
      if (companyMatches.length == 1) return companyMatches.first;
      if (companyMatches.isNotEmpty) return companyMatches.first;
    }
    if (matches.length == 1) return matches.first;
    return matches.first;
  }

  return productByNormalizedName?[name];
}

/// Whether an open batch belongs to this catalog product.
///
/// Uses [batchBelongsToProduct] across [productLookupKeys] so a synced
/// Firestore id still matches a batch stored as `local_<driftId>`. Name
/// conflict still wins over a reused local id.
bool batchBelongsToCatalogProduct({
  required String batchProductId,
  required String batchProductName,
  String? batchCompanyName,
  required String productId,
  int? localId,
  String? serverId,
  required String productName,
  String? productCompanyName,
}) {
  for (final key in productLookupKeys(
    id: productId,
    localId: localId,
    serverId: serverId,
  )) {
    if (batchBelongsToProduct(
      batchProductId: batchProductId,
      productId: key,
      productName: productName,
      batchProductName: batchProductName,
      productCompanyName: productCompanyName,
      batchCompanyName: batchCompanyName,
    )) {
      return true;
    }
  }
  return false;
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
  final namesConflict = pname.isNotEmpty && bname.isNotEmpty && pname != bname;

  if (!namesConflict && productIdsMatch(batchProductId, productId)) {
    return true;
  }

  if (pname.isEmpty || bname.isEmpty || pname != bname) return false;

  final pco = productCompanyName?.trim().toLowerCase() ?? '';
  final bco = batchCompanyName?.trim().toLowerCase() ?? '';
  if (pco.isNotEmpty && bco.isNotEmpty && pco != bco) return false;
  return true;
}
