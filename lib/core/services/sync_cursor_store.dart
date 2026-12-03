import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists per-shop pull cursors across app restarts.
///
/// In-memory `_lastSyncTime` alone forced a full Firestore download of every
/// collection on each cold start (null cursor → full get). Keys are scoped by
/// [ownerId] so an account switch cannot reuse another shop's cursor.
class SyncCursorStore {
  SyncCursorStore._();

  static const String _prefix = 'sync_cursor_v1_';

  static String _key(String ownerId, String entity) =>
      '$_prefix${ownerId}_$entity';

  static Future<DateTime?> read(String ownerId, String entity) async {
    if (ownerId.isEmpty || entity.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(ownerId, entity));
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw)?.toUtc();
    } catch (e) {
      debugPrint('[SyncCursorStore] read failed: $e');
      return null;
    }
  }

  static Future<void> write(
    String ownerId,
    String entity,
    DateTime? cursor,
  ) async {
    if (ownerId.isEmpty || entity.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _key(ownerId, entity);
      if (cursor == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, cursor.toUtc().toIso8601String());
      }
    } catch (e) {
      debugPrint('[SyncCursorStore] write failed: $e');
    }
  }

  static Future<void> clearOwner(String ownerId) async {
    if (ownerId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final needle = '$_prefix${ownerId}_';
      final keys = prefs.getKeys().where((k) => k.startsWith(needle)).toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('[SyncCursorStore] clearOwner failed: $e');
    }
  }

  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys =
          prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('[SyncCursorStore] clearAll failed: $e');
    }
  }
}
