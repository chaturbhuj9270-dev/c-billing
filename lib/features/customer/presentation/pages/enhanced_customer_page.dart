import '../../../../core/services/live_refresh_mixin.dart';
import 'dart:async';
import 'dart:io' show Directory, File;
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/access/tenant_context.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../data/datasources/customer_cache_datasource.dart';
import '../../offline/controllers/customer_offline_controller.dart';
import '../../offline/entities/customer_entity.dart';
import '../../data/services/customer_sync_service.dart';
import '../../data/services/customer_pending_report_service.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../event_order/offline/controllers/event_order_offline_controller.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../../event_order/domain/entities/event_order.dart';
import '../widgets/customer_summary_widget.dart';
import '../widgets/customer_filter_widget.dart';
import '../widgets/customer_list_widget.dart';
import 'customer_details_page.dart';
import 'customer_finance_page.dart';
import 'customer_transactions_page.dart';
import 'whatsapp_reminders_page.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_icon_fab.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/features/customer/domain/birth_date_picker_flow.dart';
import 'package:c_billing/features/customer/presentation/widgets/birth_date_pick_sheet.dart';

// Lets the desktop shell header open the add-customer sheet.
class CustomerScreenActions {
  static VoidCallback? add;

  /// Live callback so dashboard can open customers already filtered by pending.
  static void Function(CustomerSortField field, {bool ascending})? applySort;

  static void openPendingAmountSort() {
    applySort?.call(CustomerSortField.pendingAmount, ascending: false);
  }
}

class EnhancedCustomerPage extends StatefulWidget {
  final bool isEmbedded;
  final CustomerSortField? initialSortField;
  final bool initialSortAscending;

  const EnhancedCustomerPage({
    super.key,
    this.isEmbedded = false,
    this.initialSortField,
    this.initialSortAscending = true,
  });

  @override
  State<EnhancedCustomerPage> createState() => _EnhancedCustomerPageState();
}

class _EnhancedCustomerPageState extends State<EnhancedCustomerPage>
    with
        SingleTickerProviderStateMixin,
        LiveRefreshMixin<EnhancedCustomerPage> {
  @override
  Set<String> get liveRefreshEntities => const {
    'customers',
    'customer_transactions',
  };

  // Animation
  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;

  // Form controllers
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _contactController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  // Optional birth date (date only). A notifier so the sheet field updates
  // without rebuilding the whole page.
  final ValueNotifier<DateTime?> _birthDate = ValueNotifier<DateTime?>(null);
  final _formKey = GlobalKey<FormState>();

  // State
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  String? _editingCustomerId;
  List<Map<String, dynamic>> _customers = [];
  // Raw customer entities from the local database stream (used to recompute _customers)
  List<CustomerEntity> _customerEntities = [];
  String _searchQuery = '';
  CustomerDateFilter _dateFilter = CustomerDateFilter.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  // Newest customers first by default so a newly added customer is always on top
  late CustomerSortField _sortField;
  late bool _sortAscending;
  bool _isNavigatingAway = false;

  // local stream for real-time updates
  StreamSubscription<List<CustomerEntity>>? _customerStreamSub;
  // Event order stream for pending amount calculation
  StreamSubscription<List<EventOrderEntity>>? _eventOrderStreamSub;
  // Cached event pending amounts per customer (customerId -> total remaining)
  Map<String, double> _eventPendingByCustomer = {};
  // Firestore stream for cross-device real-time sync

  // Services
  final _auth = FirebaseAuth.instance;
  late final FirebaseFirestore _firestore;
  late AppLocalizations _localizations;
  final _cacheDataSource = CustomerCacheDataSource();

  @override
  void initState() {
    super.initState();
    _firestore = FirebaseFirestore.instance;
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    LanguageService.instance.addListener(_onLanguageChanged);

    // Setup animations
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _offsetAnimation =
        Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );
    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _sortField = widget.initialSortField ?? CustomerSortField.createdDate;
    _sortAscending = widget.initialSortField == null
        ? false
        : widget.initialSortAscending;
    CustomerScreenActions.add = _showAddCustomerSheet;
    CustomerScreenActions.applySort = _applyExternalSort;
    _checkUserAuthentication();
    _setupLocalStream();
    _setupEventOrderStream();
    _loadLocalCustomers();
    // Cross-device pull is LiveRefreshMixin (screen open) + pull-to-refresh;
    // do not full-collection .get() on every open.

    // Start animation after frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animController.forward();
    });
  }

  void _applyExternalSort(CustomerSortField field, {bool ascending = true}) {
    if (!mounted) return;
    setState(() {
      _sortField = field;
      _sortAscending = ascending;
    });
  }

  @override
  void dispose() {
    if (CustomerScreenActions.add == _showAddCustomerSheet) {
      CustomerScreenActions.add = null;
    }
    if (CustomerScreenActions.applySort == _applyExternalSort) {
      CustomerScreenActions.applySort = null;
    }
    _isNavigatingAway = true;
    _animController.dispose();
    _customerStreamSub?.cancel();
    _eventOrderStreamSub?.cancel();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    _birthDate.dispose();
    _addressController.dispose();
    LanguageService.instance.removeListener(_onLanguageChanged);
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) {
      setState(() {
        _localizations = AppLocalizations.of(
          LanguageService.instance.currentLanguage,
        );
      });
    }
  }

  void _checkUserAuthentication() {
    if (_auth.currentUser == null) {
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  // ━━━ DATA: Local stream (offline-first, real-time) ━━━

  Future<void> _loadLocalCustomers() async {
    try {
      final entities = await CustomerOfflineController.instance
          .getAllCustomers();
      if (!mounted || _isNavigatingAway) return;
      _customerEntities = entities;
      _rebuildCustomerList();
    } catch (e) {
      debugPrint('[EnhancedCustomer] local load error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setupLocalStream() {
    final offlineCtrl = CustomerOfflineController.instance;
    _customerStreamSub = offlineCtrl.watchAllCustomers().listen(
      (entities) {
        if (!mounted || _isNavigatingAway) return;
        _customerEntities = entities;
        _rebuildCustomerList();
        debugPrint(
          '[EnhancedCustomer] local stream: ${entities.length} customers',
        );
      },
      onError: (e) {
        debugPrint('[EnhancedCustomer] local stream error: $e');
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  // Watch event orders to compute per-customer event pending amounts
  void _setupEventOrderStream() {
    final eventCtrl = EventOrderOfflineController.instance;
    _eventOrderStreamSub = eventCtrl.watchAllEventOrders().listen(
      (orders) {
        if (!mounted || _isNavigatingAway) return;
        final pendingMap = <String, double>{};
        for (final order in orders) {
          final custId = order.customerId;
          if (custId == null || custId.isEmpty) continue;
          // Skip cancelled and convertedToBill orders
          if (order.status == OrderStatus.cancelled.index ||
              order.status == OrderStatus.convertedToBill.index) {
            continue;
          }
          pendingMap[custId] =
              (pendingMap[custId] ?? 0.0) + order.remainingAmount;
        }
        if (!mounted) return;
        _eventPendingByCustomer = pendingMap;
        _rebuildCustomerList();
        debugPrint(
          '[EnhancedCustomer] Event pending updated for ${pendingMap.length} customers',
        );
      },
      onError: (e) {
        debugPrint('[EnhancedCustomer] Event order stream error: $e');
      },
    );
  }

  // Rebuild _customers list from raw entities + event pending data
  void _rebuildCustomerList() {
    final mapped = _customerEntities.map(_entityToMap).toList();
    setState(() {
      _customers = mapped;
      _isLoading = false;
    });
  }

  // Convert CustomerEntity -> Map for UI
  Map<String, dynamic> _entityToMap(CustomerEntity entity) {
    final nameParts = entity.name.split(' ');
    final firstName = nameParts.isNotEmpty ? nameParts.first : '';
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
    return {
      'id': entity.serverId ?? 'local_${entity.id}',
      'localId': entity.id,
      'serverId': entity.serverId, // Explicit serverId field
      'firstName': firstName,
      'lastName': lastName,
      'contact': entity.mobile,
      'address': entity.address ?? '',
      'email': entity.email ?? '',
      'birthDate': entity.birthDate,
      'gstin': entity.gstin ?? '',
      'isActive': true,
      'isSynced': entity.isSynced,
      'currentPendingAmount':
          entity.currentPendingAmount +
          (_eventPendingByCustomer[entity.serverId] ?? 0.0) +
          (_eventPendingByCustomer['local_${entity.id}'] ?? 0.0),
      'billPendingAmount': entity.currentPendingAmount,
      'eventPendingAmount':
          (_eventPendingByCustomer[entity.serverId] ?? 0.0) +
          (_eventPendingByCustomer['local_${entity.id}'] ?? 0.0),
      'totalPurchases': entity.totalPurchases,
      'createdAt': entity.createdAt,
    };
  }

  // ━━━ DATA: pull-to-refresh (LiveSync + local reload) ━━━

  Future<void> _onPullRefresh() async {
    await PullToRefresh.syncAndReload(
      entities: liveRefreshEntities,
      reload: _loadLocalCustomers,
    );
    if (mounted && _customers.isNotEmpty) {
      _cacheDataSource.saveCustomers(_customers);
    }
  }

  // ━━━ FORM HELPERS ━━━

  void _clearForm() {
    _firstNameController.clear();
    _lastNameController.clear();
    _contactController.clear();
    _emailController.clear();
    _birthDate.value = null;
    _addressController.clear();
    _editingCustomerId = null;
    _isEditing = false;
  }

  void _editCustomer(Map<String, dynamic> customer) {
    _firstNameController.text = customer['firstName'] ?? '';
    _lastNameController.text = customer['lastName'] ?? '';
    _contactController.text = customer['contact'] ?? '';
    _emailController.text = (customer['email'] ?? '').toString();
    _birthDate.value = birthDateFromValue(customer['birthDate']);
    _addressController.text = customer['address'] ?? '';
    _editingCustomerId = customer['id'];
    _isEditing = true;
  }

  // ━━━ SAVE ━━━

  Future<void> _saveCustomer() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final firstName = _firstNameController.text.trim();
      final lastName = _lastNameController.text.trim();
      final fullName = [
        firstName,
        lastName,
      ].where((s) => s.isNotEmpty).join(' ');
      final contact = _contactController.text.trim();
      final email = _emailController.text.trim();
      final birthDate = _birthDate.value;
      final address = _addressController.text.trim();
      final offlineCtrl = CustomerOfflineController.instance;

      if (_isEditing && _editingCustomerId != null) {
        // Update existing customer
        final existing = await offlineCtrl.getCustomerByServerId(
          _editingCustomerId!,
        );
        if (existing != null) {
          // Do not touch gstin: B2C forms no longer collect it; keep any
          // previously stored optional value for sync / GSTR if present.
          await offlineCtrl.updateCustomer(
            id: existing.id,
            name: fullName,
            mobile: contact,
            address: address,
            email: email,
            birthDate: birthDate,
            clearBirthDate: birthDate == null,
          );
        } else {
          // Fallback: Firebase direct update under shop owner (not employee uid).
          final ownerId = TenantContext.dataOwnerIdOrNull;
          if (ownerId != null && ownerId.isNotEmpty) {
            await _firestore
                .collection('users')
                .doc(ownerId)
                .collection('customers')
                .doc(_editingCustomerId)
                .update({
                  'firstName': firstName,
                  'lastName': lastName,
                  'contact': contact,
                  'address': address,
                  'email': email,
                  'birthDate': birthDateToText(birthDate),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
            await _loadLocalCustomers();
          }
        }
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.customer,
        );

        // Trigger background sync for the update
        CustomerSyncService.instance.syncNow();

        _clearForm();
        if (mounted && context.mounted) {
          Navigator.pop(context);
          _showSnackbar(_localizations.customerUpdatedSuccess, false);
        }
      } else {
        // Create new -> local database first (offline-first)
        await offlineCtrl.addCustomer(
          name: fullName,
          mobile: contact,
          address: address,
          email: email.isEmpty ? null : email,
          birthDate: birthDate,
        );
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.customer,
        );
        CustomerSyncService.instance.syncNow();

        _clearForm();
        if (mounted && context.mounted) {
          Navigator.pop(context);
          _showSnackbar(_localizations.customerSavedOffline, false);
        }
      }
    } catch (e) {
      debugPrint('[EnhancedCustomer] Save error: $e');
      if (mounted && context.mounted) {
        _showSnackbar('${_localizations.errorSavingCustomer}: $e', true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ━━━ DELETE ━━━

  Future<void> _deleteCustomer(Map<String, dynamic> customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            _localizations.deleteCustomer,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              color: AppTheme.red,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _localizations.deleteCustomerConfirmation,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.red.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.red.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.accentSoft(context, 0.1),
                      ),
                      child: Center(
                        child: Text(
                          (customer['firstName'] ?? 'C')
                              .toString()
                              .substring(0, 1)
                              .toUpperCase(),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: AppColors.accent(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${customer['firstName'] ?? ''} ${customer['lastName'] ?? ''}'
                                .trim(),
                            style: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          if ((customer['contact'] ?? '').isNotEmpty)
                            Text(
                              customer['contact'],
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: AppColors.mutedText(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _localizations.actionCannotBeUndone,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                _localizations.cancel,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppTheme.grey,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.red,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _localizations.delete,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppTheme.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    try {
      final offlineCtrl = CustomerOfflineController.instance;
      final localId = customer['localId'] as int?;
      final serverId = customer['id'] as String?;

      if (localId != null) {
        await offlineCtrl.deleteCustomer(localId);
      } else if (serverId != null) {
        final existing = await offlineCtrl.getCustomerByServerId(serverId);
        if (existing != null) {
          await offlineCtrl.deleteCustomer(existing.id);
        } else {
          // Fallback: delete under shop owner (not employee uid).
          final ownerId = TenantContext.dataOwnerIdOrNull;
          if (ownerId != null && ownerId.isNotEmpty) {
            await _firestore
                .collection('users')
                .doc(ownerId)
                .collection('customers')
                .doc(serverId)
                .delete();
            await _loadLocalCustomers();
          }
        }
      }

      CustomerSyncService.instance.syncNow();
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.customer,
      );

      if (mounted && context.mounted) {
        _showSnackbar(_localizations.customerDeletedSuccess, false);
      }
    } catch (e) {
      debugPrint('[EnhancedCustomer] Delete error: $e');
      if (mounted && context.mounted) {
        _showSnackbar('${_localizations.errorDeletingCustomer}: $e', true);
      }
    }
  }

  // ━━━ NAVIGATION ━━━

  void _navigateToCustomerDetails(Map<String, dynamic> customer) {
    _isNavigatingAway = true;
    final localId = customer['localId'];
    showAppPage(
      context,
      CustomerDetailsPage(
        customerId: (customer['id'] ?? '').toString(),
        customerLocalId: localId?.toString(),
      ),
    ).then((_) {
      _isNavigatingAway = false;
      _loadLocalCustomers();
    });
  }

  // ━━━ SNACKBAR ━━━

  void _showSnackbar(String message, bool isError) {
    GlassyToast.show(context, message, isError: isError);
  }

  // ━━━ BUILD ━━━

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : GlassIconFab(
              tooltip: _localizations.addCustomer,
              onPressed: _showAddCustomerSheet,
            ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Header (only when not embedded)
            if (!widget.isEmbedded) _buildHeader(),

            // Main content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SlideTransition(
                  position: _offsetAnimation,
                  child: FadeTransition(
                    opacity: _opacityAnimation,
                    child: LayoutBuilder(
                      builder: (context, constraints) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 16),

                          // Summary stats
                          CustomerSummaryWidget(
                            customers: _customers,
                            searchQuery: _searchQuery,
                            dateFilter: _dateFilter,
                            customStartDate: _customStartDate,
                            customEndDate: _customEndDate,
                            customersLabel: _localizations.customers,
                            pendingLabel: _localizations.pendingAmount,
                            syncedLabel: _localizations.synced,
                            unsyncedLabel: _localizations.unsynced,
                          ),

                          const SizedBox(height: 16),

                          // Filters
                          CustomerFilterWidget(
                            searchQuery: _searchQuery,
                            sortField: _sortField,
                            sortAscending: _sortAscending,
                            onSearchChanged: (query) {
                              setState(() => _searchQuery = query);
                            },
                            onSortFieldChanged: (field) {
                              setState(() {
                                _sortField = field;
                                // Date defaults to newest first, others to A-Z / low-high
                                _sortAscending =
                                    field != CustomerSortField.createdDate;
                              });
                            },
                            onSortDirectionToggle: () {
                              setState(() => _sortAscending = !_sortAscending);
                            },
                            searchHint: _localizations.searchCustomers,
                            sortByNameLabel: _localizations.sortByName,
                            sortByDateLabel: _localizations.sortByDate,
                            sortByPendingLabel: _localizations.pendingAmount,
                            dateFilter: _dateFilter,
                            customStartDate: _customStartDate,
                            customEndDate: _customEndDate,
                            onDateFilterChanged: (filter) {
                              setState(() => _dateFilter = filter);
                            },
                            onCustomDateRangeSelected: (start, end) {
                              setState(() {
                                _customStartDate = DateTime(
                                  start.year,
                                  start.month,
                                  start.day,
                                );
                                _customEndDate = DateTime(
                                  end.year,
                                  end.month,
                                  end.day,
                                );
                                _dateFilter = CustomerDateFilter.custom;
                              });
                            },
                            dateAllLabel: _localizations.all,
                            dateThisMonthLabel: _localizations.thisMonth,
                            dateThisYearLabel: _localizations.thisYear,
                            dateLastYearLabel: _localizations.lastYear,
                            dateCustomLabel: _localizations.custom,
                          ),

                          const SizedBox(height: 10),
                          // Leaves the room to the list while the keyboard is open.
                          if (constraints.maxHeight >= 460)
                            WhatsAppRemindersEntry(customers: () => _customers)
                          else
                            const SizedBox.shrink(),
                          const SizedBox(height: 12),

                          // Customer list
                          Expanded(
                            child: CustomerListWidget(
                              customers: _customers,
                              isLoading: _isLoading,
                              searchQuery: _searchQuery,
                              sortField: _sortField,
                              sortAscending: _sortAscending,
                              dateFilter: _dateFilter,
                              customStartDate: _customStartDate,
                              customEndDate: _customEndDate,
                              onRefresh: _onPullRefresh,
                              onCustomerTap: _showCustomerDetails,
                              onCustomerLongPress: _showCustomerContextMenu,
                              onFinanceTap: _openCustomerFinance,
                              onTransactionsTap: _openCustomerTransactions,
                              onCollectTap: _openCollectPayment,
                              onReportTap: _openPendingReport,
                              reportTooltip:
                                  _localizations.customerPendingReport,
                              emptyTitle: _localizations.noCustomersYet,
                              emptySubtitle: _localizations.createFirstCustomer,
                              noResultsTitle: _localizations.noResultsFound,
                              noResultsSubtitle:
                                  _localizations.tryDifferentSearch,
                              pendingLabel: _localizations.syncPending
                                  .toLowerCase(),
                              birthdayTodayLabel:
                                  _localizations.customerBirthdayToday,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ━━━ HEADER ━━━

  Widget _buildHeader() {
    return AppTopBar(
      title: _localizations.manageCustomers,
      subtitle:
          '${_customers.length} ${_localizations.customers.toLowerCase()}',
    );
  }

  // ━━━ CUSTOMER FINANCE/HISTORY PAGE ━━━

  void _openCustomerFinance(Map<String, dynamic> customer) {
    // Get the explicit serverId if available
    final serverId = customer['serverId'] as String?;
    // Get the local integer local id
    final localId = customer['localId']?.toString() ?? '';

    // Use serverId if available, otherwise use local ID
    final customerId = (serverId != null && serverId.isNotEmpty)
        ? serverId
        : localId;

    debugPrint(
      '[CustomerFinance] Opening finance page - serverId: $serverId, localId: $localId, using customerId: $customerId',
    );

    final firstName = customer['firstName'] as String? ?? '';
    final lastName = customer['lastName'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();
    final contact = customer['contact'] as String? ?? '';
    final pendingAmount =
        (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;

    showAppPage(
      context,
      CustomerFinancePage(
        customerId: customerId,
        customerLocalId: localId,
        customerName: fullName.isNotEmpty ? fullName : 'Customer',
        customerContact: contact,
        currentPendingAmount: pendingAmount,
      ),
    );
  }

  // ━━━ CUSTOMER TRANSACTIONS PAGE ━━━

  void _openCustomerTransactions(
    Map<String, dynamic> customer, {
    bool autoOpenReceivePayment = false,
  }) {
    // Get the explicit serverId if available
    final serverId = customer['serverId'] as String?;
    // Get the local integer local id
    final localId = customer['localId']?.toString() ?? '';

    // Use serverId if available, otherwise use local ID
    final customerId = (serverId != null && serverId.isNotEmpty)
        ? serverId
        : localId;

    debugPrint(
      '[CustomerTransactions] Opening transactions page - serverId: $serverId, localId: $localId, using customerId: $customerId',
    );

    final firstName = customer['firstName'] as String? ?? '';
    final lastName = customer['lastName'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();
    final contact = customer['contact'] as String? ?? '';
    final pendingAmount =
        (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;

    showAppPage(
      context,
      CustomerTransactionsPage(
        customerId: customerId,
        customerLocalId: localId,
        customerName: fullName.isNotEmpty ? fullName : 'Customer',
        customerContact: contact,
        currentPendingAmount: pendingAmount,
        autoOpenReceivePayment: autoOpenReceivePayment,
      ),
    );
  }

  /// Desktop/mobile Collect — opens ledger and receive-payment sheet.
  void _openCollectPayment(Map<String, dynamic> customer) {
    final pending = (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0;
    if (pending <= 0) {
      if (mounted) {
        GlassyToast.show(
          context,
          'No pending amount to collect',
          kind: GlassyToastKind.warning,
        );
      }
      return;
    }
    _openCustomerTransactions(customer, autoOpenReceivePayment: true);
  }

  bool _isGeneratingReport = false;

  /// Builds the customer's pending-amount statement (PDF) and opens the
  /// preview. Its WhatsApp button opens that customer's chat with the PDF and a
  /// ready message attached. Read-only: never touches the ledger.
  Future<void> _openPendingReport(Map<String, dynamic> customer) async {
    if (_isGeneratingReport) return;
    _isGeneratingReport = true;

    BuildContext? dialogContext;
    var dialogOpen = true;
    void closeDialog() {
      if (dialogOpen) {
        dialogOpen = false;
        final ctx = dialogContext;
        if (ctx != null && ctx.mounted) Navigator.of(ctx).pop();
      }
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        dialogContext = ctx;
        return const Center(child: CircularProgressIndicator());
      },
    );

    try {
      final service = CustomerPendingReportService.instance;
      final shopFuture = ShopRepository()
          .getShopDetails()
          .timeout(const Duration(seconds: 5), onTimeout: () => Shop.empty)
          .catchError((Object _) => Shop.empty);
      final report = await service
          .load(customer)
          .timeout(const Duration(seconds: 30));
      final shop = await shopFuture;

      // The reminder text is also printed inside the PDF, so the single PDF
      // attachment carries the message even if WhatsApp drops a caption.
      final shopName = shop.shopName.trim().isNotEmpty
          ? shop.shopName.trim()
          : (shop.ownerName ?? '').trim();
      final message = _localizations.customerPendingWhatsAppMessage(
        report.customerName,
        shopName,
        CustomerPendingReportService.formatAmountGrouped(report.totalPending),
        CustomerPendingReportService.formatDate(report.generatedAt),
      );

      final bytes = await service
          .buildPdf(report, shop, message: message)
          .timeout(const Duration(seconds: 30));
      final safeName = report.customerName
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final fileName =
          'Pending_Report_${safeName.isEmpty ? 'Customer' : safeName}.pdf';

      File? file;
      if (!kIsWeb) {
        final dir = await Directory.systemTemp.createTemp('pending_report_');
        file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);
      }

      closeDialog();
      if (!mounted) return;
      await FilePreviewPage.open(
        context,
        file: file,
        bytes: kIsWeb ? bytes : null,
        fileName: 'Pending Report - ${report.customerName}',
        fileType: FilePreviewType.pdf,
        subtitle:
            'Pending ₹${CustomerPendingReportService.formatAmount(report.totalPending)}',
        customerPhone: report.phone.isEmpty ? null : report.phone,
        whatsAppMessage: report.phone.isEmpty ? null : message,
        // Light render: a 300 dpi A4 bitmap is ~35 MB and gets the app killed
        // while WhatsApp is open (black screen / restart on return).
        renderDpi: 130,
      );
    } catch (e) {
      debugPrint('[EnhancedCustomer] Pending report failed: $e');
      closeDialog();
      if (mounted) {
        GlassyToast.show(
          context,
          _localizations.customerReportFailed,
          isError: true,
        );
      }
    } finally {
      closeDialog();
      _isGeneratingReport = false;
    }
  }

  // ━━━ CUSTOMER DETAILS BOTTOM SHEET ━━━

  void _showCustomerDetails(Map<String, dynamic> customer) {
    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, controller) => _CustomerDetailsSheet(
          customer: customer,
          localizations: _localizations,
          scrollController: controller,
          onViewDetails: () {
            Navigator.pop(context);
            _navigateToCustomerDetails(customer);
          },
          onCollect: () {
            Navigator.pop(context);
            _openCollectPayment(customer);
          },
          onEdit: () {
            Navigator.pop(context);
            _showEditCustomerSheet(customer);
          },
          onDelete: () {
            Navigator.pop(context);
            _deleteCustomer(customer);
          },
        ),
      ),
    );
  }

  // ━━━ CUSTOMER CONTEXT MENU ━━━

  void _showCustomerContextMenu(Map<String, dynamic> customer) {
    showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlassSheetHandle(),
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              '${customer['firstName'] ?? ''} ${customer['lastName'] ?? ''}'
                  .trim(),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: AppColors.accent(context),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(height: 1),
          _buildContextMenuItem(
            icon: Icons.visibility_rounded,
            label: _localizations.viewDetails,
            onTap: () {
              Navigator.pop(context);
              _showCustomerDetails(customer);
            },
          ),
          _buildContextMenuItem(
            icon: Icons.account_balance_wallet_rounded,
            label: _localizations.viewBalance,
            onTap: () {
              Navigator.pop(context);
              _openCustomerFinance(customer);
            },
          ),
          if (((customer['currentPendingAmount'] as num?)?.toDouble() ?? 0) > 0)
            _buildContextMenuItem(
              icon: Icons.currency_rupee_rounded,
              label: 'Collect',
              onTap: () {
                Navigator.pop(context);
                _openCollectPayment(customer);
              },
            ),
          _buildContextMenuItem(
            icon: Icons.edit_rounded,
            label: _localizations.edit,
            onTap: () {
              Navigator.pop(context);
              _showEditCustomerSheet(customer);
            },
          ),
          _buildContextMenuItem(
            icon: Icons.delete_outline_rounded,
            label: _localizations.delete,
            isDestructive: true,
            onTap: () {
              Navigator.pop(context);
              _deleteCustomer(customer);
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildContextMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: isDestructive ? AppTheme.red : AppTheme.grey700,
            ),
            const SizedBox(width: 16),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: isDestructive
                    ? AppTheme.red
                    : AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ━━━ ADD/EDIT BOTTOM SHEETS ━━━

  void _showAddCustomerSheet() {
    _clearForm();
    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      builder: (_, controller) => _buildFormSheet(controller),
    );
  }

  void _showEditCustomerSheet(Map<String, dynamic> customer) {
    _editCustomer(customer);
    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      builder: (_, controller) => _buildFormSheet(controller),
    );
  }

  Widget _buildFormSheet(ScrollController scrollController) {
    return AppFormSheetScaffold(
      scrollController: scrollController,
      icon: Icons.person_add_alt_1_rounded,
      title: _isEditing
          ? _localizations.editCustomer
          : _localizations.addNewCustomer,
      onClose: () {
        _clearForm();
        Navigator.pop(context);
      },
      footer: AppFormSheetFooter(
        cancelLabel: _localizations.cancel,
        onCancel: () {
          _clearForm();
          Navigator.pop(context);
        },
        primaryLabel: _isEditing
            ? _localizations.update
            : _localizations.addCustomer,
        primaryIcon: Icons.check_rounded,
        primaryLoading: _isSaving,
        onPrimary: _isSaving ? null : _saveCustomer,
      ),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppFormSectionCard(
              title: _localizations.customerBasicDetails,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildField(
                        label: _localizations.firstName,
                        controller: _firstNameController,
                        textCapitalization: TextCapitalization.words,
                        isRequired: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildField(
                        label: _localizations.lastName,
                        controller: _lastNameController,
                        textCapitalization: TextCapitalization.words,
                        isRequired: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildField(
                  label: _localizations.contactNumber,
                  controller: _contactController,
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  isRequired: true,
                  maxLength: 10,
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppFormSectionCard(
              title: _localizations.customerContactDetails,
              children: [
                _buildField(
                  label: _localizations.emailAddress,
                  controller: _emailController,
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  isOptional: true,
                  extraValidator: (text) =>
                      text.isEmpty ||
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
                      ? null
                      : _localizations.customerInvalidEmail,
                ),
                const SizedBox(height: 14),
                _BirthDateField(
                  value: _birthDate,
                  pickerHelp: _localizations.customerBirthDate,
                  decoration: _fieldDecoration(
                    '${_localizations.customerBirthDate} (${_localizations.optional})',
                    Icons.cake_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppFormSectionCard(
              title: _localizations.address,
              children: [
                _buildField(
                  label: _localizations.address,
                  controller: _addressController,
                  textCapitalization: TextCapitalization.words,
                  icon: Icons.location_on_outlined,
                  maxLines: 2,
                  isOptional: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(String labelText, IconData? icon) {
    return InputDecoration(
      labelText: labelText,
      hintText: labelText,
      hintStyle: AppTextStyle(
        color: AppColors.fieldHint(context),
        fontFamily: 'Poppins',
      ),
      labelStyle: AppTextStyle(
        color: AppColors.secondaryText(context),
        fontFamily: 'Poppins',
      ),
      prefixIcon: icon == null
          ? null
          : Icon(icon, color: AppColors.secondaryText(context)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.accent(context), width: 2),
      ),
      filled: true,
      fillColor: AppColors.scaffold(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    int? maxLength,
    bool isRequired = false,
    bool isOptional = false,
    String? Function(String text)? extraValidator,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    final labelText = isRequired
        ? '$label *'
        : (isOptional ? '$label (${_localizations.optional})' : label);
    return TextFormField(
      controller: controller,
      textCapitalization: textCapitalization,
      inputFormatters: AppTextCase.formatters(textCapitalization),
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      style: AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        color: AppColors.fieldText(context),
      ),
      decoration: _fieldDecoration(labelText, icon),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (isRequired) {
          if (text.isEmpty) {
            return '$label ${_localizations.isRequired}';
          }
          if (label == _localizations.contactNumber && value!.length != 10) {
            return _localizations.contactMustBe10Digits;
          }
        }
        return extraValidator?.call(text);
      },
    );
  }
}

/// Read-only birth date field that opens year, then month, then day.
/// Tap the clear icon to remove the date. Optional: an empty value is saved
/// as "no birth date".
class _BirthDateField extends StatelessWidget {
  final ValueNotifier<DateTime?> value;
  final String pickerHelp;
  final InputDecoration decoration;

  const _BirthDateField({
    required this.value,
    required this.pickerHelp,
    required this.decoration,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final current = value.value;
    final initial = (current != null && !current.isAfter(now)) ? current : null;
    final picked = await BirthDatePickSheet.show(
      context,
      title: pickerHelp,
      initialDate: initial,
      firstDate: DateTime(birthDateFirstYear),
      lastDate: now,
    );
    if (picked != null) {
      value.value = DateTime(picked.year, picked.month, picked.day);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: value,
      builder: (context, date, _) {
        final text = date == null ? '' : DateFormat('dd MMM yyyy').format(date);
        return TextFormField(
          key: ValueKey(text),
          initialValue: text,
          readOnly: true,
          onTap: () => _pick(context),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.fieldText(context),
          ),
          decoration: decoration.copyWith(
            suffixIcon: date == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => value.value = null,
                  ),
          ),
        );
      },
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ CUSTOMER DETAILS BOTTOM SHEET ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━...

class _CustomerDetailsSheet extends StatelessWidget {
  final Map<String, dynamic> customer;
  final AppLocalizations localizations;
  final ScrollController scrollController;
  final VoidCallback onViewDetails;
  final VoidCallback? onCollect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CustomerDetailsSheet({
    required this.customer,
    required this.localizations,
    required this.scrollController,
    required this.onViewDetails,
    this.onCollect,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final fullName =
        '${customer['firstName'] ?? ''} ${customer['lastName'] ?? ''}'.trim();
    final firstName = (customer['firstName'] ?? '').toString();
    final contact = (customer['contact'] ?? '').toString();
    final address = (customer['address'] ?? '').toString();
    final email = (customer['email'] ?? '').toString().trim();
    final birthDate = birthDateFromValue(customer['birthDate']);
    final pendingAmount =
        (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
    final isSynced = customer['isSynced'] as bool? ?? true;

    final accentColor = AppColors.action(context);
    final initials = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'C';

    return Column(
      children: [
        const GlassSheetHandle(),
        Expanded(
          child: SingleChildScrollView(
            controller: scrollController,
            child: RepaintBoundary(child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with avatar
                    Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                accentColor,
                                accentColor.withValues(alpha: 0.7),
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accentColor.withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              initials,
                              style: AppTextStyle(
                                color: AppTheme.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      fullName.isNotEmpty ? fullName : '—',
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                        color: AppColors.accent(context),
                                      ),
                                    ),
                                  ),
                                  // Sync status badge - always show
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSynced
                                          ? AppTheme.green50
                                          : AppTheme.orange50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isSynced
                                              ? Icons.cloud_done_rounded
                                              : Icons.cloud_upload_rounded,
                                          size: 12,
                                          color: isSynced
                                              ? AppTheme.green700
                                              : AppTheme.orange700,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          isSynced
                                              ? localizations.synced
                                              : localizations.syncPending,
                                          style: AppTextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: isSynced
                                                ? AppTheme.green700
                                                : AppTheme.orange700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (contact.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.phone_rounded,
                                      size: 14,
                                      color: AppColors.mutedText(context),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      contact,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 14,
                                        color: AppColors.mutedText(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Pending amount card
                    if (pendingAmount > 0)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.red50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.red100),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.red100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.account_balance_wallet_rounded,
                                color: AppTheme.red700,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    localizations.pendingAmount,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppTheme.error,
                                    ),
                                  ),
                                  Text(
                                    '₹${pendingAmount.toStringAsFixed(2)}',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w700,
                                      fontSize: 20,
                                      color: AppTheme.red700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Email
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        context: context,
                        icon: Icons.email_outlined,
                        label: localizations.emailAddress,
                        value: email,
                      ),
                    ],

                    // Birth date
                    if (birthDate != null) ...[
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        context: context,
                        icon: Icons.cake_outlined,
                        label: localizations.customerBirthDate,
                        value: DateFormat('dd MMM yyyy').format(birthDate),
                      ),
                    ],

                    // Address
                    if (address.isNotEmpty && address != 'N/A') ...[
                      const SizedBox(height: 16),
                      _buildDetailRow(
                        context: context,
                        icon: Icons.location_on_outlined,
                        label: localizations.address,
                        value: address,
                      ),
                    ],

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Action buttons — Collect only when there is dues to receive.
                    if (pendingAmount > 0 && onCollect != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: _buildActionButton(
                          context: context,
                          icon: Icons.currency_rupee_rounded,
                          label: 'Collect',
                          onTap: onCollect!,
                          isPrimary: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: _buildActionButton(
                            context: context,
                            icon: Icons.visibility_rounded,
                            label: localizations.viewBalance,
                            onTap: onViewDetails,
                            isPrimary: pendingAmount <= 0 || onCollect == null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        _buildActionButton(
                          context: context,
                          icon: Icons.edit_rounded,
                          label: localizations.edit,
                          onTap: onEdit,
                        ),
                        const SizedBox(width: 12),
                        _buildActionButton(
                          context: context,
                          icon: Icons.delete_outline_rounded,
                          label: localizations.delete,
                          onTap: onDelete,
                          isDestructive: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            )),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.scaffold(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.isDark(context)
                  ? AppTheme.white.withValues(alpha: 0.1)
                  : AppColors.action(context).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 18,
              color: AppColors.isDark(context)
                  ? AppTheme.white
                  : AppColors.actionBright(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
    bool isDestructive = false,
  }) {
    final isDark = AppColors.isDark(context);
    final primaryFill = isDark ? AppTheme.white : AppColors.action(context);
    final onPrimary = isDark ? AppTheme.black : AppTheme.white;
    final destructiveFill = isDark
        ? AppTheme.red.withValues(alpha: 0.18)
        : AppTheme.red50;
    final muted = AppColors.secondaryText(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isPrimary
              ? primaryFill
              : isDestructive
              ? destructiveFill
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(12),
          border: isDestructive
              ? Border.all(
                  color: isDark
                      ? AppTheme.red.withValues(alpha: 0.4)
                      : AppTheme.red200,
                )
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isPrimary
                  ? onPrimary
                  : isDestructive
                  ? (isDark ? AppTheme.toneRose : AppTheme.red700)
                  : muted,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isPrimary
                    ? onPrimary
                    : isDestructive
                    ? (isDark ? AppTheme.toneRose : AppTheme.red700)
                    : muted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
