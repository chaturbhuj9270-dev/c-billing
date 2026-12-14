import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/core/services/report_column_settings_sync.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_custom_fields.dart';

// Model for a bill report column configuration
class BillReportColumn {
  final String id;
  final String name;
  final bool isDefault;
  bool isVisible;

  BillReportColumn({
    required this.id,
    required this.name,
    this.isDefault = true,
    this.isVisible = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isDefault': isDefault,
    'isVisible': isVisible,
  };

  factory BillReportColumn.fromJson(Map<String, dynamic> json) =>
      BillReportColumn(
        id: json['id'] as String,
        name: json['name'] as String,
        isDefault: ReportColumnSettingsSync.coerceBool(
          json['isDefault'],
          fallback: true,
        ),
        isVisible: ReportColumnSettingsSync.coerceBool(
          json['isVisible'],
          fallback: true,
        ),
      );

  BillReportColumn copyWith({bool? isVisible}) => BillReportColumn(
    id: id,
    name: name,
    isDefault: isDefault,
    isVisible: isVisible ?? this.isVisible,
  );
}

// Service to manage bill print/report column visibility settings.
// Cloud: users/{ownerId}/settings/bill_report_columns (+ SharedPreferences cache).
class BillReportSettingsService {
  BillReportSettingsService._();
  static final BillReportSettingsService instance =
      BillReportSettingsService._();

  static const String _prefsPrefix = ReportColumnSettingsSync.billPrefsPrefix;
  static const String _firestoreDocId =
      ReportColumnSettingsSync.billReportDocId;

  // Default columns for bill/invoice
  static const List<Map<String, dynamic>> _defaultColumns = [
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
    {'id': 'company', 'name': 'Company', 'isDefault': true, 'isVisible': false},
    {'id': 'batch_no', 'name': 'Batch No', 'isDefault': true, 'isVisible': false},
    {'id': 'expiry', 'name': 'Expiry', 'isDefault': true, 'isVisible': false},
    {'id': 'mrp', 'name': 'MRP', 'isDefault': true, 'isVisible': false},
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

  // Initialize with defaults immediately so visibleColumns never returns empty
  late List<BillReportColumn> _columns = _defaultColumns
      .map((e) => BillReportColumn.fromJson(e))
      .toList();
  bool _initialized = false;
  String? _loadedOwnerId;
  int? _localUpdatedAtMs;

  String? get _ownerId => TenantContext.dataOwnerIdOrNull;

  DocumentReference? get _settingsDoc {
    final ownerId = _ownerId;
    if (ownerId == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection(ReportColumnSettingsSync.settingsCollection)
        .doc(_firestoreDocId);
  }

  // Get all report columns
  List<BillReportColumn> get columns => List.unmodifiable(_columns);

  // Get only visible columns - always returns defaults if not yet loaded
  List<BillReportColumn> get visibleColumns {
    if (_columns.isEmpty) {
      // Fallback to defaults if columns somehow got cleared
      return _defaultColumns
          .map((e) => BillReportColumn.fromJson(e))
          .where((c) => c.isVisible)
          .toList();
    }
    return _columns.where((c) => c.isVisible).toList();
  }

  // Check if a column is visible by ID
  bool isColumnVisible(String columnId) {
    // If not initialized or columns are empty, use default visibility
    if (!_initialized || _columns.isEmpty) {
      // Return default visibility based on _defaultColumns
      final defaultCol = _defaultColumns.firstWhere(
        (c) => c['id'] == columnId,
        orElse: () => {'isVisible': false},
      );
      return defaultCol['isVisible'] as bool? ?? false;
    }

    final column = _columns.firstWhere(
      (c) => c.id == columnId,
      orElse: () => BillReportColumn(id: columnId, name: '', isVisible: false),
    );
    return column.isVisible;
  }

  // Initialize the service (re-loads when tenant/owner changes)
  Future<void> init() async {
    final ownerId = _ownerId;
    if (!ReportColumnSettingsSync.needsReload(
      initialized: _initialized,
      loadedOwnerId: _loadedOwnerId,
      currentOwnerId: ownerId,
    )) {
      return;
    }
    await _loadColumns();
    _loadedOwnerId = ownerId;
    _initialized = true;
  }

  // Reload columns (call after login)
  Future<void> reload() async {
    _initialized = false;
    _loadedOwnerId = null;
    await init();
  }

  /// Re-hydrate from SharedPreferences before building a bill report PDF.
  /// Prefers the local cache the settings UI just wrote so a stale/slow
  /// Firestore reload cannot hide enabled columns on the report.
  Future<void> prepareForReportGeneration() async {
    try {
      final fromPrefs = await _loadFromPrefs();
      if (fromPrefs != null) {
        _columns = fromPrefs.columns;
        _localUpdatedAtMs = fromPrefs.updatedAtMs;
        _initialized = true;
        _loadedOwnerId = _ownerId;
        debugPrint(
          '[BillReportSettings] prepareForReport: '
          '${visibleColumns.length} visible from local cache',
        );
        return;
      }
    } catch (e) {
      debugPrint('[BillReportSettings] prepareForReport prefs failed: $e');
    }
    await init();
  }

  // Load columns from Firestore or SharedPreferences
  Future<void> _loadColumns() async {
    try {
      final local = await _loadFromPrefs();
      final docRef = _settingsDoc;
      if (docRef != null) {
        try {
          final doc = await docRef
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(const Duration(seconds: 5));

          if (doc.exists && doc.data() != null) {
            final data = doc.data()! as Map<String, dynamic>;
            final remoteUpdatedAtMs =
                ReportColumnSettingsSync.readClientUpdatedAtMs(data);

            // Stale cloud must not overwrite a newer local toggle (race with
            // splash background reload vs settings save).
            if (local != null &&
                ReportColumnSettingsSync.localCacheIsNewer(
                  localUpdatedAtMs: local.updatedAtMs,
                  remoteUpdatedAtMs: remoteUpdatedAtMs,
                )) {
              _columns = local.columns;
              _localUpdatedAtMs = local.updatedAtMs;
              debugPrint(
                '[BillReportSettings] Keeping newer local cache '
                '(local=${local.updatedAtMs}, remote=$remoteUpdatedAtMs)',
              );
              await _saveToFirestore();
              return;
            }

            final savedColumns =
                (data['columns'] as List<dynamic>?)
                    ?.map(
                      (e) =>
                          BillReportColumn.fromJson(e as Map<String, dynamic>),
                    )
                    .toList() ??
                [];

            _columns = _mergeWithDefaults(savedColumns);
            _localUpdatedAtMs = remoteUpdatedAtMs ??
                DateTime.now().millisecondsSinceEpoch;
            debugPrint(
              '[BillReportSettings] Loaded ${_columns.length} columns from Firestore',
            );
            await _saveToPrefs();
            return;
          }
        } catch (e) {
          debugPrint(
            '[BillReportSettings] Firestore load failed (using cache): $e',
          );
        }
      }

      if (local != null) {
        _columns = local.columns;
        _localUpdatedAtMs = local.updatedAtMs;
        debugPrint(
          '[BillReportSettings] Loaded ${_columns.length} columns from SharedPreferences',
        );
        // First login after local-only era: promote cache to cloud.
        if (docRef != null) {
          await _saveToFirestore();
        }
      } else {
        _columns = _defaultColumns
            .map((e) => BillReportColumn.fromJson(e))
            .toList();
        _addCustomColumns();

        debugPrint(
          '[BillReportSettings] Initialized with ${_columns.length} default columns',
        );
      }
    } catch (e) {
      debugPrint('[BillReportSettings] Error loading columns: $e');
      _columns = _defaultColumns
          .map((e) => BillReportColumn.fromJson(e))
          .toList();
      _addCustomColumns();
    }
  }

  List<BillReportColumn> _mergeWithDefaults(List<BillReportColumn> saved) {
    final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
      defaults: _defaultColumns,
      saved: saved.map((c) => c.toJson()).toList(),
    );
    final result =
        merged.map(BillReportColumn.fromJson).toList(growable: true);
    _addCustomColumnsToList(result);
    return result;
  }

  void _addCustomColumns() {
    _addCustomColumnsToList(_columns);
  }

  void _addCustomColumnsToList(List<BillReportColumn> list) {
    final missing = BillReportCustomFields.missingReportColumns(
      existingIds: list.map((c) => c.id),
      activeCustomColumns: ProductSettingsService.instance.activeCustomColumns,
    );
    for (final custom in missing) {
      list.add(
        BillReportColumn(
          id: custom.id,
          name: custom.name,
          isDefault: false,
          isVisible: false,
        ),
      );
    }
  }

  /// Refresh custom columns (call when product custom columns change / settings open).
  Future<void> refreshCustomColumns() async {
    final before = _columns.length;
    _addCustomColumns();
    if (ReportColumnSettingsSync.shouldPersistAfterRefresh(
      beforeCount: before,
      afterCount: _columns.length,
    )) {
      await _saveColumns();
    }
  }

  // Update column visibility
  Future<void> setColumnVisibility(String columnId, bool isVisible) async {
    final index = _columns.indexWhere((c) => c.id == columnId);
    if (index != -1) {
      _columns[index] = _columns[index].copyWith(isVisible: isVisible);
      await _saveColumns();
    }
  }

  // Save columns to SharedPreferences then Firestore (prefs must not depend on cloud).
  Future<void> _saveColumns() async {
    await _saveToPrefs();
    await _saveToFirestore();
  }

  Future<void> _saveToFirestore() async {
    try {
      final docRef = _settingsDoc;
      if (docRef == null) return;
      final stamp =
          _localUpdatedAtMs ?? DateTime.now().millisecondsSinceEpoch;
      _localUpdatedAtMs = stamp;
      await docRef.set({
        'columns': _columns.map((c) => c.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
        ReportColumnSettingsSync.clientUpdatedAtMsKey: stamp,
      }, SetOptions(merge: true));
      debugPrint('[BillReportSettings] Saved to Firestore');
    } catch (e) {
      debugPrint('[BillReportSettings] Error saving to Firestore: $e');
    }
  }

  Future<({List<BillReportColumn> columns, int? updatedAtMs})?>
      _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ownerId = _ownerId;
      final scopedKey = ReportColumnSettingsSync.prefsKey(_prefsPrefix, ownerId);
      final legacyKey = ReportColumnSettingsSync.legacyPrefsKey(_prefsPrefix);
      final savedJson = prefs.getString(scopedKey) ?? prefs.getString(legacyKey);
      if (savedJson == null) return null;

      final savedData = jsonDecode(savedJson) as Map<String, dynamic>;
      final savedColumns =
          (savedData['columns'] as List<dynamic>?)
              ?.map(
                (e) => BillReportColumn.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [];
      return (
        columns: _mergeWithDefaults(savedColumns),
        updatedAtMs: ReportColumnSettingsSync.readClientUpdatedAtMs(savedData),
      );
    } catch (e) {
      debugPrint('[BillReportSettings] Error loading prefs: $e');
      return null;
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scopedKey =
          ReportColumnSettingsSync.prefsKey(_prefsPrefix, _ownerId);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      _localUpdatedAtMs = stamp;
      await prefs.setString(
        scopedKey,
        jsonEncode({
          'columns': _columns.map((c) => c.toJson()).toList(),
          ReportColumnSettingsSync.clientUpdatedAtMsKey: stamp,
        }),
      );
    } catch (e) {
      debugPrint('[BillReportSettings] Error saving to prefs: $e');
    }
  }

  // Reset to defaults
  Future<void> resetToDefaults() async {
    _columns = _defaultColumns
        .map((e) => BillReportColumn.fromJson(e))
        .toList();
    _addCustomColumns();
    await _saveColumns();
  }
}
