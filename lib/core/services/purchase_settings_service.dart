import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/tenant_context.dart';

class PurchaseSettingsService extends ChangeNotifier {
  static const String _showManufacturingDateKey = 'purchase_show_manufacturing_date';
  static const String _showExpiryDateKey = 'purchase_show_expiry_date';
  static const String availableUnitsPrefsKey = 'purchase_available_units';
  static const String defaultUnitPrefsKey = 'purchase_default_unit';
  static const String customUnitsPrefsKey = 'purchase_custom_units';
  static const String _availableUnitsKey = availableUnitsPrefsKey;
  static const String _defaultUnitKey = defaultUnitPrefsKey;
  static const String _customUnitsKey = customUnitsPrefsKey;
  static const String _showWarrantyKey = 'purchase_show_warranty';
  static const String _warrantyOptionsKey = 'purchase_warranty_options';
  static const String _defaultWarrantyKey = 'purchase_default_warranty';
  static const String _showBatchNumberKey = 'purchase_show_batch_number';
  static const String _useFefoKey = 'purchase_use_fefo';
  static const String _differentSaleUnitKey = 'purchase_different_sale_unit';

  /// Fired after local available/custom/default unit writes so the synced
  /// catalog can persist selection to Firestore. Skipped while applying cloud.
  static Future<void> Function()? unitSelectionSyncHook;
  
  /// Seed names for an empty [UnitCatalogService] only.
  /// Purchase Settings chips come from the synced catalog, not this list.
  static const List<String> builtInUnits = [
    'Item',
    'Qty',
    'Kg',
    'Grams',
    'mg',
    'Feet',
    'Meter',
    'inches',
    'cm',
    'Ltr',
    'Ml',
    'Pcs',
    'Tablet',
    'Strip',
    'Bag',
    'Box',
    'Dozen',
  ];
  
  // Built-in warranty options (in months, 0 = No Warranty)
  static const List<int> builtInWarrantyOptions = [0, 3, 6, 12, 24, 36];
  
  static PurchaseSettingsService? _instance;
  
  bool _showManufacturingDate = true;
  bool _showExpiryDate = true;
  bool _showWarranty = false;
  /// Manufacturer batch/lot on purchase form. Opt-in (medical/pharmacy).
  bool _showBatchNumber = false;
  /// When true, sell earliest-expiring stock first (FEFO). Otherwise FIFO by purchase date.
  bool _useFefo = false;
  /// Buy in one unit (Kg) and sell in another (Meter). Opt-in.
  bool _differentSaleUnit = false;
  /// Defaults for new installs. Store roles refine via Settings → Available Units.
  static const List<String> defaultAvailableUnits = [
    'Item',
    'Qty',
    'Kg',
    'Grams',
    'Ltr',
    'Pcs',
  ];

  List<String> _availableUnits = List<String>.from(defaultAvailableUnits);
  List<String> _customUnits = []; // User-added custom units
  String _defaultUnit = 'Item';
  List<int> _warrantyOptions = [0, 3, 6, 12]; // Available warranty options
  int _defaultWarranty = 0; // Default warranty in months (0 = No Warranty)
  
  PurchaseSettingsService._();
  
  static PurchaseSettingsService get instance {
    _instance ??= PurchaseSettingsService._();
    return _instance!;
  }

  bool _suppressUnitCloudSync = false;

  String get _unitPrefsScope => TenantContext.dataOwnerIdOrNull ?? 'anonymous';

  String _scopedUnitKey(String base) => '${base}_$_unitPrefsScope';

  bool _allowLegacyUnscoped(SharedPreferences prefs) {
    final owner = TenantContext.dataOwnerIdOrNull;
    if (owner == null || owner.isEmpty) return true;
    final bound = prefs.getString('local_data_owner_id');
    return bound == null || bound.isEmpty || bound == owner;
  }

  List<String>? _readUnitList(SharedPreferences prefs, String base) {
    final scoped = prefs.getStringList(_scopedUnitKey(base));
    if (scoped != null) return scoped;
    // Same-shop upgrade only. A different bound owner must not inherit chips.
    if (!_allowLegacyUnscoped(prefs)) return null;
    return prefs.getStringList(base);
  }

  String? _readUnitString(SharedPreferences prefs, String base) {
    final scoped = prefs.getString(_scopedUnitKey(base));
    if (scoped != null) return scoped;
    if (!_allowLegacyUnscoped(prefs)) return null;
    return prefs.getString(base);
  }

  Future<void> _writeUnitPrefs(SharedPreferences prefs) async {
    await prefs.setStringList(_scopedUnitKey(_availableUnitsKey), _availableUnits);
    await prefs.setStringList(_scopedUnitKey(_customUnitsKey), _customUnits);
    await prefs.setString(_scopedUnitKey(_defaultUnitKey), _defaultUnit);
    // Keep legacy unscoped keys for the current shop's older builds.
    await prefs.setStringList(_availableUnitsKey, _availableUnits);
    await prefs.setStringList(_customUnitsKey, _customUnits);
    await prefs.setString(_defaultUnitKey, _defaultUnit);
  }

  Future<void> _notifyUnitSelectionChanged() async {
    if (_suppressUnitCloudSync) return;
    final hook = unitSelectionSyncHook;
    if (hook == null) return;
    try {
      await hook();
    } catch (e) {
      debugPrint('[PurchaseSettings] unit selection cloud sync failed: $e');
    }
  }
  
  bool get showManufacturingDate => _showManufacturingDate;
  bool get showExpiryDate => _showExpiryDate;
  bool get showWarranty => _showWarranty;
  bool get showBatchNumber => _showBatchNumber;
  bool get useFefo => _useFefo;
  bool get differentSaleUnit => _differentSaleUnit;
  List<String> get availableUnits => _availableUnits;
  List<String> get customUnits => _customUnits;
  String get defaultUnit => _defaultUnit;
  List<int> get warrantyOptions => _warrantyOptions;
  int get defaultWarranty => _defaultWarranty;
  
  // Get all units (built-in + custom)
  List<String> get allUnits => [...builtInUnits, ..._customUnits];
  
  // Get all warranty options
  List<int> get allWarrantyOptions => builtInWarrantyOptions;

  /// Case/space-insensitive unit name equality (catalog chips vs prefs).
  static bool unitNamesMatch(String a, String b) {
    return a.trim().toLowerCase() == b.trim().toLowerCase();
  }

  static bool listHasUnit(Iterable<String> units, String unit) {
    final needle = unit.trim().toLowerCase();
    if (needle.isEmpty) return false;
    return units.any((u) => u.trim().toLowerCase() == needle);
  }

  /// Prefer the spelling already stored in [units]; otherwise trimmed [unit].
  static String? canonicalUnitIn(Iterable<String> units, String unit) {
    final needle = unit.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final u in units) {
      if (u.trim().toLowerCase() == needle) return u;
    }
    return null;
  }

  /// Keep first spelling of each unit (case-insensitive).
  static List<String> dedupeUnits(Iterable<String> units) {
    final out = <String>[];
    for (final u in units) {
      final t = u.trim();
      if (t.isEmpty) continue;
      if (!listHasUnit(out, t)) out.add(t);
    }
    return out;
  }
  
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _showManufacturingDate = prefs.getBool(_showManufacturingDateKey) ?? true;
    _showExpiryDate = prefs.getBool(_showExpiryDateKey) ?? true;
    _showWarranty = prefs.getBool(_showWarrantyKey) ?? false;
    _showBatchNumber = prefs.getBool(_showBatchNumberKey) ?? false;
    _useFefo = prefs.getBool(_useFefoKey) ?? false;
    _differentSaleUnit = prefs.getBool(_differentSaleUnitKey) ?? false;

    // Reset so a missing key after account switch cannot keep the prior shop.
    _customUnits = [];
    _availableUnits = List<String>.from(defaultAvailableUnits);
    _defaultUnit = 'Item';

    // Load custom units first
    final savedCustomUnits = _readUnitList(prefs, _customUnitsKey);
    if (savedCustomUnits != null) {
      _customUnits = dedupeUnits(savedCustomUnits);
    }
    
    // Load available units — respect user selection; do not force-add packs.
    final savedUnits = _readUnitList(prefs, _availableUnitsKey);
    if (savedUnits != null && savedUnits.isNotEmpty) {
      _availableUnits = dedupeUnits(savedUnits);
    }
    
    // Load default unit
    _defaultUnit = _readUnitString(prefs, _defaultUnitKey) ?? 'Item';
    // Ensure default unit is in available units (case-insensitive).
    final canonicalDefault = canonicalUnitIn(_availableUnits, _defaultUnit);
    if (canonicalDefault != null) {
      _defaultUnit = canonicalDefault;
    } else {
      _defaultUnit = _availableUnits.isNotEmpty ? _availableUnits.first : 'Item';
    }
    
    // Load warranty options
    final savedWarrantyOptions = prefs.getStringList(_warrantyOptionsKey);
    if (savedWarrantyOptions != null && savedWarrantyOptions.isNotEmpty) {
      _warrantyOptions = savedWarrantyOptions.map((e) => int.tryParse(e) ?? 0).toList();
    }
    
    // Load default warranty
    _defaultWarranty = prefs.getInt(_defaultWarrantyKey) ?? 0;
    if (!_warrantyOptions.contains(_defaultWarranty)) {
      _defaultWarranty = _warrantyOptions.isNotEmpty ? _warrantyOptions.first : 0;
    }
  }

  /// Re-read owner-scoped unit prefs after login / account switch.
  Future<void> reload() async {
    await init();
    notifyListeners();
  }

  /// Apply Firestore / catalog selection without writing the cloud again.
  Future<void> applySyncedUnitSelection({
    required List<String> availableUnits,
    required List<String> customUnits,
    String? defaultUnit,
  }) async {
    _suppressUnitCloudSync = true;
    try {
      _customUnits = dedupeUnits(customUnits);
      final nextAvailable = dedupeUnits(availableUnits);
      _availableUnits = nextAvailable.isNotEmpty
          ? nextAvailable
          : List<String>.from(defaultAvailableUnits);
      final preferred = (defaultUnit ?? _defaultUnit).trim();
      final canonicalDefault = canonicalUnitIn(_availableUnits, preferred);
      _defaultUnit = canonicalDefault ??
          (_availableUnits.isNotEmpty ? _availableUnits.first : 'Item');
      final prefs = await SharedPreferences.getInstance();
      await _writeUnitPrefs(prefs);
      notifyListeners();
    } finally {
      _suppressUnitCloudSync = false;
    }
  }
  
  Future<void> setShowManufacturingDate(bool value) async {
    _showManufacturingDate = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showManufacturingDateKey, value);
    notifyListeners();
  }
  
  Future<void> setShowExpiryDate(bool value) async {
    _showExpiryDate = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showExpiryDateKey, value);
    notifyListeners();
  }
  
  Future<void> setShowWarranty(bool value) async {
    _showWarranty = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showWarrantyKey, value);
    notifyListeners();
  }

  Future<void> setShowBatchNumber(bool value) async {
    _showBatchNumber = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showBatchNumberKey, value);
    notifyListeners();
  }

  Future<void> setUseFefo(bool value) async {
    _useFefo = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useFefoKey, value);
    notifyListeners();
  }

  Future<void> setDifferentSaleUnit(bool value) async {
    _differentSaleUnit = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_differentSaleUnitKey, value);
    notifyListeners();
  }
  
  Future<void> setWarrantyOptions(List<int> options) async {
    _warrantyOptions = options;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_warrantyOptionsKey, options.map((e) => e.toString()).toList());
    
    // If default warranty is no longer available, update it
    if (!_warrantyOptions.contains(_defaultWarranty)) {
      _defaultWarranty = _warrantyOptions.isNotEmpty ? _warrantyOptions.first : 0;
      await prefs.setInt(_defaultWarrantyKey, _defaultWarranty);
    }
    notifyListeners();
  }
  
  Future<void> setDefaultWarranty(int months) async {
    if (_warrantyOptions.contains(months)) {
      _defaultWarranty = months;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_defaultWarrantyKey, months);
      notifyListeners();
    }
  }
  
  String getWarrantyLabel(int months) {
    if (months == 0) return 'No Warranty';
    if (months == 1) return '1 Month';
    if (months < 12) return '$months Months';
    if (months == 12) return '1 Year';
    if (months == 24) return '2 Years';
    if (months == 36) return '3 Years';
    return '$months Months';
  }
  
  Future<void> setAvailableUnits(List<String> units) async {
    _availableUnits = dedupeUnits(units);
    final prefs = await SharedPreferences.getInstance();
    
    // If default unit is no longer available, update it (case-insensitive).
    final canonicalDefault = canonicalUnitIn(_availableUnits, _defaultUnit);
    if (canonicalDefault != null) {
      _defaultUnit = canonicalDefault;
    } else {
      _defaultUnit = _availableUnits.isNotEmpty ? _availableUnits.first : 'Item';
    }
    await _writeUnitPrefs(prefs);
    notifyListeners();
    await _notifyUnitSelectionChanged();
  }
  
  Future<void> setDefaultUnit(String unit) async {
    final canonical = canonicalUnitIn(_availableUnits, unit);
    if (canonical == null) return;
    _defaultUnit = canonical;
    final prefs = await SharedPreferences.getInstance();
    await _writeUnitPrefs(prefs);
    notifyListeners();
    await _notifyUnitSelectionChanged();
  }
  
  bool isUnitAvailable(String unit) => listHasUnit(_availableUnits, unit);
  
  bool isCustomUnit(String unit) => listHasUnit(_customUnits, unit);
  
  Future<void> addCustomUnit(String unit) async {
    final trimmedUnit = unit.trim();
    if (trimmedUnit.isEmpty) return;

    // Case-insensitive duplicate check (built-in or custom).
    final needle = trimmedUnit.toLowerCase();
    if (builtInUnits.any((u) => u.toLowerCase() == needle) ||
        _customUnits.any((u) => u.toLowerCase() == needle)) {
      // Still ensure it is available for chips if it was only a built-in.
      if (!_availableUnits.any((u) => u.toLowerCase() == needle)) {
        _availableUnits.add(trimmedUnit);
        final prefs = await SharedPreferences.getInstance();
        await _writeUnitPrefs(prefs);
        notifyListeners();
        await _notifyUnitSelectionChanged();
      }
      return;
    }

    _customUnits.add(trimmedUnit);
    _availableUnits.add(trimmedUnit); // Auto-add to available

    final prefs = await SharedPreferences.getInstance();
    await _writeUnitPrefs(prefs);
    notifyListeners();
    await _notifyUnitSelectionChanged();
  }
  
  Future<void> removeCustomUnit(String unit) async {
    if (!listHasUnit(_customUnits, unit)) return;
    
    // Don't allow removing if it's the default unit
    if (unitNamesMatch(_defaultUnit, unit)) return;

    _customUnits.removeWhere((u) => unitNamesMatch(u, unit));
    _availableUnits.removeWhere((u) => unitNamesMatch(u, unit));
    
    final prefs = await SharedPreferences.getInstance();
    await _writeUnitPrefs(prefs);
    notifyListeners();
    await _notifyUnitSelectionChanged();
  }
  
  Future<void> toggleUnit(String unit) async {
    if (listHasUnit(_availableUnits, unit)) {
      // Don't allow removing the last unit or the default unit
      if (_availableUnits.length > 1 && !unitNamesMatch(unit, _defaultUnit)) {
        _availableUnits.removeWhere((u) => unitNamesMatch(u, unit));
      }
    } else {
      final trimmed = unit.trim();
      if (trimmed.isNotEmpty) _availableUnits.add(trimmed);
    }
    final prefs = await SharedPreferences.getInstance();
    await _writeUnitPrefs(prefs);
    notifyListeners();
    await _notifyUnitSelectionChanged();
  }
}
