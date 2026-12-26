import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Internet route to the QR agent: one small document that always holds the
/// last display message. It is the only route a browser has, and it helps
/// where Wi-Fi or a firewall keeps the two devices apart.
///
/// The document id is a secret that only the pairing QR and the paired link
/// carry. Agents can read it; only the account that made it can write it.
class CustomerDisplayCloud {
  const CustomerDisplayCloud();

  static const collection = 'qr_displays';

  static String _key(String uid) => 'customer_display_cloud_$uid';

  static String? get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null; // Firebase is not ready.
    }
  }

  /// Channel of the signed-in account on this device, or null when signed out.
  Future<String?> channel() async {
    final uid = _uid;
    if (uid == null) return null;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key(uid));
    if (saved != null) return saved;
    final id = const Uuid().v4();
    await prefs.setString(_key(uid), id);
    return id;
  }

  Future<void> send(String channel, String payload) =>
      FirebaseFirestore.instance.collection(collection).doc(channel).set({
        'owner': _uid,
        'payload': payload,
        'at': FieldValue.serverTimestamp(),
      });

  /// An unpaired agent must not receive the next QR.
  Future<void> forget(String channel) async {
    final uid = _uid;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
    await FirebaseFirestore.instance
        .collection(collection)
        .doc(channel)
        .delete();
  }
}
