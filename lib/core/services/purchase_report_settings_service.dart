import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/services/report_column_settings_sync.dart';
import 'product_settings_service.dart';

// Model for a report column configuration
class ReportColumn {
  final String id;
  final String name;
  final bool isDefault; // true = built-in column, false = custom column
  bool isVisible;

  ReportColumn({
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

  factory ReportColumn.fromJson(Map<String, dynamic> json) => ReportColumn(
    id: json['id'] as String,
    name: json['name'] as String,
    isDefault: json['isDefault'] as bool? ?? true,
    isVisible: json['isVisible'] as bool? ?? true,
  );

  ReportColumn copyWith({bool? isVisible}) => ReportColumn(
    id: id,
    name: name,
    isDefault: isDefault,
    isVisible: isVisible ?? this.isVisible,
  );
}

// Service to manage purchase report column visibility settings.
// Cloud: users/{ownerId}/settings/purchase_report_columns (+ SharedPreferences cache).
class PurchaseReportSettingsService {
  PurchaseReportSettingsService._();
  static final PurchaseReportSettingsService instance =
      PurchaseReportSettingsService._();

  static const String _prefsPrefix =
      ReportColumnSettingsSync.purchasePrefsPrefix;
  static const String _firestoreDocId =
      ReportColumnSettingsSync.purchaseReportDocId;

  // Default columns for purchase report
  static const List<Map<String, dynamic>> _defaultColumns = [
    {'id': 'sr_no', 'name': 'Sr No', 'isDefault': true, 'isVisible': true},
    {
      'id': 'product_name',
      'name': 'Product Name',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'batch_number',
      'name': 'Batch',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'hsn_code',
      'name': 'HSN Code',
      'isDefault': true,
      'isVisible': true,
    },
    {'id': 'company', 'name': 'Company', 'isDefault': true, 'isVisible': true},
    {
      'id': 'supplier',
      'name': 'Supplier',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'purchase_date',
      'name': 'Purchase Date',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'quantity',
      'name': 'Quantity',
      'isDefault': true,
      'isVisible': true,
    },
    {'id': 'stock', 'name': 'Stock', 'isDefault': true, 'isVisible': true},
    {
      'id': 'purchase_price',
      'name': 'Purchase Price',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'selling_price',
      'name': 'Selling Price',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'total', 'name': 'Total', 'isDefault': true, 'isVisible': true},
    {'id': 'unit', 'name': 'Unit', 'isDefault': true, 'isVisible': false},
    {
      'id': 'production_date',
      'name': 'Production Date',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': 'expiry_date',
      'name': 'Expiry Date',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': 'warranty',
      'name': 'Warranty',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'notes', 'name': 'Notes', 'isDefault': true, 'isVisible': false},
  ];

  List<ReportColumn> _columns = [];
  bool _initialized = false;
  String? _loadedOwnerId;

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

  // Get all report columns (default + custom)
  List<ReportColumn> get columns => List.unmodifiable(_columns);

  // Get only visible columns
  List<ReportColumn> get visibleColumns =>
      _columns.where((c) => c.isVisible).toList();

  // Check if a column is visible by ID
  bool isColumnVisible(String columnId) {
    final column = _columns.firstWhere(
      (c) => c.id == columnId,
      orElse: () => ReportColumn(id: columnId, name: '', isVisible: false),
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

  // Load columns from Firestore or SharedPreferences
  Future<void> _loadColumns() async {
    try {
      final docRef = _settingsDoc;
      if (docRef != null) {
        try {
          final doc = await docRef
              .get(const GetOptions(source: Source.serverAndCache))
              .timeout(const Duration(seconds: 5));

          if (doc.exists && doc.data() != null) {
            final data = doc.data()! as Map<String, dynamic>;
            final savedColumns =
                (data['columns'] as List<dynamic>?)
                    ?.map(
                      (e) => ReportColumn.fromJson(e as Map<String, dynamic>),
                    )
                    .toList() ??
                [];

            _columns = _mergeWithDefaults(savedColumns);
            debugPrint(
              '[PurchaseReportSettings] Loaded ${_columns.length} columns from Firestore',
            );
            await _saveToPrefs();
            return;
          }
        } catch (e) {
          debugPrint(
            '[PurchaseReportSettings] Firestore load failed (using cache): $e',
          );
        }
      }

      final fromPrefs = await _loadFromPrefs();
      if (fromPrefs != null) {
        _columns = fromPrefs;
        debugPrint(
          '[PurchaseReportSettings] Loaded ${_columns.length} columns from SharedPreferences',
        );
        if (docRef != null) {
          await _saveToFirestore();
        }
      } else {
        _columns = _defaultColumns
            .map((e) => ReportColumn.fromJson(e))
            .toList();
        _addCustomColumns();

        debugPrint(
          '[PurchaseReportSettings] Initialized with ${_columns.length} default columns',
        );
      }
    } catch (e) {
      debugPrint('[PurchaseReportSettings] Error loading columns: $e');
      _columns = _defaultColumns
          .map((e) => ReportColumn.fromJson(e))
          .toList();
      _addCustomColumns();
    }
  }

  List<ReportColumn> _mergeWithDefaults(List<ReportColumn> saved) {
    final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
      defaults: _defaultColumns,
      saved: saved.map((c) => c.toJson()).toList(),
    );
    final result = merged.map(ReportColumn.fromJson).toList(growable: true);
    _addCustomColumnsToList(result);
    return result;
  }

  void _addCustomColumns() {
    _addCustomColumnsToList(_columns);
  }

  void _addCustomColumnsToList(List<ReportColumn> list) {
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    for (final custom in customColumns) {
      if (!list.any((c) => c.id == 'custom_${custom.id}')) {
        list.add(
          ReportColumn(
            id: 'custom_${custom.id}',
            name: custom.name,
            isDefault: false,
            isVisible: false,
          ),
        );
      }
    }
  }

  // Refresh custom columns (call when custom columns change)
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

  Future<void> _saveColumns() async {
    await _saveToPrefs();
    await _saveToFirestore();
  }

  Future<void> _saveToFirestore() async {
    try {
      final docRef = _settingsDoc;
      if (docRef == null) return;
      await docRef.set({
        'columns': _columns.map((c) => c.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('[PurchaseReportSettings] Saved to Firestore');
    } catch (e) {
      debugPrint('[PurchaseReportSettings] Error saving to Firestore: $e');
    }
  }

  Future<List<ReportColumn>?> _loadFromPrefs() async {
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
              ?.map((e) => ReportColumn.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [];
      return _mergeWithDefaults(savedColumns);
    } catch (e) {
      debugPrint('[PurchaseReportSettings] Error loading prefs: $e');
      return null;
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scopedKey =
          ReportColumnSettingsSync.prefsKey(_prefsPrefix, _ownerId);
      await prefs.setString(
        scopedKey,
        jsonEncode({'columns': _columns.map((c) => c.toJson()).toList()}),
      );
    } catch (e) {
      debugPrint('[PurchaseReportSettings] Error saving to prefs: $e');
    }
  }

  // Reset to defaults
  Future<void> resetToDefaults() async {
    _columns = _defaultColumns.map((e) => ReportColumn.fromJson(e)).toList();
    _addCustomColumns();
    await _saveColumns();
  }
}
