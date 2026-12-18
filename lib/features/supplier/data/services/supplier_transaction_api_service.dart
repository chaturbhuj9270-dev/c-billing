import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/utils/date_time_parser.dart';
import '../../../../core/services/sync_query_helper.dart';

/// Firestore API for supplier ledger rows (`supplier_transactions`).
class SupplierTransactionApiService {
  static SupplierTransactionApiService? _instance;

  final FirebaseFirestore _firestore;

  SupplierTransactionApiService._({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  static SupplierTransactionApiService get instance {
    _instance ??= SupplierTransactionApiService._();
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  String? get _userId => TenantContext.dataOwnerIdOrNull;

  bool get isAuthenticated => _userId != null;

  CollectionReference<Map<String, dynamic>>? get _transactionsRef {
    final userId = _userId;
    if (userId == null) return null;
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('supplier_transactions');
  }

  void _ensureAuthenticated() {
    if (_userId == null) {
      throw Exception('User not authenticated');
    }
  }

  Future<List<Map<String, dynamic>>> getTransactions({
    DateTime? updatedSince,
  }) async {
    _ensureAuthenticated();
    try {
      final docs = await SyncQueryHelper.fetchChanged(
        _transactionsRef!,
        since: updatedSince,
        field: 'createdAt',
      );
      debugPrint(
        '[SupplierTransactionAPI] Fetched ${docs.length} transactions',
      );
      return docs;
    } catch (e) {
      debugPrint('[SupplierTransactionAPI] Error fetching: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createTransaction(
    Map<String, dynamic> transactionData,
  ) async {
    _ensureAuthenticated();
    try {
      final payload = Map<String, dynamic>.from(transactionData);
      payload.remove('localId');
      payload.remove('isSynced');
      payload.remove('syncStatus');
      payload['createdAt'] ??= FieldValue.serverTimestamp();

      final docRef = await _transactionsRef!.add(payload);
      final doc = await docRef.get();
      final data = doc.data()!;
      data['id'] = doc.id;
      return data;
    } catch (e) {
      debugPrint('[SupplierTransactionAPI] Error creating: $e');
      rethrow;
    }
  }

  Future<void> deleteTransaction(String id) async {
    _ensureAuthenticated();
    try {
      await _transactionsRef!.doc(id).delete();
    } catch (e) {
      debugPrint('[SupplierTransactionAPI] Error deleting $id: $e');
      rethrow;
    }
  }

  /// Client-side sort helper for optional customer-scoped queries.
  static void sortNewestFirst(List<Map<String, dynamic>> rows) {
    rows.sort((a, b) {
      final aDate = parseFlexibleDateTime(a['createdAt']);
      final bDate = parseFlexibleDateTime(b['createdAt']);
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
  }
}
