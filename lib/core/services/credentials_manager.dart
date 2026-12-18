import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the signed-in **identity** (email / uid) for UX — never the password.
///
/// Session restore uses Firebase Auth persistence + biometric unlock. Storing a
/// plaintext password (even in Keystore) is recoverable on rooted devices.
class CredentialsManager {
  static final CredentialsManager _instance = CredentialsManager._internal();

  factory CredentialsManager() => _instance;

  CredentialsManager._internal();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
    mOptions: MacOsOptions(
      accessibility: KeychainAccessibility.unlocked,
      useDataProtectionKeyChain: false,
    ),
    webOptions: WebOptions(
      dbName: 'c_billing_secure',
      publicKey: 'c_billing_credentials',
    ),
  );

  static const String _emailKey = 'secure_user_email';
  static const String _passwordKey = 'secure_user_password';
  static const String _userIdKey = 'secure_user_id';
  static const String _rememberKey = 'secure_remember_me';
  static const String _timestampKey = 'secure_login_timestamp';

  static const List<String> _legacyKeys = [
    'user_email',
    'user_password',
    'user_id',
    'is_logged_in',
    'login_timestamp',
  ];

  bool _initialized = false;

  /// Prepare storage, migrate legacy prefs, and wipe any stored password.
  Future<void> init() async {
    if (_initialized) return;
    await _migrateLegacyPreferences();
    await _purgeStoredPassword();
    _initialized = true;
    debugPrint('[DEBUG] CredentialsManager initialized (password never stored)');
  }

  /// Remember-me: persist email + uid only. [password] is ignored (API kept
  /// for call-site compatibility) and any prior password blob is deleted.
  Future<void> saveCredentials({
    required String email,
    required String password,
    required String userId,
  }) async {
    await _writeRememberedSession(email: email, userId: userId);
    await _purgeStoredPassword();
    debugPrint('[DEBUG] Remembered identity saved (no password)');
  }

  /// No-op for password persistence — Auth session is the source of truth.
  Future<void> updateStoredPassword(String password) async {
    await _purgeStoredPassword();
  }

  Future<String?> getEmail() => _storage.read(key: _emailKey);

  /// True when the user chose Remember me and identity is still stored.
  Future<bool> isRemembered() async {
    try {
      return await _storage.read(key: _rememberKey) == 'true';
    } catch (e) {
      debugPrint('[ERROR] Could not read remembered login: $e');
      return false;
    }
  }

  /// Formerly returned email+password for silent re-auth. Passwords are no
  /// longer stored — always returns null so splash uses Firebase persistence.
  Future<Map<String, String>?> getStoredCredentials() async {
    await _purgeStoredPassword();
    return null;
  }

  /// Email (+ uid) for pre-filling the login form when Auth session is gone.
  Future<Map<String, String>?> getRememberedIdentity() async {
    try {
      if (!await isRemembered()) return null;
      final email = await _storage.read(key: _emailKey);
      if (email == null || email.isEmpty) return null;
      final userId = await _storage.read(key: _userIdKey) ?? '';
      return {'email': email, 'userId': userId};
    } catch (e) {
      debugPrint('[ERROR] Could not read remembered identity: $e');
      return null;
    }
  }

  /// Remove remembered identity. Used on logout and when Remember me is off.
  Future<void> clearCredentials() async {
    try {
      await _storage.delete(key: _emailKey);
      await _storage.delete(key: _passwordKey);
      await _storage.delete(key: _userIdKey);
      await _storage.delete(key: _rememberKey);
      await _storage.delete(key: _timestampKey);
      debugPrint('[DEBUG] Remembered login cleared');
    } catch (e) {
      debugPrint('[ERROR] Failed to clear remembered login: $e');
      rethrow;
    }
  }

  Future<void> _writeRememberedSession({
    required String email,
    required String userId,
  }) async {
    await _storage.write(key: _emailKey, value: email);
    await _storage.write(key: _userIdKey, value: userId);
    await _storage.write(key: _rememberKey, value: 'true');
    await _storage.write(
      key: _timestampKey,
      value: DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  Future<void> _purgeStoredPassword() async {
    try {
      await _storage.delete(key: _passwordKey);
    } catch (_) {}
  }

  /// One-time move from SharedPreferences, then delete the plain-text copies.
  /// Never re-stores a legacy password into secure storage.
  Future<void> _migrateLegacyPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasLegacy = _legacyKeys.any(prefs.containsKey);
      if (!hasLegacy) return;

      final alreadyRemembered = await _storage.read(key: _rememberKey) == 'true';
      if (!alreadyRemembered && (prefs.getBool('is_logged_in') ?? false)) {
        final email = prefs.getString('user_email');
        if (email != null && email.isNotEmpty) {
          await _writeRememberedSession(
            email: email,
            userId: prefs.getString('user_id') ?? '',
          );
          debugPrint('[DEBUG] Moved legacy identity into secure storage (no password)');
        }
      }

      for (final key in _legacyKeys) {
        await prefs.remove(key);
      }

      await _purgeStoredPassword();
    } catch (e) {
      debugPrint('[ERROR] Legacy credential migration failed: $e');
    }
  }
}
