import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import '../../../../core/services/sync_query_helper.dart';

// API service for Bill Firebase operations Used by BillSyncService for server communication
class BillApiService {
  static BillApiService? _instance;

  final FirebaseFirestore _firestore;

  BillApiService._({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // Get the singleton instance
  static BillApiService get instance {
    _instance ??= BillApiService._();
    return _instance!;
  }

  // Get current user ID (shop owner — employees resolve to tenant owner).
  String? get _userId => TenantContext.dataOwnerIdOrNull;

  /// Debug / diagnostics: which Firestore owner path this API writes/reads.
  String? get debugOwnerId => _userId;

  // Get bills collection reference
  CollectionReference<Map<String, dynamic>> get _billsCollection {
    if (_userId == null) throw Exception('User not authenticated');
    return _firestore.collection('users').doc(_userId).collection('bills');
  }

  // ==================== CREATE ====================

  // Create a new bill on server Also tries to update product stock on server (decrements stock for each item) Returns the server-generated ID
  Future<String> createBill(Map<String, dynamic> data) async {
    try {
      final docRef = _billsCollection.doc();
      final billId = docRef.id;

      // Add bill document with ID
      final billData = Map<String, dynamic>.from(data);
      billData['id'] = billId;
      await docRef.set(billData);

      debugPrint('[BillApi] Created bill: $billId');

      // Try to decrement stock for each product (non-critical - don't fail if product doesn't exist)
      final items = data['items'] as List<dynamic>?;
      if (items != null && items.isNotEmpty) {
        final productsCollection = _firestore
            .collection('users')
            .doc(_userId)
            .collection('products');

        for (final item in items) {
          try {
            final productId = item['productId'] as String?;
            // Handle quantity as num (could be int or double)
            final quantity = (item['quantity'] as num?)?.toInt() ?? 0;

            if (productId != null && productId.isNotEmpty && quantity > 0) {
              final productRef = productsCollection.doc(productId);
              // Clamp at 0 — never let cloud stock go negative.
              await _firestore.runTransaction((txn) async {
                final productDoc = await txn.get(productRef);
                if (!productDoc.exists) {
                  debugPrint(
                    '[BillApi] Product $productId not found in Firebase, skipping stock update',
                  );
                  return;
                }
                final current =
                    (productDoc.data()?['currentStock'] as num?)?.toDouble() ??
                        0.0;
                final next = (current - quantity).clamp(0.0, double.maxFinite);
                txn.update(productRef, {
                  'currentStock': next,
                  'updatedAt': DateTime.now().toIso8601String(),
                });
              });
              debugPrint(
                '[BillApi] Decremented stock for product $productId by $quantity (floored at 0)',
              );
            }
          } catch (e) {
            debugPrint(
              '[BillApi] Failed to update stock for item: $e (non-critical)',
            );
          }
        }
      }

      return billId;
    } catch (e) {
      debugPrint('[BillApi] Failed to create bill: $e');
      rethrow;
    }
  }

  // ==================== READ ====================

  // Get all bills from server
  Future<List<Map<String, dynamic>>> getBills({DateTime? updatedSince}) async {
    try {
      // Incremental pull used to combine `where(updatedAt)` with
      // `orderBy(createdAt)` (invalid in Firestore) and an ISO-string bound
      // that never matched Timestamp values, so changes made on another device
      // were not pulled. See SyncQueryHelper for the dual-type query.
      return await SyncQueryHelper.fetchChanged(
        _billsCollection,
        since: updatedSince,
      );
    } catch (e) {
      debugPrint('[BillApi] Failed to get bills: $e');
      rethrow;
    }
  }

  // Get a single bill by ID
  Future<Map<String, dynamic>?> getBillById(String id) async {
    try {
      final doc = await _billsCollection.doc(id).get();
      if (!doc.exists) return null;

      final data = doc.data()!;
      data['id'] = doc.id;
      return data;
    } catch (e) {
      debugPrint('[BillApi] Failed to get bill $id: $e');
      rethrow;
    }
  }

  // Get bills by customer ID
  Future<List<Map<String, dynamic>>> getBillsByCustomerId(
    String customerId,
  ) async {
    try {
      final snapshot = await _billsCollection
          .where('customerId', isEqualTo: customerId)
          .orderBy('createdAt', descending: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      debugPrint('[BillApi] Failed to get bills for customer $customerId: $e');
      rethrow;
    }
  }

  // ==================== UPDATE ====================

  // Update an existing bill on server
  Future<void> updateBill(String id, Map<String, dynamic> data) async {
    try {
      await _billsCollection.doc(id).update(data);
      debugPrint('[BillApi] Updated bill: $id');
    } catch (e) {
      debugPrint('[BillApi] Failed to update bill $id: $e');
      rethrow;
    }
  }

  // ==================== DELETE ====================

  // Delete a bill from server
  Future<void> deleteBill(String id) async {
    try {
      await _billsCollection.doc(id).delete();
      debugPrint('[BillApi] Deleted bill: $id');
    } catch (e) {
      debugPrint('[BillApi] Failed to delete bill $id: $e');
      rethrow;
    }
  }

  // ==================== BATCH OPERATIONS ====================

  // Get bills updated since a specific time (for delta sync)
  Future<List<Map<String, dynamic>>> getBillsSince(DateTime since) async {
    try {
      return await SyncQueryHelper.fetchChanged(
        _billsCollection,
        since: since,
      );
    } catch (e) {
      debugPrint('[BillApi] Failed to get bills since $since: $e');
      rethrow;
    }
  }

  // Check if user is authenticated
  bool get isAuthenticated => _userId != null;
}
