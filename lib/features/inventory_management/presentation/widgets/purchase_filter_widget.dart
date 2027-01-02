import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_totals_math.dart';

// Filter options for purchase list
enum PurchaseDateFilter { all, today, thisMonth, thisYear, custom }

/// Maps UI filter chips to [PurchaseTotalsPeriod] (shared TOTAL VALUE math).
PurchaseTotalsPeriod purchaseDateFilterToPeriod(PurchaseDateFilter filter) {
  switch (filter) {
    case PurchaseDateFilter.all:
      return PurchaseTotalsPeriod.all;
    case PurchaseDateFilter.today:
      return PurchaseTotalsPeriod.today;
    case PurchaseDateFilter.thisMonth:
      return PurchaseTotalsPeriod.thisMonth;
    case PurchaseDateFilter.thisYear:
      return PurchaseTotalsPeriod.thisYear;
    case PurchaseDateFilter.custom:
      return PurchaseTotalsPeriod.custom;
  }
}

// Sticky filter widget for purchase list Features: All/Today toggle, Supplier searchable dropdown
class PurchaseFilterWidget extends StatefulWidget {
  final PurchaseDateFilter selectedDateFilter;
  final String? selectedSupplierId;
  final List<Map<String, dynamic>> suppliers;
  final ValueChanged<PurchaseDateFilter> onDateFilterChanged;
  final ValueChanged<String?> onSupplierChanged;
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final Function(DateTime?, DateTime?)? onCustomDateRangeSelected;
  final String allLabel;
  final String todayLabel;
  final String thisMonthLabel;
  final String thisYearLabel;
  final String customLabel;
  final String supplierLabel;

  /// One joined row for the toolbar of the desktop table.
  final bool toolbar;

  const PurchaseFilterWidget({
    super.key,
    required this.selectedDateFilter,
    required this.selectedSupplierId,
    required this.suppliers,
    required this.onDateFilterChanged,
    required this.onSupplierChanged,
    this.customStartDate,
    this.customEndDate,
    this.onCustomDateRangeSelected,
    this.allLabel = 'All',
    this.todayLabel = 'Today',
    this.thisMonthLabel = 'Month',
    this.thisYearLabel = 'Year',
    this.customLabel = 'Custom',
    this.supplierLabel = 'Supplier',
    this.toolbar = false,
  });

  @override
  State<PurchaseFilterWidget> createState() => _PurchaseFilterWidgetState();
}

class _PurchaseFilterWidgetState extends State<PurchaseFilterWidget> {
  final _supplierSearchController = TextEditingController();
  late AppLocalizations _localizations;

  @override
  void dispose() {
    _supplierSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    if (widget.toolbar) return _buildToolbar(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppHorizontalChipStrip(
          child: Row(
            children: [
              _buildFilterChip(
                label: widget.allLabel,
                isSelected:
                    widget.selectedDateFilter == PurchaseDateFilter.all,
                onTap: () =>
                    widget.onDateFilterChanged(PurchaseDateFilter.all),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label: widget.todayLabel,
                isSelected:
                    widget.selectedDateFilter == PurchaseDateFilter.today,
                onTap: () =>
                    widget.onDateFilterChanged(PurchaseDateFilter.today),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label: widget.thisMonthLabel,
                isSelected:
                    widget.selectedDateFilter ==
                    PurchaseDateFilter.thisMonth,
                onTap: () => widget.onDateFilterChanged(
                  PurchaseDateFilter.thisMonth,
                ),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label: widget.thisYearLabel,
                isSelected:
                    widget.selectedDateFilter ==
                    PurchaseDateFilter.thisYear,
                onTap: () => widget.onDateFilterChanged(
                  PurchaseDateFilter.thisYear,
                ),
              ),
              const SizedBox(width: 8),
              _buildFilterChip(
                label:
                    widget.selectedDateFilter ==
                            PurchaseDateFilter.custom &&
                        widget.customStartDate != null
                    ? _formatCustomDateLabel()
                    : widget.customLabel,
                isSelected:
                    widget.selectedDateFilter ==
                    PurchaseDateFilter.custom,
                onTap: () => _showCustomDatePicker(context),
              ),
              const SizedBox(width: 8),
              _buildSupplierDropdown(),
            ],
          ),
        ),
        if (widget.selectedDateFilter != PurchaseDateFilter.all ||
            widget.selectedSupplierId != null) ...[
          const SizedBox(height: 8),
          _buildActiveFiltersRow(),
        ],
      ],
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final selected = widget.selectedDateFilter;
    final options = [
      (PurchaseDateFilter.all, widget.allLabel),
      (PurchaseDateFilter.today, widget.todayLabel),
      (PurchaseDateFilter.thisMonth, widget.thisMonthLabel),
      (PurchaseDateFilter.thisYear, widget.thisYearLabel),
      (
        PurchaseDateFilter.custom,
        selected == PurchaseDateFilter.custom
            ? _formatCustomDateLabel()
            : widget.customLabel,
      ),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 38,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.chipFill(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (filter, label) in options)
                Material(
                  color: filter == selected
                      ? AppColors.action(context)
                      : AppTheme.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => filter == PurchaseDateFilter.custom
                        ? _showCustomDatePicker(context)
                        : widget.onDateFilterChanged(filter),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: filter == selected
                              ? AppTheme.white
                              : AppColors.secondaryText(context),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _buildSupplierDropdown(),
        if (widget.selectedSupplierId != null)
          IconButton(
            tooltip: _localizations.clearText,
            onPressed: () => widget.onSupplierChanged(null),
            icon: const Icon(Icons.close_rounded, size: 16),
          ),
      ],
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final accent = AppColors.action(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isSelected ? accent : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? accent : AppColors.border(context),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: isSelected
                ? AppTheme.white
                : AppColors.secondaryText(context),
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierDropdown() {
    Map<String, dynamic>? selectedSupplier;
    if (widget.selectedSupplierId != null) {
      try {
        selectedSupplier = widget.suppliers.firstWhere(
          (s) => s['id'] == widget.selectedSupplierId,
        );
      } catch (_) {
        selectedSupplier = null;
      }
    }

    final displayText = selectedSupplier != null && selectedSupplier.isNotEmpty
        ? (selectedSupplier['fullName'] ??
              selectedSupplier['firstName'] ??
              'Supplier')
        : widget.supplierLabel;

    return GestureDetector(
      onTap: () => _showSupplierPicker(context),
      child: Container(
        height: widget.toolbar ? 38 : null,
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: widget.toolbar ? 0 : 10,
        ),
        decoration: BoxDecoration(
          color: widget.selectedSupplierId != null
              ? AppColors.action(context).withValues(alpha: 0.1)
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.selectedSupplierId != null
                ? AppColors.action(context)
                : AppColors.border(context),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_outline_rounded,
              size: 16,
              color: widget.selectedSupplierId != null
                  ? AppColors.actionBright(context)
                  : AppColors.mutedText(context),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                displayText,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: widget.selectedSupplierId != null
                      ? AppColors.actionBright(context)
                      : widget.toolbar
                      ? AppColors.secondaryText(context)
                      : AppTheme.grey700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 20,
              color: widget.selectedSupplierId != null
                  ? AppColors.actionBright(context)
                  : AppColors.mutedText(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveFiltersRow() {
    return AppHorizontalChipStrip(
      child: Row(
        children: [
          Text(
            '${_localizations.activeLabel}: ',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
              fontSize: 11,
              color: AppColors.mutedText(context),
            ),
          ),
          if (widget.selectedDateFilter == PurchaseDateFilter.today)
            _buildActiveFilterTag(
              label: widget.todayLabel,
              onRemove: () =>
                  widget.onDateFilterChanged(PurchaseDateFilter.all),
            ),
          if (widget.selectedDateFilter == PurchaseDateFilter.thisMonth)
            _buildActiveFilterTag(
              label: widget.thisMonthLabel,
              onRemove: () =>
                  widget.onDateFilterChanged(PurchaseDateFilter.all),
            ),
          if (widget.selectedDateFilter == PurchaseDateFilter.thisYear)
            _buildActiveFilterTag(
              label: widget.thisYearLabel,
              onRemove: () =>
                  widget.onDateFilterChanged(PurchaseDateFilter.all),
            ),
          if (widget.selectedDateFilter == PurchaseDateFilter.custom)
            _buildActiveFilterTag(
              label: _formatCustomDateLabel(),
              onRemove: () {
                widget.onCustomDateRangeSelected?.call(null, null);
                widget.onDateFilterChanged(PurchaseDateFilter.all);
              },
            ),
          if (widget.selectedSupplierId != null) ...[
            if (widget.selectedDateFilter != PurchaseDateFilter.all)
              const SizedBox(width: 6),
            _buildActiveFilterTag(
              label: _getSupplierName(widget.selectedSupplierId!),
              onRemove: () => widget.onSupplierChanged(null),
            ),
          ],
        ],
      ),
    );
  }

  String _getSupplierName(String supplierId) {
    try {
      final supplier = widget.suppliers.firstWhere(
        (s) => s['id'] == supplierId,
      );
      return supplier['fullName'] ?? supplier['firstName'] ?? 'Supplier';
    } catch (_) {
      return _localizations.unknownText;
    }
  }

  Widget _buildActiveFilterTag({
    required String label,
    required VoidCallback onRemove,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.accentSoft(context, 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
              fontSize: 11,
              color: AppColors.accent(context),
            ),
          ),
          SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(
              Icons.close_rounded,
              size: 14,
              color: AppColors.accentSoft(context, 0.7),
            ),
          ),
        ],
      ),
    );
  }

  String _formatCustomDateLabel() {
    if (widget.customStartDate == null) return widget.customLabel;
    final dateFormat = DateFormat('dd MMM');
    final start = dateFormat.format(widget.customStartDate!);
    if (widget.customEndDate == null ||
        widget.customStartDate == widget.customEndDate) {
      return start;
    }
    final end = dateFormat.format(widget.customEndDate!);
    return '$start - $end';
  }

  Future<void> _showCustomDatePicker(BuildContext context) async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: widget.customStartDate ?? now.subtract(const Duration(days: 7)),
      end: widget.customEndDate ?? now,
    );

    final picked = await showAppRangeCalendar(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: initialRange,
    );

    if (picked != null) {
      widget.onCustomDateRangeSelected?.call(picked.start, picked.end);
      widget.onDateFilterChanged(PurchaseDateFilter.custom);
    }
  }

  void _showSupplierPicker(BuildContext context) {
    _supplierSearchController.clear();

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, controller) => StatefulBuilder(
          builder: (context, setSheetState) {
            final query = _supplierSearchController.text.toLowerCase();
            final filteredSuppliers = query.isEmpty
                ? widget.suppliers
                : widget.suppliers.where((s) {
                    final name = (s['fullName'] ?? s['firstName'] ?? '')
                        .toLowerCase();
                    return name.contains(query);
                  }).toList();

            return Column(
              children: [
                const GlassSheetHandle(),

                // Header
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _localizations.selectSupplier,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: AppColors.accent(context),
                        ),
                      ),
                      if (widget.selectedSupplierId != null)
                        TextButton(
                          onPressed: () {
                            widget.onSupplierChanged(null);
                            Navigator.pop(context);
                          },
                          child: Text(
                            _localizations.clearText,
                            style: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: AppTheme.red,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Search field
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _supplierSearchController,
                    onChanged: (_) => setSheetState(() {}),
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: AppColors.fieldText(context),
                    ),
                    decoration: InputDecoration(
                      hintText: _localizations.searchSupplier,
                      hintStyle: TextStyle(color: AppColors.fieldHint(context)),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppColors.secondaryText(context),
                      ),
                      filled: true,
                      fillColor: AppColors.chipFill(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Supplier list
                Expanded(
                  child: filteredSuppliers.isEmpty
                      ? ListView(
                          controller: controller,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_off_rounded,
                                    size: 48,
                                    color: AppTheme.grey400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _localizations.noSuppliersFound,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                      color: AppColors.mutedText(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          controller: controller,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: filteredSuppliers.length,
                          itemBuilder: (context, index) {
                            final supplier = filteredSuppliers[index];
                            final isSelected =
                                supplier['id'] == widget.selectedSupplierId;
                            final name =
                                supplier['fullName'] ??
                                '${supplier['firstName'] ?? ''} ${supplier['lastName'] ?? ''}'
                                    .trim();

                            return GestureDetector(
                              onTap: () {
                                widget.onSupplierChanged(supplier['id']);
                                Navigator.pop(context);
                              },
                              child: Container(
                                margin: EdgeInsets.only(bottom: 8),
                                padding: EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.action(
                                          context,
                                        ).withValues(alpha: 0.1)
                                      : AppColors.scaffold(context),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.action(context)
                                        : AppColors.border(context),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.action(context)
                                            : AppColors.border(context),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.person_rounded,
                                        color: isSelected
                                            ? AppTheme.white
                                            : AppColors.mutedText(context),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name.isNotEmpty
                                                ? name
                                                : _localizations
                                                      .unknownSupplier,
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w600,
                                              fontSize: 14,
                                              color: isSelected
                                                  ? AppColors.actionBright(context)
                                                  : AppColors.primaryText(context),
                                            ),
                                          ),
                                          if (supplier['contact'] != null) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              supplier['contact'],
                                              style: AppTextStyle(
                                                fontFamily: 'Poppins',
                                                fontWeight: FontWeight.w400,
                                                fontSize: 12,
                                                color: AppColors.mutedText(context),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.accent(context),
                                        size: 22,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
