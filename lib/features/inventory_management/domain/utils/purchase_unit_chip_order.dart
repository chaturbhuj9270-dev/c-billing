/// Reorders measurement-unit chip options so the currently selected unit
/// appears first (case-insensitive), keeping relative order of the rest.
List<String> orderUnitsWithSelectedFirst(
  List<String> units, {
  String? selected,
}) {
  if (units.isEmpty) return units;
  final sel = selected?.trim();
  if (sel == null || sel.isEmpty) return List<String>.from(units);

  final matchIndex = units.indexWhere(
    (u) => u.trim().toLowerCase() == sel.toLowerCase(),
  );
  if (matchIndex <= 0) {
    // Already first, or not in the list — return a copy (caller may mutate).
    if (matchIndex < 0) return List<String>.from(units);
    return List<String>.from(units);
  }

  final ordered = List<String>.from(units);
  final matched = ordered.removeAt(matchIndex);
  ordered.insert(0, matched);
  return ordered;
}
