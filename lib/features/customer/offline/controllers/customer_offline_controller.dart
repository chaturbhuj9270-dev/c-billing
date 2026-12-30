import 'package:flutter/foundation.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/import_index.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/utils/date_time_parser.dart';
import '../../../../core/utils/list_ordering.dart';
import '../../../../core/services/sync_sent_check.dart';
import '../entities/customer_entity.dart';
import 'customer_transaction_offline_controller.dart';

// Controller for handling offline-first Customer CRUD operations All UI reads should go through this controller (never directly from API)
class CustomerOfflineController extends ChangeNotifier {
  static CustomerOfflineController? _instance;

  final AppDatabase _db;

  CustomerOfflineController._(this._db);

  // Get the singleton instance
  static CustomerOfflineController get instance {
    _instance ??= CustomerOfflineController._(LocalDatabase.instance.db);
    return _instance!;
  }

  // ==================== CREATE ====================

  // Add a new customer locally (will be synced later)
  Future<CustomerEntity> addCustomer({
    required String name,
    required String mobile,
    String? address,
    String? email,
    String? gstin,
    DateTime? birthDate,
    double currentPendingAmount = 0.0,
    double totalPurchases = 0.0,
  }) async {
    debugPrint('[CustomerOffline] Adding customer: $name, $mobile');
    final now = DateTime.now();
    final customer = CustomerEntity(
      name: name,
      mobile: mobile,
      address: address,
      email: email,
      gstin: gstin,
      birthDate: birthDate,
      // Pending comes from ledger; opening balance is written as a ledger row below.
      currentPendingAmount: 0,
      totalPurchases: totalPurchases,
      isSynced: false, // Needs to be synced
      isDeleted: false,
      updatedAt: now,
      createdAt: now,
    );

    debugPrint('[CustomerOffline] Writing to local database...');
    await _db.saveCustomer(customer);
    debugPrint('[CustomerOffline] Customer saved with ID: ${customer.id}');

    // Persist opening due as a billCreated row (debit) so sync/recompute stay correct.
    // Do not use ADJUSTED — Firebase treats that as a write-off (credit).
    if (currentPendingAmount > 0.009) {
      try {
        await CustomerTransactionOfflineController.instance.addBillTransaction(
          customerId: 'local_${customer.id}',
          customerName: name,
          amount: currentPendingAmount,
          billId: 'opening_local_${customer.id}',
          description: 'Opening balance',
        );
      } catch (e) {
        debugPrint('[CustomerOffline] Opening balance ledger failed: $e');
      }
    } else if (currentPendingAmount < -0.009) {
      try {
        await CustomerTransactionOfflineController.instance
            .addPaymentTransaction(
          customerId: 'local_${customer.id}',
          customerName: name,
          amount: currentPendingAmount.abs(),
          description: 'Opening advance',
        );
      } catch (e) {
        debugPrint('[CustomerOffline] Opening advance ledger failed: $e');
      }
    }

    notifyListeners();
    return customer;
  }

  // ==================== READ ====================

  // Get all active (non-deleted) customers
  Future<List<CustomerEntity>> getAllCustomers() async {
    final customers = (await _db.loadCustomers())
        .where((customer) => customer.isDeleted == false)
        .toList();
    customers.sort(
      (a, b) => ListOrdering.newestCreatedFirst(
        a.createdAt,
        b.createdAt,
        tieBreak: () => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      ),
    );
    return customers;
  }

  // Watch all active customers (reactive stream for UI)
  Stream<List<CustomerEntity>> watchAllCustomers() {
    return _db.watchCustomers().map((rows) {
      final customers = rows
          .where((customer) => customer.isDeleted == false)
          .toList();
      customers.sort(
        (a, b) => ListOrdering.newestCreatedFirst(
          a.createdAt,
          b.createdAt,
          tieBreak: () => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        ),
      );
      return customers;
    });
  }

  // Get customer by local id
  Future<CustomerEntity?> getCustomerById(int id) => _db.loadCustomerById(id);

  // Get customer by server ID
  Future<CustomerEntity?> getCustomerByServerId(String serverId) =>
      _db.loadCustomerByServerId(serverId);

  // Get customer by mobile number
  Future<CustomerEntity?> getCustomerByMobile(String mobile) async {
    final matches = await _db.loadCustomersByMobile(mobile);
    return matches.isEmpty ? null : matches.first;
  }

  // Search customers by name or mobile
  Future<List<CustomerEntity>> searchCustomers(String query) async {
    if (query.isEmpty) return getAllCustomers();

    final lowerQuery = query.toLowerCase();
    return (await _db.loadCustomers()).where((customer) {
      if (customer.isDeleted) return false;
      return customer.name.toLowerCase().contains(lowerQuery) ||
          customer.mobile.contains(lowerQuery);
    }).toList();
  }

  // Get all customers pending sync
  Future<List<CustomerEntity>> getUnsyncedCustomers() async {
    return (await _db.loadUnsyncedCustomers())
        .where((customer) => customer.isSynced == false)
        .toList();
  }

  // Get count of unsynced records
  Future<int> getUnsyncedCount() async {
    return (await _db.loadUnsyncedCustomers())
        .where((customer) => customer.isSynced == false)
        .length;
  }

  // Get customers marked for deletion (need to delete on server)
  Future<List<CustomerEntity>> getDeletedCustomers() async {
    return (await _db.loadUnsyncedCustomers())
        .where(
          (customer) =>
              customer.isDeleted == true && customer.isSynced == false,
        )
        .toList();
  }

  // ==================== UPDATE ====================

  // Update an existing customer
  Future<CustomerEntity?> updateCustomer({
    required int id,
    String? name,
    String? mobile,
    String? address,
    String? email,
    String? gstin,
    bool updateGstin = false,
    DateTime? birthDate,
    bool clearBirthDate = false,
    double? currentPendingAmount,
    double? totalPurchases,
  }) async {
    final existing = await getCustomerById(id);
    if (existing == null) return null;

    final updated = existing.copyWith(
      name: name,
      mobile: mobile,
      address: address,
      email: email,
      gstin: updateGstin ? gstin : null,
      birthDate: birthDate,
      clearBirthDate: clearBirthDate,
      currentPendingAmount: currentPendingAmount,
      totalPurchases: totalPurchases,
      isSynced: false, // Mark as needing sync
      updatedAt: DateTime.now(),
    );
    if (updateGstin) {
      updated.gstin = gstin;
    }

    await _db.saveCustomer(updated);

    notifyListeners();
    return updated;
  }

  // Mark customer as synced (called after successful server sync)
  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> markAsSynced(int id, {String? serverId, CustomerEntity? sent}) async {
    await _db.transaction(() async {
      final existing = await getCustomerById(id);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());

      final updated = existing.copyWith(
        serverId: serverId ?? existing.serverId,
        isSynced: isSame,
      );

      await _db.saveCustomer(updated);
    });
  }

  // Bulk mark as synced
  Future<void> markAllAsSynced(List<int> ids) async {
    await _db.transaction(() async {
      for (final id in ids) {
        final existing = await getCustomerById(id);
        if (existing != null) {
          final updated = existing.copyWith(isSynced: true);
          await _db.saveCustomer(updated);
        }
      }
    });
    notifyListeners();
  }

  // ==================== DELETE ====================

  // Soft delete a customer (marks for deletion, will be synced)
  Future<void> deleteCustomer(int id) async {
    final existing = await getCustomerById(id);
    if (existing == null) return;

    // Always kept until the next sync, also when it was never synced: its
    // first upload may be running, and then the server copy must go too.
    // Soft delete - mark for server sync
    final updated = existing.copyWith(
      isDeleted: true,
      isSynced: false,
      updatedAt: DateTime.now(),
    );

    await _db.saveCustomer(updated);

    notifyListeners();
  }

  // Hard delete after confirmed server deletion
  Future<void> permanentlyDelete(int id) async {
    await _db.deleteCustomerById(id);
    notifyListeners();
  }

  // Clear all deleted records that have been synced
  Future<int> clearSyncedDeletedRecords() async {
    final deleted = (await _db.loadCustomers())
        .where(
          (customer) => customer.isDeleted == true && customer.isSynced == true,
        )
        .toList();

    if (deleted.isEmpty) return 0;

    await _db.transaction(() async {
      for (final entity in deleted) {
        await _db.deleteCustomerById(entity.id);
      }
    });

    notifyListeners();
    return deleted.length;
  }

  // ==================== SYNC HELPERS ====================

  // Import customers from server (for initial sync or refresh)
  Future<void> importFromServer(
    List<Map<String, dynamic>> serverCustomers,
  ) async {
    late final ImportIndex<CustomerEntity> index;
    Future<void> save(CustomerEntity customer) async {
      await _db.saveCustomer(customer);
      index.put(customer);
    }

    await LocalImport.rows(
      serverCustomers,
      (customerData, later) async {
        final serverId = customerData['id'] as String?;
        if (serverId == null) return;

        CustomerEntity? existing = index.first(0, serverId);
        if (later && existing != null) {
          // The shop may have changed or deleted it since the import began.
          existing = await _db.loadCustomerById(existing.id);
          if (existing == null) return;
        }

        // Fallback: check by mobile number (handles locally-created records without serverId yet)
        if (existing == null) {
          final mobile =
              (customerData['mobile'] ?? customerData['contact'] ?? '')
                  .toString();
          if (mobile.isNotEmpty) {
            existing = index.first(1, mobile);
            if (later && existing != null) {
              // The shop may have changed or deleted it since the import began.
              existing = await _db.loadCustomerById(existing.id);
              if (existing == null) return;
            }
            // If found by mobile, update its serverId
            if (existing != null && existing.serverId == null) {
              existing.serverId = serverId;
              existing.isSynced = true;
              await save(existing);
              return; // Already linked, skip further update
            }
          }
        }

        if (existing != null) {
          // Update existing if server version is newer and local is synced
          if (existing.isSynced) {
            final serverUpdatedAt =
                parseFlexibleDateTime(customerData['updatedAt']);
            if (serverUpdatedAt != null &&
                serverUpdatedAt.isAfter(existing.updatedAt)) {
              // Ledger is source of truth for AR — never overwrite pending from customer doc.
              final preservedPending = existing.currentPendingAmount;
              final updated = CustomerEntity.fromCustomer(customerData);
              updated.id = existing.id; // Keep local ID
              updated.currentPendingAmount = preservedPending;
              await save(updated);
            }
          }
          // If not synced, local changes take precedence
        } else {
          // Create new
          final newCustomer = CustomerEntity.fromCustomer(customerData);
          await save(newCustomer);
        }
      },
      db: _db,
      prepare: () async {
        // One table read for the whole import (see ImportIndex).
        index = ImportIndex<CustomerEntity>(
          serverCustomers.isEmpty ? const [] : await _db.loadCustomers(),
          idOf: (c) => c.id,
          keysOf: (c) => [c.serverId, c.mobile],
        );
      },
    );

    notifyListeners();
  }

  // Get customers that need to be pushed to server
  Future<List<CustomerEntity>> getCustomersNeedingPush() async {
    return (await _db.loadUnsyncedCustomers())
        .where((customer) => customer.isSynced == false)
        .toList();
  }

  // Update customer with server response (after successful create/update)
  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> updateWithServerResponse(
    int localId,
    Map<String, dynamic> serverResponse, {
    CustomerEntity? sent,
  }) async {
    await _db.transaction(() async {
      final existing = await getCustomerById(localId);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());

      final updated = existing.copyWith(
        serverId: serverResponse['id'] as String?,
        isSynced: isSame,
      );

      await _db.saveCustomer(updated);
    });
  }

  // ==================== STATISTICS ====================

  // Get total customer count
  Future<int> getTotalCount() => _db.countActiveCustomers();

  // Get total pending amount across all customers
  Future<double> getTotalPendingAmount() async {
    final customers = await getAllCustomers();
    return customers.fold<double>(
      0,
      (total, c) => total + c.currentPendingAmount,
    );
  }

  // Get customers with pending balance (for dashboard)
  Future<List<CustomerEntity>> getCustomersWithPendingBalance() async {
    final customers = (await _db.loadCustomers())
        .where(
          (customer) =>
              customer.isDeleted == false && customer.currentPendingAmount > 0,
        )
        .toList();
    customers.sort(
      (a, b) => b.currentPendingAmount.compareTo(a.currentPendingAmount),
    );
    return customers;
  }
}
