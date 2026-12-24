import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../customer/data/services/customer_transaction_sync_service.dart';
import '../../../customer/offline/controllers/customer_transaction_offline_controller.dart';
import '../../data/services/event_order_sync_service.dart';
import '../../domain/entities/event_order.dart';
import '../../domain/entities/event_service_charge.dart';
import '../../domain/entities/sub_event.dart';
import '../../domain/entities/order_item.dart';
import '../../domain/utils/event_order_cancel_math.dart';
import '../../offline/controllers/event_order_offline_controller.dart';
import 'event_order_state.dart';

// Cubit for managing Event/Sales Order operations Uses offline-first approach with local database
class EventOrderCubit extends Cubit<EventOrderState> {
  final EventOrderOfflineController _controller;

  EventOrderCubit({EventOrderOfflineController? controller})
    : _controller = controller ?? EventOrderOfflineController.instance,
      super(const EventOrderInitial());

  // Load all event orders
  Future<void> loadEventOrders({
    OrderType? filterType,
    OrderStatus? filterStatus,
    String? searchQuery,
  }) async {
    final previousOrders = state is EventOrderLoaded
        ? (state as EventOrderLoaded).orders
        : null;

    emit(EventOrderLoading(previousOrders: previousOrders));

    try {
      List<EventOrder> orders;

      if (searchQuery != null && searchQuery.isNotEmpty) {
        final entities = await _controller.searchEventOrders(searchQuery);
        orders = entities.map((e) => e.toDomain()).toList();
      } else if (filterType != null) {
        final entities = await _controller.getEventOrdersByType(filterType);
        orders = entities.map((e) => e.toDomain()).toList();
      } else if (filterStatus != null) {
        final entities = await _controller.getEventOrdersByStatus(filterStatus);
        orders = entities.map((e) => e.toDomain()).toList();
      } else {
        final entities = await _controller.getAllEventOrders();
        orders = entities.map((e) => e.toDomain()).toList();
      }

      // Status must apply on top of type/search (previously ignored when
      // filterType was also set, so a Pending chip kept cancelled cards).
      if (filterStatus != null) {
        orders = orders.where((o) => o.status == filterStatus).toList();
      }

      emit(
        EventOrderLoaded(
          orders: orders,
          filterType: filterType,
          filterStatus: filterStatus,
          searchQuery: searchQuery,
        ),
      );
    } catch (e) {
      debugPrint('[EventOrderCubit] Error loading orders: $e');
      emit(
        EventOrderError(message: e.toString(), previousOrders: previousOrders),
      );
    }
  }

  // Load event order by ID
  Future<void> loadEventOrderById(int id) async {
    emit(const EventOrderLoading());

    try {
      final entity = await _controller.getEventOrderById(id);
      if (entity != null) {
        emit(EventOrderDetailLoaded(order: entity.toDomain()));
      } else {
        emit(const EventOrderError(message: 'Order not found'));
      }
    } catch (e) {
      debugPrint('[EventOrderCubit] Error loading order: $e');
      emit(EventOrderError(message: e.toString()));
    }
  }

  // Create a new event order
  /// False when nothing was saved.
  Future<bool> createEventOrder({
    required OrderType orderType,
    String? customerId,
    required String customerName,
    String customerContact = '',
    String? customerAddress,
    required String orderName,
    String? description,
    required DateTime eventDate,
    String? eventLocation,
    List<SubEvent> subEvents = const [],
    List<OrderItem> items = const [],
    double eventCharges = 0.0,
    List<EventServiceCharge> serviceCharges = const [],
    double advanceAmount = 0.0,
    String? notes,
    Map<String, dynamic>? customData,
  }) async {
    emit(const EventOrderSaving());

    try {
      final entity = await _controller.addEventOrder(
        orderType: orderType,
        customerId: customerId,
        customerName: customerName,
        customerContact: customerContact,
        customerAddress: customerAddress,
        orderName: orderName,
        description: description,
        eventDate: eventDate,
        eventLocation: eventLocation,
        subEvents: subEvents,
        items: items,
        eventCharges: eventCharges,
        serviceCharges: serviceCharges,
        advanceAmount: advanceAmount,
        notes: notes,
        customData: customData,
      );

      emit(EventOrderSaved(order: entity.toDomain(), isNew: true));

      // Trigger sync to upload to server
      EventOrderSyncService.instance.syncNow();

      // Notify dashboard to refresh profit calculations
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.eventOrder,
      );

      // Reload list after creating
      await loadEventOrders();
      return true;
    } catch (e) {
      debugPrint('[EventOrderCubit] Error creating order: $e');
      emit(EventOrderError(message: e.toString()));
      return false;
    }
  }

  // Update an existing event order
  /// False when nothing was saved.
  Future<bool> updateEventOrder({
    required int id,
    OrderType? orderType,
    String? customerId,
    String? customerName,
    String? customerContact,
    String? customerAddress,
    String? orderName,
    String? description,
    DateTime? eventDate,
    String? eventLocation,
    List<SubEvent>? subEvents,
    List<OrderItem>? items,
    double? eventCharges,
    List<EventServiceCharge>? serviceCharges,
    double? advanceAmount,
    String? notes,
    OrderStatus? status,
    String? convertedBillId,
    Map<String, dynamic>? customData,
  }) async {
    emit(const EventOrderSaving());

    try {
      final entity = await _controller.updateEventOrder(
        id: id,
        orderType: orderType,
        customerId: customerId,
        customerName: customerName,
        customerContact: customerContact,
        customerAddress: customerAddress,
        orderName: orderName,
        description: description,
        eventDate: eventDate,
        eventLocation: eventLocation,
        subEvents: subEvents,
        items: items,
        eventCharges: eventCharges,
        serviceCharges: serviceCharges,
        advanceAmount: advanceAmount,
        notes: notes,
        status: status,
        convertedBillId: convertedBillId,
        customData: customData,
      );

      if (entity != null) {
        emit(EventOrderSaved(order: entity.toDomain(), isNew: false));

        // Trigger sync to upload to server
        EventOrderSyncService.instance.syncNow();

        // Notify dashboard to refresh profit calculations
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.eventOrder,
        );
      } else {
        emit(const EventOrderError(message: 'Order not found'));
      }

      // Reload list after updating
      await loadEventOrders();
      return entity != null;
    } catch (e) {
      debugPrint('[EventOrderCubit] Error updating order: $e');
      emit(EventOrderError(message: e.toString()));
      return false;
    }
  }

  // Delete an event order
  Future<void> deleteEventOrder(int id) async {
    emit(const EventOrderSaving());

    try {
      final success = await _controller.deleteEventOrder(id);
      if (success) {
        emit(const EventOrderDeleted());

        // Trigger sync to update server
        EventOrderSyncService.instance.syncNow();

        // Notify dashboard to refresh profit calculations
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.eventOrder,
        );

        // Reload list after deleting
        await loadEventOrders();
      } else {
        emit(const EventOrderError(message: 'Failed to delete order'));
      }
    } catch (e) {
      debugPrint('[EventOrderCubit] Error deleting order: $e');
      emit(EventOrderError(message: e.toString()));
    }
  }

  // Update order status
  Future<void> updateOrderStatus(int id, OrderStatus status) async {
    await updateEventOrder(id: id, status: status);
  }

  /// Resolves a domain [EventOrder.id] (`local_N` or Firestore server id) to
  /// the Drift local row id used by the offline controller.
  Future<int?> resolveLocalOrderId(String orderId) async {
    final parsed = EventOrderCancelMath.tryParseLocalId(orderId);
    if (parsed != null) return parsed;
    final byServer = await _controller.getEventOrderByServerId(orderId);
    return byServer?.id;
  }

  /// Cancel an event / sales order with a required reason.
  ///
  /// [orderId] is the domain id (`local_N` or server id). When
  /// [refundAdvance] is true and prepaid advance remains, credits the
  /// customer ledger through [CustomerTransactionOfflineController] only
  /// (never from the event offline controller) **before** cancelling the
  /// order so a failed refund leaves the order open for retry.
  ///
  /// Returns true when the order was cancelled (and optional refund applied).
  Future<bool> cancelEventOrder({
    required String orderId,
    required String reason,
    bool refundAdvance = true,
  }) async {
    final prior = state is EventOrderLoaded
        ? state as EventOrderLoaded
        : null;
    emit(const EventOrderSaving());

    try {
      final id = await resolveLocalOrderId(orderId);
      if (id == null) {
        emit(
          EventOrderError(
            message: 'Order not found',
            previousOrders: prior?.orders,
          ),
        );
        if (prior != null) {
          await loadEventOrders(
            filterType: prior.filterType,
            filterStatus: prior.filterStatus,
            searchQuery: prior.searchQuery,
          );
        }
        return false;
      }

      final before = await _controller.getEventOrderById(id);
      if (before == null) {
        emit(
          EventOrderError(
            message: 'Order not found',
            previousOrders: prior?.orders,
          ),
        );
        if (prior != null) {
          await loadEventOrders(
            filterType: prior.filterType,
            filterStatus: prior.filterStatus,
            searchQuery: prior.searchQuery,
          );
        }
        return false;
      }

      final refundable = EventOrderCancelMath.refundableAdvance(
        advanceAmount: before.advanceAmount,
        refundedAdvanceAmount: before.refundedAdvanceAmount,
      );
      final shouldRefund =
          refundAdvance && refundable > EventOrderCancelMath.epsilon;

      // Refund-first when checked: never cancel if the ledger credit fails
      // (order stays open so the user can retry). Then cancel + mark refunded.
      if (shouldRefund) {
        final customerId = before.customerId;
        if (customerId != null && customerId.isNotEmpty) {
          final orderRef = before.serverId ?? 'local_${before.id}';
          await CustomerTransactionOfflineController.instance
              .addEventAdvanceRefundTransaction(
            customerId: customerId,
            customerName: before.customerName,
            amount: refundable,
            eventOrderId: orderRef,
            description:
                'Order cancel advance refund: ${before.orderName} — ${reason.trim()}',
          );
          CustomerTransactionSyncService.instance.syncNow();
        } else {
          debugPrint(
            '[EventOrderCubit] Cancel refund skipped: order $id has no customerId',
          );
        }
      }

      var entity = await _controller.cancelEventOrder(
        id: id,
        reason: reason,
      );

      if (entity == null) {
        emit(
          EventOrderError(
            message: 'Order not found',
            previousOrders: prior?.orders,
          ),
        );
        if (prior != null) {
          await loadEventOrders(
            filterType: prior.filterType,
            filterStatus: prior.filterStatus,
            searchQuery: prior.searchQuery,
          );
        }
        return false;
      }

      if (shouldRefund &&
          before.customerId != null &&
          before.customerId!.isNotEmpty) {
        entity = await _controller.markAdvanceRefunded(
              id: id,
              amount: refundable,
            ) ??
            entity;
      }

      emit(EventOrderSaved(order: entity.toDomain(), isNew: false));
      EventOrderSyncService.instance.syncNow();
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.eventOrder,
      );
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.customer,
      );
      await loadEventOrders(
        filterType: prior?.filterType,
        filterStatus: prior?.filterStatus,
        searchQuery: prior?.searchQuery,
      );
      return true;
    } catch (e) {
      debugPrint('[EventOrderCubit] Error cancelling order: $e');
      emit(
        EventOrderError(
          message: e.toString(),
          previousOrders: prior?.orders,
        ),
      );
      if (prior != null) {
        await loadEventOrders(
          filterType: prior.filterType,
          filterStatus: prior.filterStatus,
          searchQuery: prior.searchQuery,
        );
      }
      return false;
    }
  }

  // Get pending orders for customer
  Future<List<EventOrder>> getCustomerPendingOrders(String customerId) async {
    final entities = await _controller.getEventOrdersByCustomerId(customerId);
    return entities
        .where((e) => e.status < OrderStatus.delivered.index)
        .map((e) => e.toDomain())
        .toList();
  }

  // Get upcoming events
  Future<List<EventOrder>> getUpcomingEvents() async {
    final entities = await _controller.getUpcomingEvents();
    return entities.map((e) => e.toDomain()).toList();
  }

  // Get statistics
  Future<Map<String, dynamic>> getStatistics() async {
    final pendingAmount = await _controller.getTotalPendingAmount();
    final advanceAmount = await _controller.getTotalAdvanceAmount();
    final statusCounts = await _controller.getOrderCountByStatus();
    final totalCount = await _controller.getTotalCount();

    return {
      'pendingAmount': pendingAmount,
      'advanceAmount': advanceAmount,
      'statusCounts': statusCounts,
      'totalCount': totalCount,
    };
  }
}
