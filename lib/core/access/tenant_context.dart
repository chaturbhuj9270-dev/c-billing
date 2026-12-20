import 'package:firebase_auth/firebase_auth.dart';

import 'access_control_service.dart';

// Resolves the shop data owner for Firestore paths.
// Existing single-user shops keep using auth.uid. Employees use the admin owner id.
class TenantContext {
  TenantContext._();

  /// True when AccessControl still belongs to a previous Auth user.
  /// A restart clears that singleton; first login after signup must not
  /// keep writing into the previous shop path.
  static bool get hasStaleSession {
    final current = FirebaseAuth.instance.currentUser?.uid;
    final loadedUid = AccessControlService.instance.authUid;
    if (current == null || loadedUid == null || loadedUid.isEmpty) {
      return false;
    }
    return loadedUid != current;
  }

  static String get dataOwnerId {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw Exception('User not authenticated');
    }
    if (hasStaleSession) return uid;
    final fromAccess = AccessControlService.instance.dataOwnerId;
    if (fromAccess != null && fromAccess.isNotEmpty) return fromAccess;
    return uid;
  }

  static String? get dataOwnerIdOrNull {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (hasStaleSession) return uid;
    final fromAccess = AccessControlService.instance.dataOwnerId;
    if (fromAccess != null && fromAccess.isNotEmpty) return fromAccess;
    return uid;
  }

  static String get authUid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      throw Exception('User not authenticated');
    }
    return uid;
  }
}
