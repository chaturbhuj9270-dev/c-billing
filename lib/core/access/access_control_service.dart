import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_module.dart';

// Session access for the signed-in user. Owners keep full module access (unchanged).
// Employees resolve to the shop owner's data tree with a subset of modules.
class AccessControlService {
  AccessControlService._();
  static final AccessControlService instance = AccessControlService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _authUid;
  String? _dataOwnerId;
  bool _isOwner = true;
  Set<String> _allowedModules = AppModule.allKeys;
  String? displayName;
  int? tokenNumber;
  bool counterAccess = true;
  bool _loaded = false;

  /// The server moved this account to another shop while the app was open. The
  /// old shop stays in use until [adoptNewShop], so a running sync can finish.
  bool _shopChangePending = false;
  bool get shopChangePending => _shopChangePending;

  bool get isLoaded => _loaded;
  bool get isOwner => _isOwner;
  bool get isEmployee => _loaded && !_isOwner;
  String? get authUid => _authUid;
  Set<String> get allowedModules => Set.unmodifiable(_allowedModules);

  // Firestore path root for shop data. Owners: own uid. Employees: owner uid.
  String? get dataOwnerId {
    if (_dataOwnerId != null && _dataOwnerId!.isNotEmpty) return _dataOwnerId;
    return _authUid ?? _auth.currentUser?.uid;
  }

  /// Name of the signed-in person for menus; empty when none was ever saved.
  String get accountName {
    final user = _auth.currentUser;
    return pickAccountName(
      user?.displayName,
      user != null && user.uid == _authUid ? displayName : null,
    );
  }

  /// The name saved in My Profile, otherwise the sign-up or employee name.
  /// A profile name that is only a part of the sign-up name ("Asha" of
  /// "Asha Patil") gives way to the full one.
  static String pickAccountName(String? profileName, String? savedName) {
    final name = (profileName ?? '').trim();
    final saved = (savedName ?? '').trim();
    Set<String> words(String text) => text.toLowerCase().split(RegExp(r'\s+')).toSet();
    final isPart =
        saved.isNotEmpty &&
        words(saved).length > words(name).length &&
        words(saved).containsAll(words(name));
    return name.isEmpty || isPart ? saved : name;
  }

  /// First, middle and last name from sign-up. Middle and last may be missing.
  static String fullName(Map<String, dynamic>? profile) => [
    for (final key in const ['firstName', 'middleName', 'lastName'])
      '${profile?[key] ?? ''}'.trim(),
  ].where((part) => part.isNotEmpty).join(' ');

  bool canAccess(AppModule module) {
    if (!_loaded || _isOwner) return true;
    // Hub filters report kinds by module; always allow opening the page.
    if (module == AppModule.reports) return true;
    if (AppModule.ownerOnly.contains(module)) return false;
    if (module == AppModule.billing && !counterAccess) return false;
    return _allowedModules.contains(module.key);
  }

  bool canAccessKey(String key) {
    final module = AppModule.fromKey(key);
    if (module == null) return _isOwner;
    return canAccess(module);
  }

  bool canAccessShellIndex(int index) {
    final module = AppModule.fromShellIndex(index);
    if (module == null) return _isOwner;
    return canAccess(module);
  }

  // First allowed shell index (for redirect when landing on a blocked tab).
  int firstAllowedShellIndex() {
    if (_isOwner || !_loaded) return AppModule.dashboard.shellIndex;
    for (final m in AppModule.grantable) {
      if (_allowedModules.contains(m.key)) return m.shellIndex;
    }
    return AppModule.password.shellIndex;
  }

  /// Refresh the ID token and reload tenant state when Auth switched users
  /// without a process restart. Shop writes use this before the first save.
  Future<void> ensureReadyForCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      clear();
      return;
    }
    try {
      await user.getIdToken(true).timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[AccessControl] token refresh failed: $e');
    }
    if (!_loaded || _authUid != user.uid) {
      await loadForCurrentUser();
    }
  }

  static const String _cacheKey = 'access_control_last_';

  /// Role and modules last confirmed by the server for [uid]. Lets the app
  /// open when the server is slow; [loadForCurrentUser] still has the last word.
  Future<bool> restoreLastConfirmed(String uid) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(
        '$_cacheKey$uid',
      );
      if (raw == null || _auth.currentUser?.uid != uid) return false;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final ownerId = data['ownerId'] as String;
      if (ownerId.isEmpty) return false;
      _authUid = uid;
      _isOwner = data['isOwner'] as bool;
      _dataOwnerId = ownerId;
      _allowedModules = _isOwner
          ? AppModule.allKeys
          : _stringSet(data['modules']);
      displayName = data['name'] as String?;
      tokenNumber = data['token'] as int?;
      counterAccess = data['counter'] as bool;
      _loaded = true;
      return true;
    } catch (e) {
      debugPrint('[AccessControl] last confirmed access unreadable: $e');
      return false;
    }
  }

  /// Switches to the shop found by the last load. Call when no sync runs.
  Future<bool> adoptNewShop(String uid) async {
    _shopChangePending = false;
    return restoreLastConfirmed(uid);
  }

  /// Uses the confirmed role and shop, or only stores them when [hold] is set
  /// and the open app works with another shop.
  Future<void> _useConfirmed({
    required String uid,
    required String ownerId,
    required bool isOwner,
    required Set<String> modules,
    required bool hold,
  }) async {
    _shopChangePending = hold && (dataOwnerId ?? uid) != ownerId;
    if (!_shopChangePending) {
      _isOwner = isOwner;
      _dataOwnerId = ownerId;
      _allowedModules = modules;
      _loaded = true;
    }
    await _rememberConfirmed(uid, ownerId, isOwner, modules);
  }

  Future<void> _rememberConfirmed(
    String uid,
    String ownerId,
    bool isOwner,
    Set<String> modules,
  ) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        '$_cacheKey$uid',
        jsonEncode({
          'ownerId': ownerId,
          'isOwner': isOwner,
          'modules': modules.toList(),
          'name': displayName,
          'token': tokenNumber,
          'counter': counterAccess,
        }),
      );
    } catch (e) {
      debugPrint('[AccessControl] remembering access failed: $e');
    }
  }

  Future<void> _forgetConfirmed(String uid) async {
    try {
      await (await SharedPreferences.getInstance()).remove('$_cacheKey$uid');
    } catch (_) {}
  }

  /// [holdShopChange]: true once the app is open with a shop. Another shop is
  /// then not used at once, see [shopChangePending].
  Future<void> loadForCurrentUser({
    bool Function()? holdShopChange,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      clear();
      return;
    }

    _authUid = user.uid;
    displayName = user.displayName;
    tokenNumber = null;
    counterAccess = true;

    try {
      // Prefer custom claims when Cloud Functions have set them.
      // Use the cached token first — force-refresh on every splash added multi-second
      // network waits. Background refresh happens after navigation when needed.
      Map<String, dynamic> claims = {};
      try {
        final token = await user
            .getIdTokenResult()
            .timeout(const Duration(seconds: 4));
        claims = token.claims ?? {};
      } catch (e) {
        debugPrint('[AccessControl] getIdTokenResult timed out/failed: $e');
      }
      final claimOwner = claims['tenantOwnerId'] as String?;
      final claimRole = claims['role'] as String?;

      if (claimOwner != null &&
          claimOwner.isNotEmpty &&
          claimRole == 'employee') {
        await _applyEmployee(
          ownerId: claimOwner,
          modulesFromClaims: _modulesFromClaims(claims['modules']),
          hold: holdShopChange,
        );
        // Claims may omit token; live employee doc refresh is inside _applyEmployee.
        debugPrint(
          '[AccessControl] Employee via claims → owner=$claimOwner modules=${_allowedModules.length}',
        );
        // Soft-refresh claims in background for next launch.
        unawaited(
          user.getIdTokenResult(true).then(
            (_) {},
            onError: (Object e, StackTrace _) {
              debugPrint('[AccessControl] background token refresh failed: $e');
            },
          ),
        );
        return;
      }

      // Fallback: employee profile doc under users/{uid}
      final profile = await _firestore
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 5));
      final data = profile.data();
      if (data != null &&
          data['role'] == 'employee' &&
          data['tenantOwnerId'] is String &&
          (data['tenantOwnerId'] as String).isNotEmpty) {
        if (data['active'] == false) {
          throw StateError('Employee account is deactivated');
        }
        final tokenRaw = data['tokenNumber'];
        tokenNumber = tokenRaw is int
            ? tokenRaw
            : int.tryParse('$tokenRaw');
        counterAccess = data['counterAccess'] as bool? ?? true;
        await _applyEmployee(
          ownerId: data['tenantOwnerId'] as String,
          modulesFromClaims: _stringSet(data['allowedModules']),
          name: data['displayName'] as String?,
          hold: holdShopChange,
        );
        debugPrint(
          '[AccessControl] Employee via profile → owner=${data['tenantOwnerId']}',
        );
        return;
      }

      // Default: shop owner / admin - full access (backward compatible)
      final signUpName = fullName(data);
      displayName = signUpName.isNotEmpty ? signUpName : user.displayName;
      await _useConfirmed(
        uid: user.uid,
        ownerId: user.uid,
        isOwner: true,
        modules: AppModule.allKeys,
        hold: holdShopChange?.call() ?? false,
      );
      debugPrint('[AccessControl] Owner session uid=${user.uid}');
    } catch (e) {
      debugPrint('[AccessControl] load failed: $e');
      // StateError is this service's own "deactivated" answer.
      if (e is StateError) {
        await _forgetConfirmed(user.uid);
        clear();
        rethrow;
      }
      // No answer from the server: keep the role it confirmed last, so an
      // employee without a connection is never treated as the owner.
      if (await restoreLastConfirmed(user.uid)) return;
      // Fail closed for employees; owners can still proceed with own uid.
      final roleHint = (await _safeRoleHint(user.uid));
      if (roleHint == 'employee') {
        clear();
        rethrow;
      }
      _isOwner = true;
      _dataOwnerId = user.uid;
      _authUid = user.uid;
      _allowedModules = AppModule.allKeys;
      _loaded = true;
    }
  }

  Future<void> _applyEmployee({
    required String ownerId,
    Set<String>? modulesFromClaims,
    String? name,
    bool Function()? hold,
  }) async {
    final uid = _authUid!;
    // Prefer live modules from owner employees/{uid} when online.
    Set<String> modules = modulesFromClaims ?? {};
    try {
      final empDoc = await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('employees')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 4));
      if (empDoc.exists) {
        final d = empDoc.data();
        if (d?['active'] == false) {
          throw StateError('Employee account is deactivated');
        }
        final live = _stringSet(d?['allowedModules']);
        if (live.isNotEmpty) modules = live;
        displayName = d?['displayName'] as String? ?? name ?? displayName;
        final tokenRaw = d?['tokenNumber'];
        tokenNumber = tokenRaw is int
            ? tokenRaw
            : int.tryParse('$tokenRaw');
        counterAccess = d?['counterAccess'] as bool? ?? true;
      }
    } catch (e) {
      if (e is StateError) rethrow;
      debugPrint('[AccessControl] employee doc refresh skipped: $e');
      displayName = name ?? displayName;
    }

    // Strip owner-only keys even if stored incorrectly.
    modules.removeWhere(
      (k) => AppModule.ownerOnly.any((m) => m.key == k),
    );
    if (!counterAccess) {
      modules.remove(AppModule.billing.key);
    }
    if (modules.isEmpty) {
      modules = AppModule.defaultEmployeeModules.map((m) => m.key).toSet();
      if (!counterAccess) modules.remove(AppModule.billing.key);
    }
    // Password always allowed for self-service.
    modules.add(AppModule.password.key);
    await _useConfirmed(
      uid: uid,
      ownerId: ownerId,
      isOwner: false,
      modules: modules,
      hold: hold?.call() ?? false,
    );
  }

  Future<String?> _safeRoleHint(String uid) async {
    try {
      final snap = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 3));
      return snap.data()?['role'] as String?;
    } catch (_) {
      return null;
    }
  }

  Set<String> _modulesFromClaims(dynamic raw) => _stringSet(raw);

  Set<String> _stringSet(dynamic raw) {
    if (raw is! List) return {};
    return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toSet();
  }

  void clear() {
    final uid = _authUid;
    if (uid != null) unawaited(_forgetConfirmed(uid));
    _authUid = null;
    _shopChangePending = false;
    _dataOwnerId = null;
    _isOwner = true;
    _allowedModules = AppModule.allKeys;
    displayName = null;
    tokenNumber = null;
    counterAccess = true;
    _loaded = false;
  }
}
