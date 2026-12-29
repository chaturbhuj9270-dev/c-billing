import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';

/// One nested level inside a master unit: [qty] of [unit] in its parent.
/// [qty] is only the shop's usual count; each product can use its own.
class UnitChainStep {
  final String unit;
  final int? qty;

  /// A product's own sale price for one [unit]. Never saved in the shop catalog.
  final double? salesPrice;

  const UnitChainStep({required this.unit, this.qty, this.salesPrice});

  Map<String, dynamic> toJson() => {
        'unit': unit.trim(),
        if (qty != null) 'qty': qty,
      };

  static List<UnitChainStep> decode(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map && '${e['unit'] ?? ''}'.trim().isNotEmpty)
          UnitChainStep(
            unit: '${e['unit']}'.trim(),
            qty: e['qty'] is num ? (e['qty'] as num).toInt() : null,
          ),
    ];
  }
}

/// Shop unit definition (synced like product custom columns).
class UnitDefinition {
  final String id;
  final String name;
  final bool isActive;
  /// When true, selecting this unit on product/purchase opens pack↔base UI.
  final bool isPackContainer;
  /// Suggested stock/subunit inside this pack (e.g. Carton → Bottle).
  /// Only meaningful when [isPackContainer] is true. Old docs omit it.
  final String? defaultSubUnit;
  /// Nested levels inside this master, biggest first (Box, Bottle, ml). The
  /// last one equals [defaultSubUnit]. Old docs omit it.
  final List<UnitChainStep> children;
  final bool isBuiltIn;

  const UnitDefinition({
    required this.id,
    required this.name,
    this.isActive = true,
    this.isPackContainer = false,
    this.defaultSubUnit,
    this.children = const [],
    this.isBuiltIn = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isActive': isActive,
        'isPackContainer': isPackContainer,
        if (defaultSubUnit != null && defaultSubUnit!.trim().isNotEmpty)
          'defaultSubUnit': defaultSubUnit!.trim(),
        if (children.isNotEmpty)
          'children': children.map((c) => c.toJson()).toList(),
        'isBuiltIn': isBuiltIn,
      };

  factory UnitDefinition.fromJson(Map<String, dynamic> json) => UnitDefinition(
        id: json['id'] as String? ?? '',
        name: (json['name'] as String? ?? '').trim(),
        isActive: json['isActive'] as bool? ?? true,
        isPackContainer: json['isPackContainer'] as bool? ?? false,
        defaultSubUnit: (json['defaultSubUnit'] as String?)?.trim(),
        children: UnitChainStep.decode(json['children']),
        isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      );

  UnitDefinition copyWith({
    String? id,
    String? name,
    bool? isActive,
    bool? isPackContainer,
    String? defaultSubUnit,
    bool clearDefaultSubUnit = false,
    List<UnitChainStep>? children,
    bool? isBuiltIn,
  }) =>
      UnitDefinition(
        id: id ?? this.id,
        name: name ?? this.name,
        isActive: isActive ?? this.isActive,
        isPackContainer: isPackContainer ?? this.isPackContainer,
        defaultSubUnit: clearDefaultSubUnit
            ? null
            : (defaultSubUnit ?? this.defaultSubUnit),
        children: children ?? this.children,
        isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      );
}

/// Per-product alternate UOM row (stored in [uomConversionsJson]).
/// [factorToStock] = stock units in one of this UOM (e.g. 1 Kg = 8.5 Meter).
class ProductUomConversion {
  final String unit;
  final double factorToStock;
  final double? salesPrice;
  final double? purchasePrice;
  /// True for a nested pack level (Bottle in Bunch → Box → Bottle → ml),
  /// false for a free alternate unit. Old rows omit it.
  final bool isLevel;
  /// True when billing offers this unit too (Feet for cable kept in Meter).
  /// With no [salesPrice] it sells at the stock-unit price × [factorToStock].
  final bool isSaleUnit;

  const ProductUomConversion({
    required this.unit,
    required this.factorToStock,
    this.salesPrice,
    this.purchasePrice,
    this.isLevel = false,
    this.isSaleUnit = false,
  });

  /// Price of one [unit]: its own, else the stock-unit price for its size,
  /// rounded to paise so printed quantity × rate matches the line amount.
  double salePriceFrom(double stockUnitPrice) {
    final own = salesPrice ?? 0;
    if (own > 0) return own;
    final auto = stockUnitPrice * factorToStock;
    return auto >= 1 ? (auto * 100).roundToDouble() / 100 : auto;
  }

  Map<String, dynamic> toJson() => {
        'unit': unit,
        'factorToStock': factorToStock,
        if (salesPrice != null) 'salesPrice': salesPrice,
        if (purchasePrice != null) 'purchasePrice': purchasePrice,
        if (isLevel) 'level': true,
        if (isSaleUnit) 'sale': true,
      };

  factory ProductUomConversion.fromJson(Map<String, dynamic> json) =>
      ProductUomConversion(
        unit: (json['unit'] as String? ?? '').trim(),
        factorToStock: (json['factorToStock'] as num?)?.toDouble() ?? 1,
        salesPrice: (json['salesPrice'] as num?)?.toDouble(),
        purchasePrice: (json['purchasePrice'] as num?)?.toDouble(),
        isLevel: json['level'] == true,
        isSaleUnit: json['sale'] == true,
      );

  static List<ProductUomConversion> decode(String? json) {
    if (json == null || json.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(json);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => ProductUomConversion.fromJson(
                Map<String, dynamic>.from(e),
              ))
          .where((c) => c.unit.isNotEmpty && c.factorToStock > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static String? encode(List<ProductUomConversion> rows) {
    if (rows.isEmpty) return null;
    return jsonEncode(rows.map((e) => e.toJson()).toList());
  }
}

/// Firestore-synced unit catalog for the shop (custom-fields pattern).
class UnitCatalogService extends ChangeNotifier {
  static const String _localCacheKey = 'unit_catalog_cache';
  static const String _firestoreCollection = 'product_settings';
  static const String _unitsDoc = 'units';
  static const String _legacyMigratedKey = 'unit_catalog_legacy_migrated';

  /// Built-in pack containers (pharmacy / wholesale).
  /// Public for heal/tests; purchase/billing treat these names as packs even
  /// when a stale catalog row cleared [UnitDefinition.isPackContainer].
  static const Set<String> defaultPackNames = {
    'Strip',
    'Bag',
    'Box',
    'Dozen',
  };

  static const Set<String> _defaultPackNames = defaultPackNames;

  /// True for Strip/Bag/Box/Dozen (case-insensitive).
  static bool isBuiltInPackName(String? unit) {
    final needle = unit?.trim().toLowerCase();
    if (needle == null || needle.isEmpty) return false;
    return _defaultPackNames.any((p) => p.toLowerCase() == needle);
  }

  /// Repairs stale catalog rows where a built-in pack lost its flag/subunit
  /// (e.g. old Firestore docs omitted [isPackContainer] → false). Pure — no I/O.
  static List<UnitDefinition> repairBuiltInPackDefinitions(
    List<UnitDefinition> units,
  ) {
    if (units.isEmpty) return units;
    var changed = false;
    final out = <UnitDefinition>[];
    for (final u in units) {
      if (!isBuiltInPackName(u.name)) {
        out.add(u);
        continue;
      }
      final sub = u.defaultSubUnit?.trim();
      final needPack = !u.isPackContainer;
      final needSub = sub == null || sub.isEmpty;
      if (!needPack && !needSub) {
        out.add(u);
        continue;
      }
      changed = true;
      out.add(
        u.copyWith(
          isPackContainer: true,
          defaultSubUnit: needSub ? _builtInDefaultSubUnit(u.name) : u.defaultSubUnit,
        ),
      );
    }
    return changed ? out : units;
  }

  static List<String>? stringListFrom(dynamic raw) {
    if (raw is! List) return null;
    final out = <String>[];
    for (final e in raw) {
      final t = e?.toString().trim() ?? '';
      if (t.isNotEmpty) out.add(t);
    }
    return out;
  }

  /// Custom (non built-in) names currently stored in [catalog].
  static List<String> customNamesFromCatalog(List<UnitDefinition> catalog) {
    final out = <String>[];
    for (final u in catalog) {
      final name = u.name.trim();
      if (name.isEmpty || u.isBuiltIn) continue;
      if (PurchaseSettingsService.builtInUnits.any(
        (b) => b.toLowerCase() == name.toLowerCase(),
      )) {
        continue;
      }
      if (!PurchaseSettingsService.listHasUnit(out, name)) out.add(name);
    }
    return out;
  }

  /// Chip membership for Add Purchase after a catalog hydrate.
  /// Cloud [availableUnits] wins when present. Legacy docs keep local chips,
  /// drop catalog-inactive names, and add missing active custom units.
  static List<String> resolveSyncedAvailableUnits({
    required List<UnitDefinition> catalog,
    required List<String> localAvailable,
    List<String>? cloudAvailable,
  }) {
    final catalogNames = catalog
        .map((u) => u.name.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    final next = <String>[];
    if (cloudAvailable != null && cloudAvailable.isNotEmpty) {
      for (final name in cloudAvailable) {
        final canon =
            PurchaseSettingsService.canonicalUnitIn(catalogNames, name) ??
                name.trim();
        if (canon.isEmpty) continue;
        if (!PurchaseSettingsService.listHasUnit(next, canon)) next.add(canon);
      }
      // Active customs missing from an older selection payload still show.
      for (final u in catalog) {
        if (!u.isActive) continue;
        final name = u.name.trim();
        if (name.isEmpty) continue;
        final isBuiltIn = u.isBuiltIn ||
            PurchaseSettingsService.builtInUnits.any(
              (b) => b.toLowerCase() == name.toLowerCase(),
            );
        if (!isBuiltIn &&
            !PurchaseSettingsService.listHasUnit(next, name)) {
          next.add(name);
        }
      }
    } else {
      next.addAll(localAvailable);
      final inactive = catalog
          .where((u) => !u.isActive && u.name.trim().isNotEmpty)
          .map((u) => u.name)
          .toList();
      next.removeWhere(
        (n) => PurchaseSettingsService.listHasUnit(inactive, n),
      );
      for (final u in catalog) {
        if (!u.isActive) continue;
        final name = u.name.trim();
        if (name.isEmpty) continue;
        final isBuiltIn = u.isBuiltIn ||
            PurchaseSettingsService.builtInUnits.any(
              (b) => b.toLowerCase() == name.toLowerCase(),
            );
        if (!isBuiltIn &&
            !PurchaseSettingsService.listHasUnit(next, name)) {
          next.add(name);
        }
      }
    }
    final deduped = PurchaseSettingsService.dedupeUnits(next);
    if (deduped.isNotEmpty) return deduped;
    if (localAvailable.isNotEmpty) {
      return PurchaseSettingsService.dedupeUnits(localAvailable);
    }
    return List<String>.from(PurchaseSettingsService.defaultAvailableUnits);
  }

  /// True when local chips are still the install defaults with no customs.
  /// Used so a second device does not upload those defaults over a shop catalog.
  static bool looksLikeDefaultUnitSelection({
    required List<String> available,
    required List<String> custom,
  }) {
    if (custom.isNotEmpty) return false;
    final defaults = PurchaseSettingsService.defaultAvailableUnits;
    if (available.length != defaults.length) return false;
    for (final d in defaults) {
      if (!PurchaseSettingsService.listHasUnit(available, d)) return false;
    }
    return true;
  }

  static UnitCatalogService? _instance;

  List<UnitDefinition> _units = [];
  bool _isLoading = false;
  String? _currentUserId;
  List<String>? _cachedAvailableUnits;
  String? _cachedDefaultUnit;
  List<String>? _cachedCustomUnits;
  bool _hydratingFromCloud = false;
  List<String>? _hydrateAvailableUnits;
  String? _hydrateDefaultUnit;
  List<String>? _hydrateCustomUnits;

  UnitCatalogService._();

  static UnitCatalogService get instance {
    _instance ??= UnitCatalogService._();
    return _instance!;
  }

  List<UnitDefinition> get units => List.unmodifiable(_units);

  List<UnitDefinition> get activeUnits =>
      _units.where((u) => u.isActive && u.name.trim().isNotEmpty).toList();

  List<String> get activeUnitNames =>
      activeUnits.map((u) => u.name).toList(growable: false);

  List<String> get packContainerNames => activeUnits
      .where((u) => u.isPackContainer)
      .map((u) => u.name)
      .toList(growable: false);

  bool get isLoading => _isLoading;

  String? get _userId => TenantContext.dataOwnerIdOrNull;

  DocumentReference? get _userUnitsDoc {
    final uid = _userId;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection(_firestoreCollection)
        .doc(_unitsDoc);
  }

  Future<void> init() async {
    _isLoading = true;
    notifyListeners();
    try {
      final uid = _userId;
      if (uid == null) {
        await _loadFromLocalCache();
        if (_units.isEmpty) {
          _units = _buildDefaultCatalog(
            customNames: PurchaseSettingsService.instance.customUnits,
          );
          await _saveToLocalCache();
        } else {
          await _healBuiltInPackDefinitions();
        }
        await _applyCatalogSelectionToPurchaseSettings(
          cloudAvailable: _cachedAvailableUnits,
          cloudDefault: _cachedDefaultUnit,
          cloudCustom: _cachedCustomUnits,
        );
        return;
      }
      _currentUserId = uid;

      final doc = await _userUnitsDoc?.get();
      if (doc != null && doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data['units'] is List) {
          _units = (data['units'] as List)
              .whereType<Map>()
              .map((e) => UnitDefinition.fromJson(Map<String, dynamic>.from(e)))
              .where((u) => u.name.trim().isNotEmpty)
              .toList();
          final cloudAvailable = stringListFrom(data['availableUnits']);
          final cloudDefault = (data['defaultUnit'] as String?)?.trim();
          final cloudCustom = stringListFrom(data['customUnits']);
          // Seed/heal may persist the catalog. Keep this device's install
          // defaults from overwriting shop availableUnits during that write.
          _hydratingFromCloud = true;
          _hydrateAvailableUnits = cloudAvailable;
          _hydrateDefaultUnit = cloudDefault;
          _hydrateCustomUnits = cloudCustom;
          try {
            // Repair catalogs that were partially overwritten (e.g. only one
            // custom unit saved before built-ins were seeded).
            await ensureCatalogSeeded();
            await _healBuiltInPackDefinitions();
            await _applyCatalogSelectionToPurchaseSettings(
              cloudAvailable: cloudAvailable,
              cloudDefault: cloudDefault,
              cloudCustom: cloudCustom,
            );
          } finally {
            _hydratingFromCloud = false;
            _hydrateAvailableUnits = null;
            _hydrateDefaultUnit = null;
            _hydrateCustomUnits = null;
          }
          await _saveToLocalCache();
          // First device after upgrade: persist chips when this shop already
          // customized units. A fresh second device must not upload defaults.
          final missingCloudSelection =
              cloudAvailable == null || cloudAvailable.isEmpty;
          if (missingCloudSelection &&
              !looksLikeDefaultUnitSelection(
                available: PurchaseSettingsService.instance.availableUnits,
                custom: PurchaseSettingsService.instance.customUnits,
              )) {
            await _saveToFirestore();
          }
          return;
        }
      }

      await _loadFromLocalCache();
      if (_units.isEmpty) {
        await _migrateFromLegacyPrefs();
      }
      await _healBuiltInPackDefinitions();
      if (_units.isNotEmpty) {
        await _saveToFirestore();
        await _saveToLocalCache();
      }
      await _applyCatalogSelectionToPurchaseSettings(
        cloudAvailable: _cachedAvailableUnits,
        cloudDefault: _cachedDefaultUnit,
        cloudCustom: _cachedCustomUnits,
      );
    } catch (e) {
      debugPrint('[UnitCatalog] Error loading: $e');
      await _loadFromLocalCache();
      if (_units.isEmpty) {
        _units = _buildDefaultCatalog(
          customNames: PurchaseSettingsService.instance.customUnits,
        );
      }
      await _applyCatalogSelectionToPurchaseSettings(
        cloudAvailable: _cachedAvailableUnits,
        cloudDefault: _cachedDefaultUnit,
        cloudCustom: _cachedCustomUnits,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> reload() async {
    // Owner-scoped purchase chips first so ensureCatalogSeeded cannot merge
    // another account's leftover custom names into this shop catalog.
    await PurchaseSettingsService.instance.reload();
    final newUserId = _userId;
    if (newUserId != _currentUserId) {
      _units = [];
      _cachedAvailableUnits = null;
      _cachedDefaultUnit = null;
      _cachedCustomUnits = null;
      _currentUserId = newUserId;
    }
    await init();
  }

  /// Persist catalog + current purchase unit selection (default unit, chips).
  Future<void> persistShopUnits() async {
    await _persist();
  }

  bool isPackContainer(String? unit) {
    final needle = unit?.trim().toLowerCase();
    if (needle == null || needle.isEmpty) return false;
    for (final u in _units) {
      if (u.name.trim().toLowerCase() == needle) {
        // Pack flag only — availability is PurchaseSettingsService.isUnitAvailable.
        // Gating on isActive hid the chip after a unit was unchecked in Available
        // Units (migration sets isActive=false), so tapping Box looked like a no-op.
        if (u.isPackContainer) return true;
        // Stale catalogs (Firestore omitted isPackContainer → false) still treat
        // built-in Strip/Bag/Box/Dozen as packs so Add Purchase shows hierarchy.
        return isBuiltInPackName(needle);
      }
    }
    // Fallback before catalog init / for offline first paint.
    return isBuiltInPackName(needle);
  }

  UnitDefinition? findByName(String name) {
    final needle = name.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final u in _units) {
      if (u.name.trim().toLowerCase() == needle) return u;
    }
    return null;
  }

  /// Suggested subunit/stock unit for a pack/master unit (catalog first).
  String? defaultSubUnitFor(String? packUnit) {
    final def = findByName(packUnit ?? '');
    final sub = def?.defaultSubUnit?.trim();
    if (sub != null && sub.isNotEmpty) return sub;
    return null;
  }

  /// Nested levels configured for a master unit; empty when it has none.
  List<UnitChainStep> childrenOf(String? packUnit) =>
      findByName(packUnit ?? '')?.children ?? const [];

  /// Existing spelling wins, so typing "ml" reuses the built-in "Ml".
  String _canonicalName(String name) =>
      findByName(name)?.name.trim() ?? name.trim();

  List<UnitChainStep> _canonicalChildren(List<UnitChainStep> children) => [
        for (final c in children)
          UnitChainStep(unit: _canonicalName(c.unit), qty: c.qty),
      ];

  /// Creates missing chain units and makes every level selectable in purchase.
  Future<void> _ensureChildUnits(List<UnitChainStep> children) async {
    for (var i = 0; i < children.length; i++) {
      final name = children[i].unit.trim();
      if (findByName(name) == null) {
        _units.add(
          UnitDefinition(
            id: 'unit_${DateTime.now().millisecondsSinceEpoch}_c$i',
            name: name,
          ),
        );
        await PurchaseSettingsService.instance.addCustomUnit(name);
        continue;
      }
      final available = PurchaseSettingsService.instance.availableUnits;
      if (!PurchaseSettingsService.listHasUnit(available, name)) {
        await PurchaseSettingsService.instance.setAvailableUnits([
          ...available,
          name,
        ]);
      }
      final index = _units.indexWhere(
        (u) => u.name.trim().toLowerCase() == name.toLowerCase(),
      );
      _units[index] = _units[index].copyWith(isActive: true);
    }
  }

  /// Result of [addCustomUnit] so the UI never treats a silent no-op as success.
  static const String addResultOk = 'ok';
  static const String addResultEmpty = 'empty';
  static const String addResultExists = 'exists';
  static const String addResultSubunitRequired = 'subunit_required';
  static const String addResultSubunitSame = 'subunit_same';

  /// Persist [repairBuiltInPackDefinitions] when stale Strip/Bag/Box/Dozen rows
  /// lost their pack flag (Add Purchase then showed ₹/Strip only, no tablets-per-strip).
  Future<void> _healBuiltInPackDefinitions() async {
    final repaired = repairBuiltInPackDefinitions(_units);
    if (identical(repaired, _units)) return;
    _units = repaired;
    await _persist();
    notifyListeners();
  }

  /// Seeds built-ins (+ legacy customs) only when the catalog is empty.
  /// Existing shops manage their own catalog; we never force-add every
  /// built-in into a non-empty catalog. Legacy custom names missing from the
  /// catalog are still merged so old prefs are not lost.
  Future<void> ensureCatalogSeeded() async {
    if (_units.isEmpty) {
      _units = _buildDefaultCatalog(
        customNames: PurchaseSettingsService.instance.customUnits,
      );
      await _persist();
      notifyListeners();
      return;
    }
    var changed = false;
    // Pick up any PurchaseSettings custom names missing from catalog.
    for (final name in PurchaseSettingsService.instance.customUnits) {
      final trimmed = name.trim();
      if (trimmed.isEmpty || findByName(trimmed) != null) continue;
      _units.add(
        UnitDefinition(
          id: 'unit_${trimmed.toLowerCase().replaceAll(' ', '_')}',
          name: trimmed,
          isActive: true,
          isPackContainer: false,
          isBuiltIn: false,
        ),
      );
      changed = true;
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  /// All catalog unit names (including inactive) — settings chip source.
  List<String> get catalogUnitNames => _units
      .map((u) => u.name.trim())
      .where((n) => n.isNotEmpty)
      .toList(growable: false);

  /// Pack/container definitions currently marked in the catalog.
  List<UnitDefinition> get packContainerDefinitions =>
      _units.where((u) => u.isPackContainer && u.name.trim().isNotEmpty).toList();

  /// Adds a custom unit. Returns [addResultOk] or an error code.
  Future<String> addCustomUnit(
    String name, {
    bool isPackContainer = false,
    String? defaultSubUnit,
    List<UnitChainStep> children = const [],
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return addResultEmpty;

    try {
      await ensureCatalogSeeded();

      if (findByName(trimmed) != null) return addResultExists;
      // Also block built-in / available names from purchase settings.
      final existsLocally = PurchaseSettingsService.instance.allUnits.any(
        (u) => u.trim().toLowerCase() == trimmed.toLowerCase(),
      );
      if (existsLocally) return addResultExists;

      children = _canonicalChildren(children);
      final sub = _canonicalName(defaultSubUnit ?? '');
      if (isPackContainer) {
        if (sub.isEmpty) return addResultSubunitRequired;
        if (sub.toLowerCase() == trimmed.toLowerCase()) {
          return addResultSubunitSame;
        }
      }
      final effectiveSub = isPackContainer ? sub : null;

      _units.add(
        UnitDefinition(
          id: 'unit_${DateTime.now().millisecondsSinceEpoch}',
          name: trimmed,
          isActive: true,
          isPackContainer: isPackContainer,
          defaultSubUnit: effectiveSub,
          children: isPackContainer ? children : const [],
          isBuiltIn: false,
        ),
      );
      await PurchaseSettingsService.instance.addCustomUnit(trimmed);

      if (isPackContainer) await _ensureChildUnits(children);

      // Ensure the subunit exists as a stock (non-pack) unit when adding a master.
      if (effectiveSub != null && findByName(effectiveSub) == null) {
        _units.add(
          UnitDefinition(
            id: 'unit_${DateTime.now().millisecondsSinceEpoch}_sub',
            name: effectiveSub,
            isActive: true,
            isPackContainer: false,
            isBuiltIn: false,
          ),
        );
        await PurchaseSettingsService.instance.addCustomUnit(effectiveSub);
      }

      await _persist();
      notifyListeners();
      return addResultOk;
    } catch (e, st) {
      debugPrint('[UnitCatalog] addCustomUnit failed: $e\n$st');
      rethrow;
    }
  }

  Future<void> setDefaultSubUnit(String packName, String? subUnit) async {
    final index = _units.indexWhere(
      (u) => u.name.trim().toLowerCase() == packName.trim().toLowerCase(),
    );
    if (index < 0) return;
    final sub = subUnit?.trim();
    _units[index] = _units[index].copyWith(
      defaultSubUnit: (sub != null && sub.isNotEmpty) ? sub : null,
      clearDefaultSubUnit: sub == null || sub.isEmpty,
      children: const [],
    );
    await _persist();
    notifyListeners();
  }

  Future<void> removeCustomUnit(String name) async {
    final existing = findByName(name);
    if (existing == null || existing.isBuiltIn) return;
    _units.removeWhere(
      (u) => u.name.trim().toLowerCase() == name.trim().toLowerCase(),
    );
    await PurchaseSettingsService.instance.removeCustomUnit(name);
    await _persist();
    notifyListeners();
  }

  /// Marks [name] as a pack/container (or clears it). Returns false only when
  /// the name is empty; missing catalog rows are created. When [isPack] is true
  /// the unit is activated and added to purchase available units so the chip and
  /// purchase screen update immediately.
  ///
  /// Optional [defaultSubUnit] sets/updates the master→sub link when marking pack.
  Future<bool> setPackContainer(
    String name,
    bool isPack, {
    String? defaultSubUnit,
    List<UnitChainStep>? children,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    try {
      await ensureCatalogSeeded();
      if (children != null) children = _canonicalChildren(children);
      var index = _units.indexWhere(
        (u) => u.name.trim().toLowerCase() == trimmed.toLowerCase(),
      );
      final subTrim = children == null || children.isEmpty
          ? defaultSubUnit?.trim()
          : children.last.unit;
      final effectiveSub = (subTrim != null && subTrim.isNotEmpty)
          ? subTrim
          : _builtInDefaultSubUnit(trimmed);
      if (index < 0) {
        final builtIn = PurchaseSettingsService.builtInUnits.any(
          (b) => b.toLowerCase() == trimmed.toLowerCase(),
        );
        _units.add(
          UnitDefinition(
            id: 'unit_${trimmed.toLowerCase().replaceAll(' ', '_')}',
            name: builtIn
                ? PurchaseSettingsService.builtInUnits.firstWhere(
                    (b) => b.toLowerCase() == trimmed.toLowerCase(),
                  )
                : trimmed,
            isActive: true,
            isPackContainer: isPack,
            defaultSubUnit: isPack ? effectiveSub : null,
            children: isPack ? (children ?? const []) : const [],
            isBuiltIn: builtIn,
          ),
        );
        index = _units.length - 1;
      } else {
        _units[index] = _units[index].copyWith(
          isPackContainer: isPack,
          // Re-enable when marking pack so Available/pack chips can show selected.
          isActive: isPack ? true : _units[index].isActive,
          defaultSubUnit: isPack
              ? (effectiveSub ?? _units[index].defaultSubUnit)
              : _units[index].defaultSubUnit,
          children: isPack ? children : null,
        );
      }

      if (isPack) {
        await _ensureChildUnits(children ?? const []);
        final available = List<String>.from(
          PurchaseSettingsService.instance.availableUnits,
        );
        if (!PurchaseSettingsService.listHasUnit(available, trimmed)) {
          available.add(_units[index].name);
          await PurchaseSettingsService.instance.setAvailableUnits(available);
        }
        // Ensure subunit exists and is available for purchase base-unit chips.
        if (effectiveSub != null &&
            effectiveSub.toLowerCase() != trimmed.toLowerCase()) {
          if (findByName(effectiveSub) == null) {
            _units.add(
              UnitDefinition(
                id: 'unit_${effectiveSub.toLowerCase().replaceAll(' ', '_')}_sub',
                name: effectiveSub,
                isActive: true,
                isPackContainer: false,
                isBuiltIn: false,
              ),
            );
            await PurchaseSettingsService.instance.addCustomUnit(effectiveSub);
          } else {
            final subAvailable = List<String>.from(
              PurchaseSettingsService.instance.availableUnits,
            );
            if (!PurchaseSettingsService.listHasUnit(
              subAvailable,
              effectiveSub,
            )) {
              subAvailable.add(effectiveSub);
              await PurchaseSettingsService.instance
                  .setAvailableUnits(subAvailable);
            }
            await setUnitActive(effectiveSub, true);
          }
        }
      }

      await _persist();
      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('[UnitCatalog] setPackContainer failed: $e\n$st');
      notifyListeners();
      return false;
    }
  }

  Future<bool> setUnitActive(String name, bool active) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    try {
      await ensureCatalogSeeded();
      var index = _units.indexWhere(
        (u) => u.name.trim().toLowerCase() == trimmed.toLowerCase(),
      );
      if (index < 0) {
        if (!active) return true;
        final builtIn = PurchaseSettingsService.builtInUnits.any(
          (b) => b.toLowerCase() == trimmed.toLowerCase(),
        );
        _units.add(
          UnitDefinition(
            id: 'unit_${trimmed.toLowerCase().replaceAll(' ', '_')}',
            name: builtIn
                ? PurchaseSettingsService.builtInUnits.firstWhere(
                    (b) => b.toLowerCase() == trimmed.toLowerCase(),
                  )
                : trimmed,
            isActive: true,
            isPackContainer: _defaultPackNames.any(
              (p) => p.toLowerCase() == trimmed.toLowerCase(),
            ),
            defaultSubUnit: _builtInDefaultSubUnit(trimmed),
            isBuiltIn: builtIn,
          ),
        );
      } else {
        _units[index] = _units[index].copyWith(isActive: active);
      }
      await _persist();
      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('[UnitCatalog] setUnitActive failed: $e\n$st');
      notifyListeners();
      return false;
    }
  }

  Future<void> clear() async {
    _units = [];
    _currentUserId = null;
    _cachedAvailableUnits = null;
    _cachedDefaultUnit = null;
    _cachedCustomUnits = null;
    notifyListeners();
  }

  static String? _builtInDefaultSubUnit(String packName) {
    switch (packName.trim().toLowerCase()) {
      case 'strip':
        return 'Tablet';
      case 'bag':
        return 'Kg';
      case 'box':
      case 'dozen':
        return 'Pcs';
      default:
        return null;
    }
  }

  List<UnitDefinition> _buildDefaultCatalog({
    List<String> customNames = const [],
  }) {
    final builtIns = PurchaseSettingsService.builtInUnits
        .map(
          (name) => UnitDefinition(
            id: 'builtin_${name.toLowerCase()}',
            name: name,
            isActive: true,
            isPackContainer: _defaultPackNames.contains(name),
            defaultSubUnit: _builtInDefaultSubUnit(name),
            isBuiltIn: true,
          ),
        )
        .toList();
    final customs = <UnitDefinition>[];
    for (final name in customNames) {
      final trimmed = name.trim();
      if (trimmed.isEmpty) continue;
      if (builtIns.any(
        (b) => b.name.toLowerCase() == trimmed.toLowerCase(),
      )) {
        continue;
      }
      customs.add(
        UnitDefinition(
          id: 'custom_${trimmed.toLowerCase().replaceAll(' ', '_')}',
          name: trimmed,
          isActive: true,
          isPackContainer: false,
          isBuiltIn: false,
        ),
      );
    }
    return [...builtIns, ...customs];
  }

  Future<void> _migrateFromLegacyPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final already = prefs.getBool(_legacyMigratedKey) ?? false;
    final custom = PurchaseSettingsService.instance.customUnits;
    _units = _buildDefaultCatalog(customNames: custom);

    // Respect previously disabled built-ins when available list was saved.
    final available = PurchaseSettingsService.instance.availableUnits;
    if (available.isNotEmpty) {
      final availableLower = available.map((e) => e.toLowerCase()).toSet();
      _units = _units
          .map(
            (u) => u.copyWith(
              isActive: availableLower.contains(u.name.toLowerCase()) ||
                  !u.isBuiltIn,
            ),
          )
          .toList();
      // Ensure every available custom name exists.
      for (final name in available) {
        if (findByName(name) == null) {
          _units.add(
            UnitDefinition(
              id: 'unit_${name.toLowerCase().replaceAll(' ', '_')}',
              name: name,
              isActive: true,
              isPackContainer: _defaultPackNames.contains(name),
              isBuiltIn: PurchaseSettingsService.builtInUnits.any(
                (b) => b.toLowerCase() == name.toLowerCase(),
              ),
            ),
          );
        }
      }
    }
    if (!already) {
      await prefs.setBool(_legacyMigratedKey, true);
    }
  }

  Future<void> _applyCatalogSelectionToPurchaseSettings({
    List<String>? cloudAvailable,
    String? cloudDefault,
    List<String>? cloudCustom,
  }) async {
    if (_units.isEmpty) return;
    final catalogCustoms = customNamesFromCatalog(_units);
    final custom = PurchaseSettingsService.dedupeUnits([
      ...catalogCustoms,
      ...?cloudCustom,
    ]);
    final available = resolveSyncedAvailableUnits(
      catalog: _units,
      localAvailable: PurchaseSettingsService.instance.availableUnits,
      cloudAvailable: cloudAvailable,
    );
    final defaultUnit = (cloudDefault != null && cloudDefault.isNotEmpty)
        ? cloudDefault
        : PurchaseSettingsService.instance.defaultUnit;
    await PurchaseSettingsService.instance.applySyncedUnitSelection(
      availableUnits: available,
      customUnits: custom,
      defaultUnit: defaultUnit,
    );
    _cachedAvailableUnits = List<String>.from(
      PurchaseSettingsService.instance.availableUnits,
    );
    _cachedDefaultUnit = PurchaseSettingsService.instance.defaultUnit;
    _cachedCustomUnits = List<String>.from(
      PurchaseSettingsService.instance.customUnits,
    );
  }

  Future<void> _persist() async {
    await Future.wait([_saveToFirestore(), _saveToLocalCache()]);
  }

  Future<void> _loadFromLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _userId ?? 'anonymous';
      final raw = prefs.getString('${_localCacheKey}_$uid');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      List<dynamic>? list;
      if (decoded is List) {
        list = decoded;
      } else if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        if (map['units'] is List) list = map['units'] as List;
        _cachedAvailableUnits = stringListFrom(map['availableUnits']);
        _cachedDefaultUnit = (map['defaultUnit'] as String?)?.trim();
        _cachedCustomUnits = stringListFrom(map['customUnits']);
      }
      if (list == null) return;
      _units = list
          .whereType<Map>()
          .map((e) => UnitDefinition.fromJson(Map<String, dynamic>.from(e)))
          .where((u) => u.name.trim().isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[UnitCatalog] local cache load failed: $e');
    }
  }

  Future<void> _saveToLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = _userId ?? 'anonymous';
      final selection = PurchaseSettingsService.instance;
      await prefs.setString(
        '${_localCacheKey}_$uid',
        jsonEncode({
          'units': _units.map((u) => u.toJson()).toList(),
          'availableUnits': selection.availableUnits,
          'defaultUnit': selection.defaultUnit,
          'customUnits': selection.customUnits,
        }),
      );
    } catch (e) {
      debugPrint('[UnitCatalog] local cache save failed: $e');
    }
  }

  Future<void> _saveToFirestore() async {
    try {
      final doc = _userUnitsDoc;
      if (doc == null) return;
      final selection = PurchaseSettingsService.instance;
      final payload = <String, dynamic>{
        'units': _units.map((u) => u.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (_hydratingFromCloud) {
        final hydratedAvailable = _hydrateAvailableUnits;
        if (hydratedAvailable != null && hydratedAvailable.isNotEmpty) {
          payload['availableUnits'] = hydratedAvailable;
          payload['defaultUnit'] =
              (_hydrateDefaultUnit != null && _hydrateDefaultUnit!.isNotEmpty)
                  ? _hydrateDefaultUnit
                  : selection.defaultUnit;
          payload['customUnits'] = _hydrateCustomUnits ?? selection.customUnits;
        }
      } else {
        payload['availableUnits'] = selection.availableUnits;
        payload['defaultUnit'] = selection.defaultUnit;
        payload['customUnits'] = selection.customUnits;
      }
      await doc.set(payload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[UnitCatalog] Firestore save failed: $e');
    }
  }
}
