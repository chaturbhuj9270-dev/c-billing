/// Pure helpers for bill / purchase / stock report column settings sync.
/// Cloud path: `users/{ownerId}/settings/{docId}` (same collection ProductSettings
/// neighbours use under the owner). No Firestore / ledger I/O here.
class ReportColumnSettingsSync {
  ReportColumnSettingsSync._();

  static const String settingsCollection = 'settings';
  static const String billReportDocId = 'bill_report_columns';
  static const String purchaseReportDocId = 'purchase_report_columns';
  static const String stockReportDocId = 'stock_report_columns';

  static const String billPrefsPrefix = 'bill_report_columns';
  static const String purchasePrefsPrefix = 'purchase_report_columns';
  static const String stockPrefsPrefix = 'stock_report_columns';

  /// Client clock field stored beside `columns` (prefs + Firestore).
  static const String clientUpdatedAtMsKey = 'clientUpdatedAtMs';

  /// Owner-scoped SharedPreferences key (survives account switch on one device).
  static String prefsKey(String prefix, String? ownerId) =>
      '${prefix}_${ownerId ?? 'anonymous'}';

  /// Legacy unscoped key used before owner-scoped caches.
  static String legacyPrefsKey(String prefix) => prefix;

  /// True when [init] should re-read cloud/local because the tenant changed
  /// or we have never finished a load for this owner.
  static bool needsReload({
    required bool initialized,
    required String? loadedOwnerId,
    required String? currentOwnerId,
  }) {
    if (!initialized) return true;
    return loadedOwnerId != currentOwnerId;
  }

  /// Only persist after [refreshCustomColumns] when new columns were appended.
  static bool shouldPersistAfterRefresh({
    required int beforeCount,
    required int afterCount,
  }) =>
      afterCount > beforeCount;

  /// Coerce Firestore / JSON quirks (bool, 0/1, "true") without throwing.
  static bool coerceBool(dynamic value, {required bool fallback}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (const ['true', '1', 'yes', 'y'].contains(normalized)) return true;
      if (const ['false', '0', 'no', 'n'].contains(normalized)) return false;
    }
    return fallback;
  }

  /// Prefer local prefs when they were written after the last cloud client stamp.
  /// Prevents a slow/stale Firestore get from clobbering a toggle the user just saved.
  static bool localCacheIsNewer({
    required int? localUpdatedAtMs,
    required int? remoteUpdatedAtMs,
  }) {
    if (localUpdatedAtMs == null) return false;
    if (remoteUpdatedAtMs == null) return true;
    return localUpdatedAtMs > remoteUpdatedAtMs;
  }

  static int? readClientUpdatedAtMs(Map<String, dynamic>? data) {
    if (data == null) return null;
    final raw = data[clientUpdatedAtMsKey];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  /// Merge saved column maps with built-in defaults; keep saved visibility and
  /// any non-default (e.g. custom_*) columns from [saved].
  static List<Map<String, dynamic>> mergeSavedWithDefaults({
    required List<Map<String, dynamic>> defaults,
    required List<Map<String, dynamic>> saved,
  }) {
    final byId = <String, Map<String, dynamic>>{
      for (final c in saved)
        if (c['id'] is String) c['id'] as String: Map<String, dynamic>.from(c),
    };
    final result = <Map<String, dynamic>>[];
    final defaultIds = <String>{};

    for (final d in defaults) {
      final id = d['id'] as String;
      defaultIds.add(id);
      final s = byId[id];
      if (s != null) {
        final defaultVisible = coerceBool(
          d['isVisible'],
          fallback: true,
        );
        result.add({
          ...d,
          'name': s['name'] as String? ?? d['name'],
          'isVisible': coerceBool(
            s['isVisible'],
            fallback: defaultVisible,
          ),
          'isDefault': coerceBool(
            s['isDefault'],
            fallback: coerceBool(d['isDefault'], fallback: true),
          ),
        });
      } else {
        result.add(Map<String, dynamic>.from(d));
      }
    }

    for (final s in saved) {
      final id = s['id'];
      if (id is! String || defaultIds.contains(id)) continue;
      final copy = Map<String, dynamic>.from(s);
      copy['isVisible'] = coerceBool(copy['isVisible'], fallback: true);
      copy['isDefault'] = coerceBool(copy['isDefault'], fallback: false);
      result.add(copy);
    }
    return result;
  }

  /// After [mergeSavedWithDefaults], restore the user's saved list order so
  /// drag-and-drop column sequence survives reload. New ids (not in [saved])
  /// keep their relative merge order and are appended after known ids.
  static List<Map<String, dynamic>> applySavedColumnOrder({
    required List<Map<String, dynamic>> merged,
    required List<Map<String, dynamic>> saved,
  }) {
    if (saved.isEmpty) return merged;

    final byId = <String, Map<String, dynamic>>{
      for (final c in merged)
        if (c['id'] is String) c['id'] as String: c,
    };
    final result = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final s in saved) {
      final id = s['id'];
      if (id is! String) continue;
      final col = byId[id];
      if (col == null || seen.contains(id)) continue;
      result.add(col);
      seen.add(id);
    }

    for (final c in merged) {
      final id = c['id'];
      if (id is! String || seen.contains(id)) continue;
      result.add(c);
      seen.add(id);
    }
    return result;
  }
}
