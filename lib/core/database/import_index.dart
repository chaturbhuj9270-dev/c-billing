/// In-memory view of one local table while server rows are imported.
///
/// Importing used to re-read the whole table for every incoming row, so a sync
/// of N rows cost N x N row reads on the UI isolate. This reads the table once
/// and answers the same "first row whose key matches" question from maps.
/// Pure Dart, no database access.
class ImportIndex<T> {
  /// [rows] must be in table (id) order. [keysOf] returns the lookup keys of a
  /// row, one per slot; null means the row cannot be found by that slot.
  ImportIndex(Iterable<T> rows, {required this.idOf, required this.keysOf}) {
    rows.forEach(put);
  }

  final int Function(T row) idOf;
  final List<String?> Function(T row) keysOf;

  final List<T> _rows = [];
  final List<List<String?>> _rowKeys = [];
  final Map<int, int> _positionById = {};
  final Map<(int, String), Set<int>> _positions = {};

  /// First row (table order) whose key in [slot] equals [key].
  T? first(int slot, String key) {
    final matches = all(slot, key);
    return matches.isEmpty ? null : matches.first;
  }

  /// Every row whose key in [slot] equals [key], in table order.
  List<T> all(int slot, String key) {
    final found = _positions[(slot, key)];
    if (found == null || found.isEmpty) return const [];
    final ordered = found.toList()..sort();
    return [for (final position in ordered) _rows[position]];
  }

  /// Call after saving [row], so later lookups see the saved state.
  void put(T row) {
    final id = idOf(row);
    final keys = keysOf(row);
    var position = _positionById[id];
    if (position == null) {
      position = _rows.length;
      _positionById[id] = position;
      _rows.add(row);
      _rowKeys.add(keys);
    } else {
      final old = _rowKeys[position];
      for (var slot = 0; slot < old.length; slot++) {
        final key = old[slot];
        if (key != null) _positions[(slot, key)]?.remove(position);
      }
      _rows[position] = row;
      _rowKeys[position] = keys;
    }
    for (var slot = 0; slot < keys.length; slot++) {
      final key = keys[slot];
      if (key != null) (_positions[(slot, key)] ??= {}).add(position);
    }
  }
}
