import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/inventory_management/domain/utils/quick_add_party_logic.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/entities/supplier_entity.dart';

/// Result of the purchase FAB supplier step.
class PurchaseSupplierPick {
  final String id;
  final String fullName;
  final String? gstNumber;
  final double pendingPayable;

  const PurchaseSupplierPick({
    required this.id,
    required this.fullName,
    this.gstNumber,
    required this.pendingPayable,
  });

  Map<String, dynamic> toLockedSupplierMap() => {
        'id': id,
        'fullName': fullName,
        if (gstNumber != null && gstNumber!.isNotEmpty) 'gstNumber': gstNumber,
      };
}

/// AppFormSheet: search/pick supplier or quick-add.
abstract final class PurchaseSupplierPickSheet {
  static Future<PurchaseSupplierPick?> show(BuildContext context) {
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    return showAppFormSheet<PurchaseSupplierPick>(
      context: context,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (sheetContext, controller) => _PurchaseSupplierPickBody(
        scrollController: controller,
        localizations: l,
      ),
    );
  }
}

class _PurchaseSupplierPickBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;

  const _PurchaseSupplierPickBody({
    required this.scrollController,
    required this.localizations,
  });

  @override
  State<_PurchaseSupplierPickBody> createState() =>
      _PurchaseSupplierPickBodyState();
}

class _PurchaseSupplierPickBodyState extends State<_PurchaseSupplierPickBody> {
  final _searchCtrl = TextEditingController();
  List<SupplierEntity> _all = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await SupplierOfflineController.instance.getAllSuppliers();
      if (!mounted) return;
      setState(() {
        _all = rows.where((s) => s.isActive).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _all = const [];
        _loading = false;
      });
    }
  }

  List<SupplierEntity> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all.where((s) {
      final name = s.fullName.toLowerCase();
      final code = s.supplierCode.toLowerCase();
      final contact = s.contact.toLowerCase();
      return name.contains(q) || code.contains(q) || contact.contains(q);
    }).toList();
  }

  PurchaseSupplierPick _fromEntity(SupplierEntity s) {
    // Same id scheme as PurchasePage._suppliers / QuickAddPartySheet.
    final id = purchaseSupplierPickerId(
      serverId: s.serverId,
      localId: s.id,
    );
    return PurchaseSupplierPick(
      id: id,
      fullName: s.fullName,
      gstNumber: s.gstNumber.trim().isEmpty ? null : s.gstNumber.trim(),
      pendingPayable: s.pendingPayable,
    );
  }

  Future<void> _quickAdd() async {
    final result = await QuickAddPartySheet.supplier(context);
    if (result == null || !mounted) return;
    final item = result.pickerItem;
    final id = item['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final gst = item['gstNumber']?.toString();
    Navigator.of(context).pop(
      PurchaseSupplierPick(
        id: id,
        fullName: item['fullName']?.toString() ??
            item['name']?.toString() ??
            '',
        gstNumber: (gst == null || gst.trim().isEmpty) ? null : gst.trim(),
        pendingPayable:
            (item['pendingPayable'] as num?)?.toDouble() ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.local_shipping_rounded,
      title: l.selectSupplierToPurchase,
      subtitle: l.addPurchase,
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.addSupplier,
          icon: Icons.person_add_alt_1_rounded,
          expanded: true,
          onPressed: _quickAdd,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: l.searchSupplier,
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppColors.scaffold(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.person_search_rounded,
                    size: 40,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _searchCtrl.text.trim().isEmpty
                        ? l.noSuppliersAvailable
                        : l.noSuppliersFound,
                    textAlign: TextAlign.center,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppPillButton(
                    label: l.addSupplier,
                    icon: Icons.person_add_alt_1_rounded,
                    onPressed: _quickAdd,
                  ),
                ],
              ),
            )
          else
            ..._filtered.map((s) {
              final pick = _fromEntity(s);
              final action = AppColors.action(context);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context, pick),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border(context)),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.black.withValues(
                              alpha:
                                  AppColors.isDark(context) ? 0.22 : 0.04,
                            ),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: action.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.storefront_rounded,
                              color: AppColors.actionBright(context),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pick.fullName,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppColors.primaryText(context),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${l.pendingPayable}: ${MoneyFormat.rupee(pick.pendingPayable)}',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.mutedText(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
