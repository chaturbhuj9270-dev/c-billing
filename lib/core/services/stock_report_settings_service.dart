import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/services/report_column_settings_sync.dart';
import 'product_settings_service.dart';

// Model for a stock report column configuration
class StockReportColumn {
  final String id;
  final String name;
  final bool isDefault; // true = built-in column, false = custom column
  bool isVisible;

  StockReportColumn({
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

  factory StockReportColumn.fromJson(Map<String, dynamic> json) =>
      StockReportColumn(
        id: json['id'] as String,
        name: json['name'] as String,
        isDefault: json['isDefault'] as bool? ?? true,
        isVisible: json['isVisible'] as bool? ?? true,
      );

  StockReportColumn copyWith({bool? isVisible}) => StockReportColumn(
    id: id,
    name: name,
    isDefault: isDefault,
    isVisible: isVisible ?? this.isVisible,
  );
}

// Service to manage stock report column visibility settings.
// Cloud: users/{ownerId}/settings/stock_report_columns (+ SharedPreferences cache).
class StockReportSettingsService {
  StockReportSettingsService._();
  static final StockReportSettingsService instance =
      StockReportSettingsService._();

  static const String _prefsPrefix = ReportColumnSettingsSync.stockPrefsPrefix;
  static const String _firestoreDocId =
      ReportColumnSettingsSync.stockReportDocId;

  // Default columns for stock report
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
      'id': 'category',
      'name': 'Category',
      'isDefault': true,
      'isVisible': true,
    },
    {'id': 'company', 'name': 'Company', 'isDefault': true, 'isVisible': true},
    {
      'id': 'hsn_code',
      'name': 'HSN Code',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': 'purchase_price',
      'name': 'Purchase Price',
      'isDefault': true,
      'isVisible': false,
    },
    {
      'id': 'selling_price',
      'name': 'Selling Price',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'stock', 'name': 'Stock', 'isDefault': true, 'isVisible': true},
    {
      'id': 'stock_value',
      'name': 'Stock Value',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'status', 'name': 'Status', 'isDefault': true, 'isVisible': true},
    {
      'id': 'order_qty',
      'name': 'Order Qty',
      'isDefault': true,
      'isVisible': true,
    },
    {
      'id': 'supplier',
      'name': 'Supplier',
      'isDefault': true,
      'isVisible': false,
    },
    {'id': 'cgst', 'name': 'CGST %', 'isDefault': true, 'isVisible': false},
    {'id': 'sgst', 'name': 'SGST %', 'isDefault': true, 'isVisible': false},
  ];

  List<StockReportColumn> _columns = [];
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
  List<StockReportColumn> get columns => List.unmodifiable(_columns);

  // Get only visible columns
  List<StockReportColumn> get visibleColumns =>
      _columns.where((c) => c.isVisible).toList();

  // Check if a column is visible by ID
  bool isColumnVisible(String columnId) {
    // Return default visibility if not initialized
    if (!_initialized || _columns.isEmpty) {
      final defaultCol = _defaultColumns.firstWhere(
        (c) => c['id'] == columnId,
        orElse: () => {'isVisible': false},
      );
      return defaultCol['isVisible'] as bool? ?? false;
    }

    final column = _columns.firstWhere(
      (c) => c.id == columnId,
      orElse: () =>
          StockReportColumn(id: columnId, name: '', isVisible: false),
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
                      (e) =>
                          StockReportColumn.fromJson(e as Map<String, dynamic>),
                    )
                    .toList() ??
                [];

            _columns = _mergeWithDefaults(savedColumns);
            debugPrint(
              '[StockReportSettings] Loaded ${_columns.length} columns from Firestore',
            );
            await _saveToPrefs();
            return;
          }
        } catch (e) {
          debugPrint(
            '[StockReportSettings] Firestore load failed (using cache): $e',
          );
        }
      }

      final fromPrefs = await _loadFromPrefs();
      if (fromPrefs != null) {
        _columns = fromPrefs;
        debugPrint(
          '[StockReportSettings] Loaded ${_columns.length} columns from SharedPreferences',
        );
        if (docRef != null) {
          await _saveToFirestore();
        }
      } else {
        _columns = _defaultColumns
            .map((e) => StockReportColumn.fromJson(e))
            .toList();
        _addCustomColumns();

        debugPrint(
          '[StockReportSettings] Initialized with ${_columns.length} default columns',
        );
      }
    } catch (e) {
      debugPrint('[StockReportSettings] Error loading columns: $e');
      _columns = _defaultColumns
          .map((e) => StockReportColumn.fromJson(e))
          .toList();
      _addCustomColumns();
    }
  }

  List<StockReportColumn> _mergeWithDefaults(List<StockReportColumn> saved) {
    final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
      defaults: _defaultColumns,
      saved: saved.map((c) => c.toJson()).toList(),
    );
    final result =
        merged.map(StockReportColumn.fromJson).toList(growable: true);
    _addCustomColumnsToList(result);
    return result;
  }

  void _addCustomColumns() {
    _addCustomColumnsToList(_columns);
  }

  void _addCustomColumnsToList(List<StockReportColumn> list) {
    final customColumns = ProductSettingsService.instance.activeCustomColumns;
    for (final custom in customColumns) {
      if (!list.any((c) => c.id == 'custom_${custom.id}')) {
        list.add(
          StockReportColumn(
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
      debugPrint('[StockReportSettings] Saved to Firestore');
    } catch (e) {
      debugPrint('[StockReportSettings] Error saving to Firestore: $e');
    }
  }

  Future<List<StockReportColumn>?> _loadFromPrefs() async {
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
                (e) => StockReportColumn.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [];
      return _mergeWithDefaults(savedColumns);
    } catch (e) {
      debugPrint('[StockReportSettings] Error loading prefs: $e');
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
      debugPrint('[StockReportSettings] Error saving to prefs: $e');
    }
  }

  // Reset to defaults
  Future<void> resetToDefaults() async {
    _columns = _defaultColumns
        .map((e) => StockReportColumn.fromJson(e))
        .toList();
    _addCustomColumns();
    await _saveColumns();
  }
}
