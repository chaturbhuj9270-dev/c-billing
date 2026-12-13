import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'report_column_settings_sync.dart';
import 'package:c_billing/core/access/tenant_context.dart';

/// Owner-scoped shop GST defaults synced to Firestore and cached locally.
///
/// Cloud path: `users/{ownerId}/settings/gst_settings` (covered by existing
/// `match /settings/{document=**}` rule in `firestore.rules`).
/// Survives reinstall and keeps Purchase + Sale defaults aligned across devices.
class GstSettingsService extends ChangeNotifier {
  GstSettingsService._();
  static final GstSettingsService instance = GstSettingsService._();

  static const String _docId = 'gst_settings';
  static const String _prefsPrefix = 'gst_settings';
  static const String _billDefaultIncludeTaxKey = 'tax_default_include';

  bool _defaultPurchaseTaxInclusive = false;
  bool _defaultSaleTaxInclusive = true;
  bool _purchaseInclusiveCogsExclusive = true;
  bool _autoApplyGst = true;
  double _defaultCgstPercent = 9;
  double _defaultSgstPercent = 9;
  int _clientUpdatedAtMs = 0;

  bool _initialized = false;
  String? _loadedOwnerId;

  /// Shop default for purchases when a product has no per-product override.
  /// Default `false` (Excluding GST) preserves prior purchase behaviour.
  bool get defaultPurchaseTaxInclusive => _defaultPurchaseTaxInclusive;

  /// Shop default for sales when a product has no per-product override.
  /// Default `true` (Including GST) preserves prior billing behaviour.
  bool get defaultSaleTaxInclusive => _defaultSaleTaxInclusive;

  /// When buying Including GST, store extracted exclusive base as FIFO COGS
  /// (standard ITC accounting). Toggle off for non-ITC / composition shops.
  bool get purchaseInclusiveCogsExclusive => _purchaseInclusiveCogsExclusive;

  /// When true, purchase/quick-add seeds Apply GST for products with no rates.
  /// Default `true` (on); shops can turn it off in Purchase Settings.
  bool get autoApplyGst => _autoApplyGst;

  /// Default CGST % used when [autoApplyGst] stamps a zero-rate product.
  double get defaultCgstPercent => _defaultCgstPercent;

  /// Default SGST % used when [autoApplyGst] stamps a zero-rate product.
  double get defaultSgstPercent => _defaultSgstPercent;

  String? get _ownerId => TenantContext.dataOwnerIdOrNull;

  DocumentReference<Map<String, dynamic>>? _docRef() {
    final ownerId = _ownerId;
    if (ownerId == null || ownerId.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(ownerId)
        .collection(ReportColumnSettingsSync.settingsCollection)
        .doc(_docId);
  }

  Future<void> init() async {
    final ownerId = _ownerId;
    if (!ReportColumnSettingsSync.needsReload(
      initialized: _initialized,
      loadedOwnerId: _loadedOwnerId,
      currentOwnerId: ownerId,
    )) {
      return;
    }
    await _load(ownerId);
  }

  Future<void> reload() async {
    _initialized = false;
    await _load(_ownerId);
  }

  Future<void> _load(String? ownerId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = _readLocalCache(prefs, ownerId);
      final localStamp = ReportColumnSettingsSync.readClientUpdatedAtMs(local);

      if (local != null) {
        _applyMap(local);
      } else {
        // Seed sale default from legacy local BillTaxSettings key if present.
        final legacySaleIncl = prefs.getBool(_billDefaultIncludeTaxKey);
        if (legacySaleIncl != null) {
          _defaultSaleTaxInclusive = legacySaleIncl;
        }
      }

      final docRef = _docRef();
      if (docRef != null) {
        try {
          final snap = await docRef.get().timeout(const Duration(seconds: 5));
          if (snap.exists && snap.data() != null) {
            final remote = snap.data()!;
            final remoteStamp = ReportColumnSettingsSync.readClientUpdatedAtMs(
              remote,
            );
            if (!ReportColumnSettingsSync.localCacheIsNewer(
              localUpdatedAtMs: localStamp,
              remoteUpdatedAtMs: remoteStamp,
            )) {
              _applyMap(remote);
              await _writeLocalCache(prefs, ownerId);
              await prefs.setBool(
                _billDefaultIncludeTaxKey,
                _defaultSaleTaxInclusive,
              );
            }
          }
        } catch (e) {
          debugPrint('[GstSettings] Firestore load failed (using cache): $e');
        }
      }

      _initialized = true;
      _loadedOwnerId = ownerId;
      notifyListeners();
    } catch (e) {
      debugPrint('[GstSettings] Error loading settings: $e');
      _initialized = true;
      _loadedOwnerId = ownerId;
    }
  }

  Map<String, dynamic>? _readLocalCache(
    SharedPreferences prefs,
    String? ownerId,
  ) {
    final raw =
        prefs.getString(ReportColumnSettingsSync.prefsKey(_prefsPrefix, ownerId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  void _applyMap(Map<String, dynamic> map) {
    _defaultPurchaseTaxInclusive = ReportColumnSettingsSync.coerceBool(
      map['defaultPurchaseTaxInclusive'],
      fallback: _defaultPurchaseTaxInclusive,
    );
    _defaultSaleTaxInclusive = ReportColumnSettingsSync.coerceBool(
      map['defaultSaleTaxInclusive'],
      fallback: _defaultSaleTaxInclusive,
    );
    _purchaseInclusiveCogsExclusive = ReportColumnSettingsSync.coerceBool(
      map['purchaseInclusiveCogsExclusive'],
      fallback: _purchaseInclusiveCogsExclusive,
    );
    _autoApplyGst = ReportColumnSettingsSync.coerceBool(
      map['autoApplyGst'],
      fallback: _autoApplyGst,
    );
    _defaultCgstPercent = _coercePercent(
      map['defaultCgstPercent'],
      fallback: _defaultCgstPercent,
    );
    _defaultSgstPercent = _coercePercent(
      map['defaultSgstPercent'],
      fallback: _defaultSgstPercent,
    );
    final stamp = ReportColumnSettingsSync.readClientUpdatedAtMs(map);
    if (stamp != null) _clientUpdatedAtMs = stamp;
  }

  static double _coercePercent(dynamic value, {required double fallback}) {
    if (value is num) {
      final n = value.toDouble();
      if (n >= 0 && n <= 100) return n;
    }
    if (value is String) {
      final n = double.tryParse(value.trim());
      if (n != null && n >= 0 && n <= 100) return n;
    }
    return fallback;
  }

  Map<String, dynamic> _toPayload() => {
    'defaultPurchaseTaxInclusive': _defaultPurchaseTaxInclusive,
    'defaultSaleTaxInclusive': _defaultSaleTaxInclusive,
    'purchaseInclusiveCogsExclusive': _purchaseInclusiveCogsExclusive,
    'autoApplyGst': _autoApplyGst,
    'defaultCgstPercent': _defaultCgstPercent,
    'defaultSgstPercent': _defaultSgstPercent,
    ReportColumnSettingsSync.clientUpdatedAtMsKey: _clientUpdatedAtMs,
  };

  Future<void> _writeLocalCache(
    SharedPreferences prefs,
    String? ownerId,
  ) async {
    await prefs.setString(
      ReportColumnSettingsSync.prefsKey(_prefsPrefix, ownerId),
      jsonEncode(_toPayload()),
    );
  }

  Future<void> _persist() async {
    _clientUpdatedAtMs = DateTime.now().millisecondsSinceEpoch;
    final ownerId = _ownerId;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _writeLocalCache(prefs, ownerId);
      await prefs.setBool(_billDefaultIncludeTaxKey, _defaultSaleTaxInclusive);
    } catch (e) {
      debugPrint('[GstSettings] Local save failed: $e');
    }

    final docRef = _docRef();
    if (docRef != null) {
      try {
        await docRef.set({
          ..._toPayload(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[GstSettings] Firestore save failed: $e');
      }
    }
    notifyListeners();
  }

  Future<void> setDefaultPurchaseTaxInclusive(bool value) async {
    if (_defaultPurchaseTaxInclusive == value && _initialized) return;
    _defaultPurchaseTaxInclusive = value;
    _initialized = true;
    await _persist();
  }

  Future<void> setDefaultSaleTaxInclusive(bool value) async {
    if (_defaultSaleTaxInclusive == value && _initialized) return;
    _defaultSaleTaxInclusive = value;
    _initialized = true;
    await _persist();
  }

  Future<void> setPurchaseInclusiveCogsExclusive(bool value) async {
    if (_purchaseInclusiveCogsExclusive == value && _initialized) return;
    _purchaseInclusiveCogsExclusive = value;
    _initialized = true;
    await _persist();
  }

  Future<void> setAutoApplyGst(bool value) async {
    if (_autoApplyGst == value && _initialized) return;
    _autoApplyGst = value;
    _initialized = true;
    await _persist();
  }

  /// Persists default CGST/SGST together (UI keeps them equal).
  Future<void> setDefaultGstPercents({
    required double cgstPercent,
    required double sgstPercent,
  }) async {
    final cgst = cgstPercent.clamp(0, 100).toDouble();
    final sgst = sgstPercent.clamp(0, 100).toDouble();
    if (_defaultCgstPercent == cgst &&
        _defaultSgstPercent == sgst &&
        _initialized) {
      return;
    }
    _defaultCgstPercent = cgst;
    _defaultSgstPercent = sgst;
    _initialized = true;
    await _persist();
  }
}
