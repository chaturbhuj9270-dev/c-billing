/// Marker for the planned SQLCipher / encrypted Drift migration.
///
/// Full steps, key storage, and cut-over rules live in
/// `docs/SECURITY_HARDENING.md` (Encrypted local database migration plan).
/// Do not open a second plaintext shop DB path from feature code.
abstract final class EncryptedDatabasePlan {
  /// Target filename once encryption ships (not used yet).
  static const String encryptedFileName = 'c_billing_db.encrypted.sqlite';

  /// Current plaintext filename (must keep working until migration completes).
  static const String legacyFileName = 'c_billing_db.sqlite';

  /// Secure-storage key id for the future DB encryption key.
  static const String secureStorageKeyId = 'c_billing_db_encryption_key_v1';
}
