/// Omits Firestore write noise so product/purchase docs stay small.
///
/// Rules (applied in order):
/// 1. Drop `null`, empty strings, empty maps, empty lists.
/// 2. Drop numeric `0` for keys listed in [omitZeroKeys].
/// 3. Drop values equal to an entry in [omitDefaults] (e.g. unitsPerPack: 1).
///
/// Callers must keep always-needed keys (ids when set, names, qty, stock,
/// non-default prices, timestamps) in the input map; this helper never adds
/// keys — it only removes omit-safe ones. Readers must default missing fields
/// the same way as today (0 / null / false / unitsPerPack=1).
Map<String, dynamic> compactFirestorePayload(
  Map<String, dynamic> input, {
  Set<String> omitZeroKeys = const {},
  Map<String, Object?> omitDefaults = const {},
}) {
  final out = <String, dynamic>{};
  input.forEach((key, value) {
    if (value == null) return;
    if (value is String && value.isEmpty) return;
    if (value is Map && value.isEmpty) return;
    if (value is Iterable && value.isEmpty) return;
    if (omitZeroKeys.contains(key) && value is num && value == 0) return;
    if (omitDefaults.containsKey(key) && value == omitDefaults[key]) return;
    out[key] = value;
  });
  return out;
}
