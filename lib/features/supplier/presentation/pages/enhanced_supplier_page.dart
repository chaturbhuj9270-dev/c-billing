import '../../../../core/services/live_refresh_mixin.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/communication_service.dart';
import '../../../../core/services/session_manager.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../offline/controllers/supplier_offline_controller.dart';
import '../../offline/entities/supplier_entity.dart';
import '../../data/services/supplier_sync_service.dart';
import '../widgets/supplier_summary_widget.dart';
import '../widgets/supplier_filter_widget.dart';
import '../widgets/supplier_list_widget.dart';
import 'supplier_transactions_page.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/master_data_form.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_icon_fab.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/ui/app_motion.dart';
import 'package:c_billing/core/ui/pane_visibility.dart';

// Lets the desktop shell header open the add-supplier sheet.
class SupplierScreenActions {
  static VoidCallback? add;
}

class EnhancedSupplierPage extends StatefulWidget {
  final bool isEmbedded;

  const EnhancedSupplierPage({super.key, this.isEmbedded = false});

  @override
  State<EnhancedSupplierPage> createState() => _EnhancedSupplierPageState();
}

class _EnhancedSupplierPageState extends State<EnhancedSupplierPage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<EnhancedSupplierPage>, PaneRefreshMixin<EnhancedSupplierPage> {
  @override
  Set<String> get liveRefreshEntities =>
      const {'suppliers', 'supplier_transactions'};

  // Animation
  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;

  // Form controllers
  final _agencyNameController = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _supplierCodeController = TextEditingController();
  final _contactController = TextEditingController();
  final _addressController = TextEditingController();
  final _emailController = TextEditingController();
  final _gstNumberController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // State
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  String? _editingSupplierId;
  int? _editingSupplierLocalId;
  List<Map<String, dynamic>> _suppliers = [];
  String _searchQuery = '';
  // Newest suppliers first by default so a newly added supplier is always on top
  SupplierSortField _sortField = SupplierSortField.createdDate;
  bool _sortAscending = false;
  bool _isNavigatingAway = false;

  // local stream for real-time updates
  StreamSubscription<List<SupplierEntity>>? _supplierStreamSub;
  // Firestore stream for cross-device real-time sync

  // Services
  final _auth = FirebaseAuth.instance;
  late AppLocalizations _localizations;
  late SessionManager _sessionManager;

  @override
  void initState() {
    super.initState();
    _sessionManager = SessionManager();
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

    SupplierScreenActions.add = _showAddSupplierSheet;
    _checkUserAuthentication();
    _setupLocalStream();
    // Cross-device pull is LiveRefreshMixin (screen open) + pull-to-refresh.

    // Start animation after frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _animController.forward();
    });
  }

  @override
  void dispose() {
    SupplierScreenActions.add = null;
    _isNavigatingAway = true;
    _animController.dispose();
    _supplierStreamSub?.cancel();
    _agencyNameController.dispose();
    _contactPersonController.dispose();
    _supplierCodeController.dispose();
    _contactController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _gstNumberController.dispose();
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

  Future<void> _loadLocalSuppliers() async {
    try {
      final entities = await SupplierOfflineController.instance
          .getAllSuppliers();
      if (!mounted || _isNavigatingAway) return;
      setState(() {
        _suppliers = entities.map(_entityToMap).toList();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[EnhancedSupplier] local load error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setupLocalStream() {
    final offlineCtrl = SupplierOfflineController.instance;
    _supplierStreamSub = pauseWhileHidden(
      offlineCtrl.watchAllSuppliers().listen(
      (entities) {
        if (!mounted || _isNavigatingAway) return;
        final mapped = entities.map(_entityToMap).toList();
        setState(() {
          _suppliers = mapped;
          _isLoading = false;
        });
        debugPrint(
          '[EnhancedSupplier] local stream: ${mapped.length} suppliers',
        );
      },
      onError: (e) {
        debugPrint('[EnhancedSupplier] local stream error: $e');
        if (mounted) setState(() => _isLoading = false);
      },
    ));
  }

  Map<String, dynamic> _entityToMap(SupplierEntity e) {
    return {
      'id': e.serverId ?? 'local_${e.id}',
      'localId': e.id,
      'firstName': e.firstName,
      'middleName': e.middleName,
      'lastName': e.lastName,
      'contactPerson': e.contactPerson,
      'supplierCode': e.supplierCode,
      'contact': e.contact,
      'address': e.address,
      'email': e.email,
      'gstNumber': e.gstNumber,
      'isActive': e.isActive,
      'isSynced': e.syncStatus == SupplierSyncStatus.synced,
      'syncStatus': e.syncStatus.name,
      // Display-only; ledger writes stay in SupplierTransactionOfflineController.
      'pendingPayable': e.pendingPayable,
      'createdAt': e.createdAt,
      'updatedAt': e.updatedAt,
    };
  }

  // ━━━ DATA: pull-to-refresh (LiveSync + local reload) ━━━

  Future<void> _onPullRefresh() async {
    await PullToRefresh.syncAndReload(
      entities: liveRefreshEntities,
      reload: _loadLocalSuppliers,
    );
  }

  // ━━━ DATA: Firestore Stream (cross-device sync) ━━━

  // ━━━ CRUD: Add/Edit/Delete ━━━

  /// The stored name in one piece. Older suppliers have it split in parts.
  String _wholeName(Map<String, dynamic> supplier) => [
    for (final key in const ['firstName', 'middleName', 'lastName'])
      (supplier[key] ?? '').toString().trim(),
  ].where((part) => part.isNotEmpty).join(' ');

  void _clearForm() {
    _agencyNameController.clear();
    _contactPersonController.clear();
    _supplierCodeController.clear();
    _contactController.clear();
    _addressController.clear();
    _emailController.clear();
    _gstNumberController.clear();
    _editingSupplierId = null;
    _editingSupplierLocalId = null;
    _isEditing = false;
  }

  Future<String> _generateNextSupplierCode() async {
    try {
      if (_suppliers.isEmpty) return '1';

      int maxCode = 0;
      for (var supplier in _suppliers) {
        final code = supplier['supplierCode'] as String?;
        if (code != null && code.isNotEmpty) {
          final numericCode = int.tryParse(code);
          if (numericCode != null && numericCode > maxCode) {
            maxCode = numericCode;
          }
        }
      }
      return '${maxCode + 1}';
    } catch (e) {
      return '1';
    }
  }

  void _showAddSupplierSheet() async {
    _clearForm();
    final nextCode = await _generateNextSupplierCode();
    _supplierCodeController.text = nextCode;

    if (!mounted) return;

    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      builder: (ctx, controller) =>
          _buildSupplierFormSheet(ctx, controller),
    );
  }

  void _showEditSupplierSheet(Map<String, dynamic> supplier) {
    _agencyNameController.text = _wholeName(supplier);
    _contactPersonController.text = (supplier['contactPerson'] ?? '')
        .toString();
    _supplierCodeController.text = supplier['supplierCode'] ?? '';
    _contactController.text = supplier['contact'] ?? '';
    _addressController.text = supplier['address'] ?? '';
    _emailController.text = (supplier['email'] ?? '').toString();
    _gstNumberController.text = (supplier['gstNumber'] ?? '').toString();
    _editingSupplierId = supplier['id'];
    _editingSupplierLocalId = supplier['localId'] as int?;
    _isEditing = true;

    showAppFormSheet(
      context: context,
      initialChildSize: 0.85,
      builder: (ctx, controller) =>
          _buildSupplierFormSheet(ctx, controller),
    );
  }

  Widget _buildSupplierFormSheet(
    BuildContext ctx,
    ScrollController scrollController,
  ) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        return AppFormSheetScaffold(
          scrollController: scrollController,
          icon: Icons.local_shipping_rounded,
          title: _isEditing
              ? _localizations.editSupplier
              : _localizations.addNewSupplier,
          onClose: () {
            _clearForm();
            Navigator.pop(ctx);
          },
          footer: AppFormSheetFooter(
            cancelLabel: _localizations.cancel,
            onCancel: () {
              _clearForm();
              Navigator.pop(ctx);
            },
            primaryLabel: _isEditing
                ? _localizations.update
                : _localizations.addSupplier,
            primaryIcon: Icons.check_rounded,
            primaryLoading: _isSaving,
            onPrimary: _isSaving
                ? null
                : () => _saveSupplier(ctx, setSheetState),
            leading: _isEditing
                ? TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => _deleteSupplier(ctx, setSheetState),
                    child: const Text(
                      'Delete',
                      style: AppTextStyle(
                        color: AppTheme.red,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : null,
          ),
          body: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppFormSectionCard(
                  title: _localizations.sectionBasicDetails,
                  children: [
                    _buildInputField(
                      label: _localizations.agencyName,
                      controller: _agencyNameController,
                      icon: Icons.storefront_outlined,
                      textCapitalization: TextCapitalization.words,
                      isRequired: true,
                    ),
                    const SizedBox(height: 14),
                    _buildInputField(
                      label: _localizations.supplierPerson,
                      controller: _contactPersonController,
                      icon: Icons.person_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                      isOptional: true,
                    ),
                    if (_isEditing) ...[
                      const SizedBox(height: 14),
                      _buildInputField(
                        label: _localizations.supplierCode,
                        controller: _supplierCodeController,
                        icon: Icons.qr_code_rounded,
                        isRequired: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  title: _localizations.sectionContactDetails,
                  children: [
                    _buildInputField(
                      label: _localizations.contactNumber,
                      controller: _contactController,
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      isRequired: true,
                      maxLength: 10,
                    ),
                    const SizedBox(height: 14),
                    _buildInputField(
                      label: _localizations.emailAddress,
                      controller: _emailController,
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      isOptional: true,
                      extraValidator: (text) =>
                          text.isEmpty || isValidEmailAddress(text)
                          ? null
                          : _localizations.invalidEmailAddress,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  title: _localizations.sectionBusinessDetails,
                  children: [
                    _buildInputField(
                      label: _localizations.gstNumber,
                      controller: _gstNumberController,
                      icon: Icons.receipt_long_outlined,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 15,
                      isOptional: true,
                      extraValidator: (text) =>
                          text.isEmpty || isValidGstin(text)
                          ? null
                          : _localizations.invalidGstNumber,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppFormSectionCard(
                  title: _localizations.address,
                  children: [
                    _buildInputField(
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
      },
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    IconData? icon,
    bool isRequired = false,
    bool isOptional = false,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
    bool isReadOnly = false,
    int? maxLength,
    String? Function(String text)? extraValidator,
  }) {
    final labelText = isRequired
        ? '$label *'
        : (isOptional ? '$label (${_localizations.optional})' : label);
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: AppTextCase.formatters(textCapitalization),
      maxLines: maxLines,
      minLines: maxLines,
      maxLength: maxLength,
      readOnly: isReadOnly,
      style: AppTextStyle(
        color: AppColors.fieldText(context),
        fontFamily: 'Poppins',
      ),
      decoration: masterFieldDecoration(
        context,
        labelText,
        icon,
        readOnly: isReadOnly,
      ).copyWith(
        suffixIcon: isReadOnly
            ? Tooltip(
                message: 'Auto-generated',
                child: Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: AppColors.mutedText(context),
                ),
              )
            : null,
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (isRequired && text.isEmpty) {
          return '$label ${_localizations.isRequired}';
        }
        if (label == _localizations.contactNumber &&
            value != null &&
            value.isNotEmpty &&
            value.length != 10) {
          return 'Contact number must be exactly 10 digits';
        }
        return extraValidator?.call(text);
      },
    );
  }

  Future<void> _saveSupplier(
    BuildContext ctx,
    void Function(void Function()) setSheetState,
  ) async {
    if (!_formKey.currentState!.validate()) return;

    setSheetState(() => _isSaving = true);

    try {
      final offlineCtrl = SupplierOfflineController.instance;
      final agencyName = _agencyNameController.text.trim().replaceAll(
        RegExp(r'\s+'),
        ' ',
      );

      if (_isEditing) {
        int? localId = _editingSupplierLocalId;
        if (localId == null && _editingSupplierId != null) {
          final existing = await offlineCtrl.getSupplierByServerId(
            _editingSupplierId!,
          );
          localId = existing?.id;
        }

        if (localId != null) {
          await offlineCtrl.updateSupplier(
            id: localId,
            // The agency name is one text; the old name parts are emptied.
            firstName: agencyName,
            middleName: '',
            lastName: '',
            contactPerson: _contactPersonController.text.trim(),
            supplierCode: _supplierCodeController.text.trim(),
            contact: _contactController.text,
            address: _addressController.text.trim(),
            email: _emailController.text.trim(),
            gstNumber: _gstNumberController.text.trim().toUpperCase(),
          );
        } else {
          throw Exception('Supplier not found');
        }
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.supplier,
        );
      } else {
        await offlineCtrl.addSupplier(
          firstName: agencyName,
          contactPerson: _contactPersonController.text.trim(),
          supplierCode: _supplierCodeController.text.trim(),
          contact: _contactController.text,
          address: _addressController.text.trim(),
          email: _emailController.text.trim(),
          gstNumber: _gstNumberController.text.trim().toUpperCase(),
        );
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.supplier,
        );
      }

      final syncResult = await SupplierSyncService.instance.syncNow();
      debugPrint('[EnhancedSupplier] Sync after save result: $syncResult');

      if (mounted && ctx.mounted) {
        Navigator.pop(ctx);
        GlassyToast.show(context, _isEditing
                  ? _localizations.supplierUpdatedSuccessfully
                  : _localizations.supplierAddedSuccessfully);
      }

      _clearForm();
    } catch (e) {
      if (mounted && ctx.mounted) {
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e), isError: true);
      }
    } finally {
      if (mounted) {
        setSheetState(() => _isSaving = false);
      }
    }
  }

  Future<void> _deleteSupplier(
    BuildContext ctx,
    void Function(void Function()) setSheetState,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Supplier'),
        content: const Text('Are you sure you want to delete this supplier?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setSheetState(() => _isSaving = true);

    try {
      final offlineCtrl = SupplierOfflineController.instance;
      int? localId = _editingSupplierLocalId;

      if (localId == null && _editingSupplierId != null) {
        final existing = await offlineCtrl.getSupplierByServerId(
          _editingSupplierId!,
        );
        localId = existing?.id;
      }

      if (localId != null) {
        await offlineCtrl.deleteSupplier(localId);
      } else {
        throw Exception('Supplier not found');
      }

      final syncResult = await SupplierSyncService.instance.syncNow();
      debugPrint('[EnhancedSupplier] Sync after delete result: $syncResult');
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.supplier,
      );

      if (mounted && ctx.mounted) {
        Navigator.pop(ctx);
        GlassyToast.show(context, _localizations.supplierDeletedSuccessfully);
      }

      _clearForm();
    } catch (e) {
      if (mounted && ctx.mounted) {
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e), isError: true);
      }
    } finally {
      if (mounted) {
        setSheetState(() => _isSaving = false);
      }
    }
  }

  // ━━━ UI: Context Menu ━━━

  void _openSupplierLedger(
    Map<String, dynamic> supplier, {
    bool autoOpenRecordPayment = false,
  }) {
    openSupplierTransactionsPage(
      context,
      supplier: supplier,
      autoOpenRecordPayment: autoOpenRecordPayment,
    );
  }

  /// Opens ledger and record-payment sheet when there is pending payable.
  void _openRecordPayment(Map<String, dynamic> supplier) {
    final pending =
        (supplier['pendingPayable'] as num?)?.toDouble() ?? 0.0;
    if (pending <= 0) {
      if (mounted) {
        GlassyToast.show(context, _localizations.addPayableFirst, kind: GlassyToastKind.warning);
      }
      return;
    }
    _openSupplierLedger(supplier, autoOpenRecordPayment: true);
  }

  void _showContextMenu(Map<String, dynamic> supplier) {
    final fullName =
        '${supplier['firstName'] ?? ''} ${supplier['lastName'] ?? ''}'.trim();
    final pending =
        (supplier['pendingPayable'] as num?)?.toDouble() ?? 0.0;
    showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlassSheetHandle(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              fullName.isNotEmpty ? fullName : _localizations.suppliers,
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
            icon: Icons.swap_horiz_rounded,
            label: _localizations.viewSupplierLedger,
            onTap: () {
              Navigator.pop(ctx);
              _openSupplierLedger(supplier);
            },
          ),
          if (pending > 0)
            _buildContextMenuItem(
              icon: Icons.payments_rounded,
              label: _localizations.recordSupplierPayment,
              onTap: () {
                Navigator.pop(ctx);
                _openRecordPayment(supplier);
              },
            ),
          _buildContextMenuItem(
            icon: Icons.edit_rounded,
            label: _localizations.edit,
            onTap: () {
              Navigator.pop(ctx);
              _showEditSupplierSheet(supplier);
            },
          ),
          if ((supplier['contact'] ?? '').toString().isNotEmpty)
            _buildContextMenuItem(
              icon: Icons.phone_rounded,
              label: 'Call ${supplier['contact']}',
              onTap: () {
                final phone = (supplier['contact'] ?? '').toString();
                Navigator.pop(ctx);
                CommunicationService.instance.makeCall(
                  phone,
                  context: context,
                );
              },
            ),
          _buildContextMenuItem(
            icon: Icons.delete_outline_rounded,
            label: _localizations.delete,
            isDestructive: true,
            onTap: () {
              Navigator.pop(ctx);
              _agencyNameController.text = _wholeName(supplier);
              _editingSupplierId = supplier['id'];
              _editingSupplierLocalId = supplier['localId'] as int?;
              _isEditing = true;
              _deleteSupplier(context, setState);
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

  // ━━━ BUILD ━━━

  @override
  Widget build(BuildContext context) {
    _sessionManager.resetSession();

    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton:
          widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : GlassIconFab(
              tooltip: _localizations.addSupplier,
              onPressed: _showAddSupplierSheet,
            ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (!widget.isEmbedded)
              AppTopBar(
                title: _localizations.mySuppliers,
                subtitle:
                    '${_suppliers.length} ${_localizations.suppliers.toLowerCase()}',
                onBack: () {
                  _isNavigatingAway = true;
                  Navigator.of(context).pop();
                },
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SlideTransition(
                  position: _offsetAnimation,
                  child: FadeTransition(
                    opacity: _opacityAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        SupplierSummaryWidget(
                          suppliers: _suppliers,
                          searchQuery: _searchQuery,
                          suppliersLabel: _localizations.suppliers,
                          pendingLabel: _localizations.pendingPayable,
                          syncedLabel: _localizations.synced,
                          unsyncedLabel: _localizations.unsynced,
                        ),
                        const SizedBox(height: 16),
                        // The table has its own search and sorts by its headings.
                        if (!DesktopCanvas.wide(context)) ...[
                          SupplierFilterWidget(
                            searchQuery: _searchQuery,
                            onSearchChanged: (q) =>
                                setState(() => _searchQuery = q),
                            sortField: _sortField,
                            onSortFieldChanged: (f) => setState(() {
                              _sortField = f;
                              _sortAscending =
                                  f != SupplierSortField.createdDate;
                            }),
                            sortAscending: _sortAscending,
                            onSortDirectionToggle: () => setState(
                              () => _sortAscending = !_sortAscending,
                            ),
                            searchHint: _localizations.searchSuppliers,
                          ),
                          const SizedBox(height: 16),
                        ],
                        Expanded(
                          child: SupplierListWidget(
                            suppliers: _suppliers,
                            isLoading: _isLoading,
                            searchQuery: _searchQuery,
                            onSearchChanged: (q) =>
                                setState(() => _searchQuery = q),
                            searchHint: _localizations.searchSuppliers,
                            sortField: _sortField,
                            sortAscending: _sortAscending,
                            onRefresh: _onPullRefresh,
                            onSupplierTap: _showEditSupplierSheet,
                            onSupplierLongPress: _showContextMenu,
                            onLedgerTap: _openSupplierLedger,
                            onPayTap: _openRecordPayment,
                            pendingPayableLabel: _localizations.pendingPayable,
                            viewLedgerLabel: _localizations.viewSupplierLedger,
                            pendingLabel:
                                _localizations.syncPending.toLowerCase(),
                            emptyTitle: _localizations.noSuppliersYetPage,
                            emptySubtitle: _localizations.createFirstSupplier,
                            noResultsTitle: _localizations.noResultsFound,
                            noResultsSubtitle:
                                _localizations.tryDifferentSearch,
                          ),
                        ),
                      ],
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
}
