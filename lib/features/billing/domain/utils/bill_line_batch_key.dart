/// Cart lines use `<productId>_batch_<batchToken>` keys so one product can sit
/// on the bill once per batch. The token is the batch's Drift id from the
/// batch pickers, or its serverId from batch-specific barcodes.
class BillLineBatchKey {
  BillLineBatchKey._();

  static const String separator = '_batch_';

  /// Real product id (the key without any batch suffix).
  static String productIdOf(String key) => key.split(separator).first;

  /// Raw batch token after `_batch_`, or null for product-level lines.
  static String? batchTokenOf(String key) {
    final i = key.indexOf(separator);
    if (i < 0) return null;
    final token = key.substring(i + separator.length).trim();
    return token.isEmpty ? null : token;
  }

  /// Batch Drift id when the token is numeric (`local_<n>` also accepted).
  static int? batchLocalIdOf(String key) {
    final token = batchTokenOf(key);
    if (token == null) return null;
    final raw = token.startsWith('local_')
        ? token.substring('local_'.length)
        : token;
    return int.tryParse(raw);
  }

  /// Resolve the batch for [key] from [batches] by Drift id or serverId.
  static T? resolveBatch<T>(
    String key,
    Iterable<T> batches, {
    required int Function(T batch) localIdOf,
    required String? Function(T batch) serverIdOf,
  }) {
    final token = batchTokenOf(key);
    if (token == null) return null;
    final localId = batchLocalIdOf(key);
    for (final b in batches) {
      if (localId != null && localIdOf(b) == localId) return b;
      final sid = serverIdOf(b);
      if (sid != null && sid.isNotEmpty && sid == token) return b;
    }
    return null;
  }
}
