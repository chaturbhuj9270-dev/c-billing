import 'package:c_billing/core/printing/pharmacy_print_columns.dart';

/// Pure catalog for Bill Print / Bill Report column settings.
/// Minimal built-ins for general shops; pharmacy Batch/Expiry/MRP are vertical-only.
class BillReportColumnCatalog {
  BillReportColumnCatalog._();

  /// Structural identity — always on in settings (still count toward the 6-cap).
  static const Set<String> lockedAlwaysOnIds = {
    'product_name',
    'quantity',
  };

  /// Core built-ins shipped to every shop (no pharmacy / company clutter).
  static const List<Map<String, dynamic>> coreDefaults = [
    {'id': 'sr_no', 'name': 'Sr No', 'isDefault': true, 'isVisible': true},
    {
      'id': 'product_name',
      'name': 'Product Name',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'hsn_code',
      'name': 'HSN Code',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': 'quantity',
      'name': 'Quantity',
      'isDefault': true,
      'isVisible': true,
    },
    {'id': 'unit', 'name': 'Unit', 'isDefault': true, 'isVisible': false},
    {'id': 'rate', 'name': 'Rate', 'isDefault': true, 'isVisible': true},
    {
      'id': 'discount',
      'name': 'Discount',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'tax', 'name': 'Tax', 'isDefault': true, 'isVisible': true},
    {'id': 'amount', 'name': 'Amount', 'isDefault': true, 'isVisible': true},
  ];

  /// Pharmacy vertical only (default hidden). Injected when [isPharmacy] or
  /// already present in a saved settings payload.
  static const List<Map<String, dynamic>> pharmacyOptionalDefaults = [
    {
      'id': PharmacyPrintColumns.batchNo,
      'name': 'Batch No',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': PharmacyPrintColumns.expiry,
      'name': 'Expiry',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': PharmacyPrintColumns.mrp,
      'name': 'MRP',
      'isDefault': true,
      'isVisible': false,
    },
  ];

  static const Set<String> pharmacyColumnIds = {
    PharmacyPrintColumns.batchNo,
    PharmacyPrintColumns.expiry,
    PharmacyPrintColumns.mrp,
  };

  static bool isLockedAlwaysOn(String id) => lockedAlwaysOnIds.contains(id);

  static bool isPharmacyColumn(String id) => pharmacyColumnIds.contains(id);

  /// Defaults used for merge / reset. Pharmacy rows only when [includePharmacy].
  static List<Map<String, dynamic>> defaultsForMerge({
    required bool includePharmacy,
  }) {
    if (!includePharmacy) {
      return List<Map<String, dynamic>>.from(
        coreDefaults.map(Map<String, dynamic>.from),
      );
    }
    // Insert pharmacy columns after product identity, before qty — readable default.
    final out = <Map<String, dynamic>>[];
    for (final c in coreDefaults) {
      out.add(Map<String, dynamic>.from(c));
      if (c['id'] == 'product_name') {
        for (final p in pharmacyOptionalDefaults) {
          out.add(Map<String, dynamic>.from(p));
        }
      }
    }
    return out;
  }

  /// True when saved payload already carries any pharmacy column id.
  static bool savedHasPharmacyColumns(
    Iterable<Map<String, dynamic>> saved,
  ) {
    for (final c in saved) {
      final id = c['id'];
      if (id is String && pharmacyColumnIds.contains(id)) return true;
    }
    return false;
  }

  /// Append missing pharmacy columns (hidden) without reordering existing ones.
  static List<Map<String, dynamic>> ensurePharmacyColumns(
    List<Map<String, dynamic>> columns,
  ) {
    final ids = <String>{
      for (final c in columns)
        if (c['id'] is String) c['id'] as String,
    };
    final out = [
      for (final c in columns) Map<String, dynamic>.from(c),
    ];
    for (final p in pharmacyOptionalDefaults) {
      final id = p['id'] as String;
      if (ids.contains(id)) continue;
      out.add(Map<String, dynamic>.from(p));
    }
    return out;
  }

  /// Reorder helper for [ReorderableListView.onReorderItem] (newIndex already
  /// adjusted for the removed item).
  static List<T> moveForReorderItem<T>(
    List<T> items, {
    required int oldIndex,
    required int newIndex,
  }) {
    if (oldIndex < 0 ||
        oldIndex >= items.length ||
        newIndex < 0 ||
        newIndex > items.length) {
      return List<T>.from(items);
    }
    final copy = List<T>.from(items);
    final item = copy.removeAt(oldIndex);
    final insertAt = newIndex > copy.length ? copy.length : newIndex;
    copy.insert(insertAt, item);
    return copy;
  }

  /// UI display order: visible (settings/persisted relative order) first, then
  /// hidden (same). Does not mutate [items] or visibility.
  ///
  /// Print still uses persisted order filtered to visible
  /// (`visibleColumns` / `visibleInvoiceTableColumns`) — this helper is
  /// display-only unless followed by [persistAfterDisplayReorder].
  static List<T> selectedFirstDisplayOrder<T>(
    List<T> items,
    bool Function(T item) isVisible,
  ) {
    final visible = <T>[];
    final hidden = <T>[];
    for (final item in items) {
      if (isVisible(item)) {
        visible.add(item);
      } else {
        hidden.add(item);
      }
    }
    return [...visible, ...hidden];
  }

  /// Maps a drag on the selected-first **display** list back to a persisted
  /// order list.
  ///
  /// Steps:
  /// 1. Build display = selected-first([persisted]).
  /// 2. Apply [moveForReorderItem] on display (onReorderItem indices).
  /// 3. Split by visibility **without toggling**: new persisted =
  ///    [...visibleInMovedDisplayOrder, ...hiddenInMovedDisplayOrder].
  ///
  /// Cross-boundary drops do not change visibility; the row snaps back into
  /// its visibility section on the next paint. Within-group relative order
  /// (what print uses for visible columns) updates correctly.
  static List<T> persistAfterDisplayReorder<T>(
    List<T> persisted, {
    required bool Function(T item) isVisible,
    required int displayOldIndex,
    required int displayNewIndex,
  }) {
    final display = selectedFirstDisplayOrder(persisted, isVisible);
    if (display.length != persisted.length) {
      return List<T>.from(persisted);
    }
    final moved = moveForReorderItem(
      display,
      oldIndex: displayOldIndex,
      newIndex: displayNewIndex,
    );
    final visible = <T>[];
    final hidden = <T>[];
    for (final item in moved) {
      if (isVisible(item)) {
        visible.add(item);
      } else {
        hidden.add(item);
      }
    }
    return [...visible, ...hidden];
  }
}
