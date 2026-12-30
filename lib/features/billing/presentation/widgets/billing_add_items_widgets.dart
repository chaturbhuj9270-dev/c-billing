import 'package:c_billing/core/services/unit_catalog_service.dart'
    show ProductUomConversion;
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/inventory_batch_sort.dart';
import '../../../../core/services/pack_unit_conversion.dart';
import '../../../../core/ui/glassy_toast.dart';
import '../../../../core/utils/product_id_matching.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/qty.dart';
import '../../domain/entities/bill_item.dart';
import '../../domain/utils/billing_product_ranking.dart';
import '../../domain/utils/pharmacy_stock_policy.dart';
import '../../domain/utils/medical_storage_location.dart';
import '../../../inventory_management/domain/entities/product.dart';
import '../../../inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'billing_line_item_widgets.dart' show billQtyWithinShownLimit;
import 'package:c_billing/core/ui/app_motion.dart';

// Bottom sheet widget for adding multiple items to the bill Step 1: Shows products grouped by name with total stock Step 2: When tapping a product, shows batch selection for speci...
class AddItemsBottomSheet extends StatefulWidget {
  final List<Product> products;
  final List<Product>
  allProducts; // All products including zero-stock (for code lookup)
  final List<BillItem> billItems;
  final List<PurchaseBatchEntity> availableBatches;
  final Function(
    String productId,
    String productName,
    String companyName,
    int? batchLocalId,
    double sellingPrice,
    double purchasePrice,
    double quantity, // Changed to double to support decimal quantities
    double maxStock,
    double cgstPercent,
    double sgstPercent,
    String? hsnCode,
    String? unit, // Base unit (kg, ltr, pcs)
    String? sellUnit, // Unit used for sale (kg, gm, ltr, ml, pcs, Strip)
    int unitsPerPack,
  )
  onBatchItemAdded;
  final Function(String uniqueKey) onItemRemoved;
  final void Function(String message, {bool isError, GlassyToastKind? kind}) showSnackbar;
  final AppLocalizations localizations;
  /// When true, expired batches are hidden from sale and composition matches search.
  final bool isPharmacy;
  /// Bills per product name, for best sellers first. Empty keeps A–Z.
  final Map<String, int> billCounts;

  /// Text already typed on the billing page.
  final String initialSearch;

  /// Billing only: quotations have no place for a second sale unit yet.
  final bool offerLinkedUnits;

  const AddItemsBottomSheet({
    super.key,
    required this.products,
    required this.allProducts,
    required this.billItems,
    required this.availableBatches,
    required this.onBatchItemAdded,
    required this.onItemRemoved,
    required this.showSnackbar,
    required this.localizations,
    this.isPharmacy = false,
    this.billCounts = const {},
    this.initialSearch = '',
    this.offerLinkedUnits = false,
  });

  @override
  State<AddItemsBottomSheet> createState() => AddItemsBottomSheetState();
}

class AddItemsBottomSheetState extends State<AddItemsBottomSheet> {
  late List<GroupedBillingProduct> _allGroupedProducts;
  late List<GroupedBillingProduct> _filteredGroups;
  late Set<String> _topNames;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _buildGroupedProducts();
    if (widget.initialSearch.isNotEmpty) {
      _searchController.text = widget.initialSearch;
      _filterProducts(widget.initialSearch);
    }
  }

  // Build grouped products: group by product name (lowercase), aggregate all batches
  void _buildGroupedProducts() {
    final Map<String, GroupedBillingProduct> groups = {};
    final productIdsWithBatches = <String>{};

    // Group batches by product name (normalized)
    for (final batch in widget.availableBatches) {
      if (batch.quantityRemaining <= 0) continue;
      // Pharmacy shops never offer expired lots for sale.
      if (widget.isPharmacy &&
          PharmacyStockPolicy.isExpired(batch.expiryDate)) {
        continue;
      }
      productIdsWithBatches.add(batch.productId);

      final normalizedName = batch.productName.trim().toLowerCase();
      if (groups.containsKey(normalizedName)) {
        groups[normalizedName]!.batches.add(batch);
      } else {
        // Match local_<id> ↔ server id so GST/HSN/pack resolve for unsynced rows.
        final product = widget.allProducts.cast<Product?>().firstWhere(
          (p) => productIdsMatch(p!.id, batch.productId),
          orElse: () => null,
        );
        groups[normalizedName] = GroupedBillingProduct(
          productName: batch.productName.trim(),
          indexNo: product?.indexNo ?? 0,
          category: product?.category ?? batch.category,
          batches: [batch],
          preferFefo: widget.isPharmacy,
          storageLocation: product?.storageLocation,
          cgstPercent: product?.cgstPercent ?? 0.0,
          sgstPercent: product?.sgstPercent ?? 0.0,
          hsnCode: product?.hsnCode,
          unit: batch.unit.isNotEmpty ? batch.unit : product?.unit,
          packUnit: product?.packUnit,
          unitsPerPack: product?.unitsPerPack ?? 1,
          packSalesPrice: product?.packSalesPrice,
          baseSalesPrice: product?.salesPrice,
          sourceProduct: product,
          innerUnit: product?.innerUnit,
          innerUnitsPerPack: product?.innerUnitsPerPack,
          baseQtyPerInner: product?.baseQtyPerInner,
        );
      }
    }

    // Add products that have no batch entries (fallback to product-level data)
    for (final product in widget.products) {
      final hasBatch = productIdsWithBatches.any(
        (batchPid) => productIdsMatch(batchPid, product.id),
      );
      if (!hasBatch && product.currentStock > 0) {
        final normalizedName = product.name.trim().toLowerCase();
        if (!groups.containsKey(normalizedName)) {
          groups[normalizedName] = GroupedBillingProduct(
            productName: product.name.trim(),
            indexNo: product.indexNo,
            category: product.category,
            batches: [],
            preferFefo: widget.isPharmacy,
            storageLocation: product.storageLocation,
            fallbackProduct: product,
            sourceProduct: product,
            cgstPercent: product.cgstPercent,
            sgstPercent: product.sgstPercent,
            hsnCode: product.hsnCode,
            unit: product.unit,
            packUnit: product.packUnit,
            unitsPerPack: product.unitsPerPack,
            packSalesPrice: product.packSalesPrice,
            baseSalesPrice: product.salesPrice,
            innerUnit: product.innerUnit,
            innerUnitsPerPack: product.innerUnitsPerPack,
            baseQtyPerInner: product.baseQtyPerInner,
          );
        }
      }
    }

    final items = BillingProductRanking.bestSellersFirst(
      groups.values,
      nameOf: (g) => g.productName,
      billCounts: widget.billCounts,
    );
    _topNames = BillingProductRanking.topNames(
      items.map((g) => g.productName),
      widget.billCounts,
    );

    _allGroupedProducts = items;
    _filteredGroups = items;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterProducts(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredGroups = _allGroupedProducts;
      } else {
        final lowerQuery = query.toLowerCase();
        final indexNo = int.tryParse(query);
        _filteredGroups = _allGroupedProducts
            .where(
              (item) =>
                  item.productName.toLowerCase().contains(lowerQuery) ||
                  item.category.toLowerCase().contains(lowerQuery) ||
                  item.allCompanyNames.any(
                    (c) => c.toLowerCase().contains(lowerQuery),
                  ) ||
                  (indexNo != null && item.indexNo == indexNo) ||
                  (item.storageLocation
                          ?.toLowerCase()
                          .contains(lowerQuery) ??
                      false) ||
                  PharmacyStockPolicy.compositionMatches(
                    item.sourceProduct?.composition,
                    query,
                  ),
            )
            .toList();
        if (widget.billCounts.isNotEmpty) {
          _filteredGroups = BillingProductRanking.searchResults(
            _filteredGroups,
            query: query,
            nameOf: (g) => g.productName,
            codeOf: (g) => g.indexNo,
            billCounts: widget.billCounts,
          );
        }
      }
    });
  }

  /// Small label on the best sellers, so their place in the list is clear.
  Widget _topLabel(BuildContext context) {
    final color = AppColors.actionBright(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.trending_up_rounded, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            widget.localizations.topProductLabel,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Count total items added to bill
  int get _totalItems {
    double count = 0;
    for (final item in widget.billItems) {
      count += item.quantity;
    }
    return count.round();
  }

  // Check if any batch from this product group is already in the bill
  double _getGroupQuantityInBill(GroupedBillingProduct group) {
    double total = 0;
    for (final billItem in widget.billItems) {
      // Check if bill item belongs to this product group
      for (final batch in group.batches) {
        final uniqueKey = '${batch.productId}_batch_${batch.id}';
        if (billItem.productId == uniqueKey) {
          total += billItem.quantity;
        }
      }
      // Also check fallback product
      if (group.fallbackProduct != null &&
          billItem.productId == group.fallbackProduct!.id) {
        total += billItem.quantity;
      }
    }
    return total;
  }

  // Show dialog to adjust quantity or remove a product Supports unit selection for kg/ltr products (can sell in gm/ml)
  void _showProductQuantityDialog({
    required String productId,
    required String productName,
    required String companyName,
    required int? batchLocalId,
    required double sellingPrice,
    required double purchasePrice,
    required double currentQty,
    required double maxStock,
    required double cgstPercent,
    required double sgstPercent,
    required String? hsnCode,
    String? unit,
    String? currentSellUnit,
    String? packUnit,
    int unitsPerPack = 1,
    double? packSalesPrice,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    List<UnitLevel> midUnitLevels = const [],
    ProductUomConversion? linkedUnit,
  }) {
    if (linkedUnit != null) {
      // Shown like a middle unit; only its price rule differs.
      innerUnit = linkedUnit.unit;
      innerUnitsPerPack = 1;
      baseQtyPerInner = linkedUnit.factorToStock;
    }
    // Pack values for whichever unit is being shown (master, level or stock).
    SalePack packFor(String? sellUnit) => UnitChain.salePack(
          sellUnit: sellUnit,
          mids: midUnitLevels,
          packUnit: packUnit,
          unitsPerPack: unitsPerPack,
          packSalesPrice: packSalesPrice,
        );
    // Determine if this product supports sub-unit / pack selling
    final lowerUnit = unit?.toLowerCase();
    final supportsSubUnit = lowerUnit == 'kg' || lowerUnit == 'ltr';
    final subUnit = lowerUnit == 'kg'
        ? 'gm'
        : (lowerUnit == 'ltr' ? 'ml' : null);
    final supportsPack = PackUnitConversion.hasPack(
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
    );
    final supportsInner = PackUnitConversion.hasNestedPack(
      innerUnit: innerUnit,
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
    );

    // Initialize sell unit (default to base unit)
    String selectedSellUnit = currentSellUnit ?? unit ?? 'pcs';

    // Convert current quantity to display value based on sell unit.
    // New lines start at 1 so the user can type over quickly (7 tablets, 7.250 gm).
    double displayQty = currentQty > 0
        ? PackUnitConversion.baseToDisplayQty(
            baseQty: currentQty,
            sellUnit: selectedSellUnit,
            baseUnit: unit,
            packUnit: packFor(selectedSellUnit).packUnit,
            unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
            innerUnit: innerUnit,
            baseQtyPerInner: baseQtyPerInner,
          )
        : 1.0;

    final qtyController = TextEditingController(
      text: Qty.formatDisplay(displayQty),
    );
    String? errorText;

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          // Get max stock in current display unit
          double getMaxStockInDisplayUnit() {
            return PackUnitConversion.maxStockInDisplayUnit(
              baseStock: maxStock,
              sellUnit: selectedSellUnit,
              baseUnit: unit,
              packUnit: packFor(selectedSellUnit).packUnit,
              unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
              innerUnit: innerUnit,
              baseQtyPerInner: baseQtyPerInner,
            );
          }

          // Validate quantity based on selected unit
          void validateQty() {
            final maxInDisplayUnit = getMaxStockInDisplayUnit();
            final qty = billQtyWithinShownLimit(
              Qty.parseOrZero(qtyController.text),
              maxInDisplayUnit,
              linked: linkedUnit != null,
            );
            setDialogState(() {
              if (qty <= 0) {
                errorText = widget.localizations.pleaseEnterValidNumber;
              } else if (qty > maxInDisplayUnit) {
                errorText =
                    '${widget.localizations.maxStock}: ${Qty.formatDisplay(maxInDisplayUnit)} $selectedSellUnit';
              } else {
                errorText = null;
              }
            });
          }

          // Convert display quantity to base unit quantity
          double getBaseUnitQuantity() {
            final displayQty = billQtyWithinShownLimit(
              Qty.parseOrZero(qtyController.text),
              getMaxStockInDisplayUnit(),
              linked: linkedUnit != null,
            );
            return PackUnitConversion.displayToBaseQty(
              displayQty: displayQty,
              sellUnit: selectedSellUnit,
              baseUnit: unit,
              packUnit: packFor(selectedSellUnit).packUnit,
              unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
              innerUnit: innerUnit,
              baseQtyPerInner: baseQtyPerInner,
            );
          }

          // Handle unit toggle
          void toggleUnit(String newUnit) {
            final currentDisplayQty = Qty.parseOrZero(qtyController.text);
            if (selectedSellUnit == newUnit) return; // No change

            final baseQty = PackUnitConversion.displayToBaseQty(
              displayQty: currentDisplayQty,
              sellUnit: selectedSellUnit,
              baseUnit: unit,
              packUnit: packFor(selectedSellUnit).packUnit,
              unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
              innerUnit: innerUnit,
              baseQtyPerInner: baseQtyPerInner,
            );
            final newDisplayQty = PackUnitConversion.baseToDisplayQty(
              baseQty: baseQty,
              sellUnit: newUnit,
              baseUnit: unit,
              packUnit: packFor(newUnit).packUnit,
              unitsPerPack: packFor(newUnit).unitsPerPack,
              innerUnit: innerUnit,
              baseQtyPerInner: baseQtyPerInner,
            );

            setDialogState(() {
              selectedSellUnit = newUnit;
              qtyController.text = Qty.formatDisplay(newDisplayQty);
            });
            validateQty();
          }

          final sellingAsPack = PackUnitConversion.isSellingAsPack(
            sellUnit: selectedSellUnit,
            baseUnit: unit,
            packUnit: packFor(selectedSellUnit).packUnit,
            unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
          );
          final sellingAsInner = PackUnitConversion.isSellingAsInner(
            sellUnit: selectedSellUnit,
            baseUnit: unit,
            innerUnit: innerUnit,
            baseQtyPerInner: baseQtyPerInner,
          );
          final sellingLinked = linkedUnit != null && sellingAsInner;
          final displayPrice = sellingLinked
              ? linkedUnit.salePriceFrom(sellingPrice)
              : sellingAsInner && !sellingAsPack
              ? PackUnitConversion.displayInnerSellPrice(
                  baseSalesPrice: sellingPrice,
                  baseQtyPerInner: baseQtyPerInner ?? 1,
                )
              : PackUnitConversion.displaySellPrice(
                  baseSalesPrice: sellingPrice,
                  packSalesPrice: packFor(selectedSellUnit).packSalesPrice,
                  sellingAsPack: sellingAsPack,
                  unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
                );
          final lineSellPrice = sellingLinked
              ? displayPrice / linkedUnit.factorToStock
              : PackUnitConversion.sellPricePerBaseUnit(
                  baseSalesPrice: sellingPrice,
                  packSalesPrice: packFor(selectedSellUnit).packSalesPrice,
                  sellingAsPack: sellingAsPack,
                  unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
                );

          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.edit,
                    color: AppColors.accent(context),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        productName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (companyName.isNotEmpty)
                        Text(
                          companyName,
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
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Price info
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.scaffold(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Price: ${MoneyFormat.rupee(displayPrice)}/$selectedSellUnit',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent(context),
                        ),
                      ),
                      Text(
                        '${widget.localizations.stock}: $maxStock ${unit ?? ''}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                // Unit toggle for pack / kg-ltr products
                if (supportsPack ||
                    supportsInner ||
                    (supportsSubUnit && subUnit != null)) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.chipFill(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => toggleUnit(unit ?? 'pcs'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: selectedSellUnit == unit
                                    ? AppColors.action(context)
                                    : AppTheme.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text(
                                  (unit ?? 'PCS').toUpperCase(),
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w600,
                                    color: selectedSellUnit == unit
                                        ? AppTheme.white
                                        : AppColors.mutedText(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        for (final level in midUnitLevels.reversed)
                          if (!supportsInner ||
                              level.unit.toLowerCase() !=
                                  innerUnit?.trim().toLowerCase())
                            Expanded(
                              child: _levelToggle(
                                context,
                                label: level.unit,
                                selected: selectedSellUnit == level.unit,
                                onTap: () => toggleUnit(level.unit),
                              ),
                            ),
                        if (supportsInner &&
                            innerUnit != null &&
                            innerUnit.trim().isNotEmpty)
                          Expanded(
                            child: GestureDetector(
                              onTap: () => toggleUnit(innerUnit!),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedSellUnit == innerUnit
                                      ? AppColors.action(context)
                                      : AppTheme.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    innerUnit.toUpperCase(),
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      color: selectedSellUnit == innerUnit
                                          ? AppTheme.white
                                          : AppColors.mutedText(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (supportsPack && packUnit != null)
                          Expanded(
                            child: GestureDetector(
                              onTap: () => toggleUnit(packUnit),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedSellUnit == packUnit
                                      ? AppColors.action(context)
                                      : AppTheme.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    packUnit.toUpperCase(),
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      color: selectedSellUnit == packUnit
                                          ? AppTheme.white
                                          : AppColors.mutedText(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (supportsSubUnit && subUnit != null)
                          Expanded(
                            child: GestureDetector(
                              onTap: () => toggleUnit(subUnit),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selectedSellUnit == subUnit
                                      ? AppColors.action(context)
                                      : AppTheme.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    subUnit.toUpperCase(),
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w600,
                                      color: selectedSellUnit == subUnit
                                          ? AppTheme.white
                                          : AppColors.mutedText(context),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Quantity input with +/- buttons — type any custom qty (7, 7.250)
                Row(
                  children: [
                    // Minus button
                    IconButton(
                      onPressed: () {
                        final current = Qty.parseOrZero(qtyController.text);
                        final step =
                            (selectedSellUnit == subUnit)
                            ? 1.0
                            : 1.0;
                        if (current > 0) {
                          final newVal = (current - step).clamp(
                            0.0,
                            getMaxStockInDisplayUnit(),
                          );
                          qtyController.text = Qty.formatDisplay(newVal);
                          validateQty();
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.error.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.remove,
                          color: AppTheme.error,
                          size: 20,
                        ),
                      ),
                    ),
                    // Quantity field
                    Expanded(
                      child: TextField(
                        controller: qtyController,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.center,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,3}'),
                          ),
                        ],
                        onTap: () {
                          qtyController.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: qtyController.text.length,
                          );
                        },
                        onChanged: (_) => validateQty(),
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          suffixText: selectedSellUnit,
                          errorText: errorText,
                          errorStyle: TextStyle(fontSize: 11),
                          hintText: 'e.g. 7 or 7.250',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: AppColors.accent(context),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Plus button
                    IconButton(
                      onPressed: () {
                        final current = Qty.parseOrZero(qtyController.text);
                        final maxInDisplayUnit = getMaxStockInDisplayUnit();
                        final step = 1.0;
                        if (current < maxInDisplayUnit) {
                          final newVal = (current + step).clamp(
                            0.0,
                            maxInDisplayUnit,
                          );
                          qtyController.text = Qty.formatDisplay(newVal);
                          validateQty();
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.action(context).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.add,
                          color: AppColors.actionBright(context),
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Live line total as qty is typed
                Builder(
                  builder: (_) {
                    final typed = Qty.parseOrZero(qtyController.text);
                    final base = PackUnitConversion.displayToBaseQty(
                      displayQty: typed,
                      sellUnit: selectedSellUnit,
                      baseUnit: unit,
                      packUnit: packFor(selectedSellUnit).packUnit,
                      unitsPerPack: packFor(selectedSellUnit).unitsPerPack,
                      innerUnit: innerUnit,
                      baseQtyPerInner: baseQtyPerInner,
                    );
                    final lineTotal = lineSellPrice * base;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.action(context).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Line total',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                          Text(
                            MoneyFormat.rupee(lineTotal),
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.actionBright(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
            actions: [
              // Remove button
              TextButton.icon(
                onPressed: () {
                  final uniqueKey = batchLocalId != null
                      ? '${productId}_batch_$batchLocalId'
                      : productId;
                  widget.onItemRemoved(uniqueKey);
                  setState(() {});
                  Navigator.pop(ctx);
                  widget.showSnackbar(
                    '$productName ${widget.localizations.delete}d',
                    isError: false,
                  );
                },
                icon: Icon(
                  Icons.delete_outline,
                  color: AppTheme.red700,
                  size: 20,
                ),
                label: Text(
                  widget.localizations.delete,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppTheme.red700,
                  ),
                ),
              ),
              const Spacer(),
              // Cancel button
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  widget.localizations.cancel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
              // Add / Update — qty typed in the box drives price + bill line
              ElevatedButton(
                onPressed: errorText == null
                    ? () {
                        final baseQty = getBaseUnitQuantity();
                        if (baseQty <= 0.0005) {
                          // Remove item (very small or zero quantity)
                          final uniqueKey = batchLocalId != null
                              ? '${productId}_batch_$batchLocalId'
                              : productId;
                          widget.onItemRemoved(uniqueKey);
                          setState(() {});
                          Navigator.pop(ctx);
                          widget.showSnackbar(
                            '$productName ${widget.localizations.delete}d',
                            isError: false,
                          );
                        } else {
                          // Bill line stores per-base sell price (pack ÷ N when selling pack).
                          widget.onBatchItemAdded(
                            productId,
                            productName,
                            companyName,
                            batchLocalId,
                            lineSellPrice,
                            purchasePrice,
                            baseQty,
                            maxStock,
                            cgstPercent,
                            sgstPercent,
                            hsnCode,
                            unit,
                            selectedSellUnit,
                            packFor(selectedSellUnit).unitsPerPack,
                          );
                          setState(() {});
                          Navigator.pop(ctx);
                          widget.showSnackbar(
                            currentQty > 0
                                ? '$productName ${widget.localizations.update}d'
                                : '${widget.localizations.added}: $productName',
                            isError: false,
                          );
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  currentQty > 0
                      ? widget.localizations.update
                      : widget.localizations.addToBill,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _levelToggle(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        decoration: BoxDecoration(
          color: selected ? AppColors.action(context) : AppTheme.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label.toUpperCase(),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppTheme.white
                    : AppColors.mutedText(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showBatchSelection(GroupedBillingProduct group) {
    // Fallback product with no batches - toggle add/remove
    if (group.batches.isEmpty && group.fallbackProduct != null) {
      final product = group.fallbackProduct!;
      final existingItem = widget.billItems.cast<BillItem?>().firstWhere(
        (item) => item!.productId == product.id,
        orElse: () => null,
      );
      final existingQty = existingItem?.quantity ?? 0.0;
      final existingSellUnit = existingItem?.sellUnit;

      // If already in bill, show quantity adjustment dialog
      final billName = product.displayName;
      if (existingQty > 0) {
        _showProductQuantityDialog(
          productId: product.id,
          productName: billName,
          companyName: product.companyName,
          batchLocalId: null,
          sellingPrice: product.salesPrice,
          purchasePrice: product.purchasePrice,
          currentQty: existingQty,
          maxStock: product.currentStock,
          cgstPercent: group.cgstPercent,
          sgstPercent: group.sgstPercent,
          hsnCode: group.hsnCode,
          unit: group.unit,
          currentSellUnit: existingSellUnit,
          packUnit: group.packUnit,
          unitsPerPack: group.unitsPerPack,
          packSalesPrice: group.packSalesPrice ?? product.packSalesPrice,
          innerUnit: group.innerUnit ?? product.innerUnit,
          innerUnitsPerPack: group.innerUnitsPerPack ?? product.innerUnitsPerPack,
          baseQtyPerInner: group.baseQtyPerInner ?? product.baseQtyPerInner,
          midUnitLevels: product.midUnitLevels,
          linkedUnit: widget.offerLinkedUnits
              ? product.linkedSaleUnits.firstOrNull
              : null,
        );
        return;
      }

      // Always open qty dialog so custom amounts (7 tablets, 7.250 gm) can be typed.
      if (product.currentStock > 0) {
        _showProductQuantityDialog(
          productId: product.id,
          productName: billName,
          companyName: product.companyName,
          batchLocalId: null,
          sellingPrice: product.salesPrice,
          purchasePrice: product.purchasePrice,
          currentQty: 0,
          maxStock: product.currentStock,
          cgstPercent: group.cgstPercent,
          sgstPercent: group.sgstPercent,
          hsnCode: group.hsnCode,
          unit: group.unit,
          currentSellUnit: null,
          packUnit: group.packUnit,
          unitsPerPack: group.unitsPerPack,
          packSalesPrice: group.packSalesPrice ?? product.packSalesPrice,
          innerUnit: group.innerUnit ?? product.innerUnit,
          innerUnitsPerPack: group.innerUnitsPerPack ?? product.innerUnitsPerPack,
          baseQtyPerInner: group.baseQtyPerInner ?? product.baseQtyPerInner,
          midUnitLevels: product.midUnitLevels,
          linkedUnit: widget.offerLinkedUnits
              ? product.linkedSaleUnits.firstOrNull
              : null,
        );
      } else {
        widget.showSnackbar(
          '${widget.localizations.maxStock}: ${product.currentStock}',
          kind: GlassyToastKind.warning,
        );
      }
      return;
    }

    if (group.batches.isEmpty) {
      widget.showSnackbar(
        widget.localizations.noProductsFound,
        kind: GlassyToastKind.warning,
      );
      return;
    }

    // Same batch picker as product-code add — shows medical compartment when set.
    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => BatchSelectionSheet(
        productName: group.productName,
        productCode: group.indexNo,
        batches: group.batches,
        localizations: widget.localizations,
        existingBillItems: widget.billItems,
        cgstPercent: group.cgstPercent,
        sgstPercent: group.sgstPercent,
        hsnCode: group.hsnCode,
        unit: group.unit,
        packUnit: group.packUnit,
        unitsPerPack: group.unitsPerPack,
        packSalesPrice: group.packSalesPrice,
        baseSalesPrice: group.baseSalesPrice,
        midUnitLevels: group.sourceProduct?.midUnitLevels ?? const [],
        linkedUnits: widget.offerLinkedUnits
            ? group.sourceProduct?.linkedSaleUnits ?? const []
            : const [],
        defaultSalesUnit: group.sourceProduct?.defaultSalesUnit,
        storageLocation: MedicalStorageLocation.forBatchSheet(
          isPharmacy: widget.isPharmacy,
          storageLocation: group.storageLocation,
        ),
        onBatchSelected: (batch, quantity, sellUnit) {
          final pack = UnitChain.salePack(
            sellUnit: sellUnit,
            mids: group.sourceProduct?.midUnitLevels ?? const [],
            packUnit: group.packUnit,
            unitsPerPack: group.unitsPerPack,
            packSalesPrice: group.packSalesPrice,
          );
          final sellingAsPack = PackUnitConversion.isSellingAsPack(
            sellUnit: sellUnit,
            baseUnit: group.unit,
            packUnit: pack.packUnit,
            unitsPerPack: pack.unitsPerPack,
          );
          final baseList =
              (group.baseSalesPrice != null && group.baseSalesPrice! > 0)
                  ? group.baseSalesPrice!
                  : batch.sellingPrice;
          final linked = widget.offerLinkedUnits
              ? group.sourceProduct?.linkedUnitFor(sellUnit)
              : null;
          final lineSellPrice = linked != null
              ? linked.salePriceFrom(baseList) / linked.factorToStock
              : PackUnitConversion.sellPricePerBaseUnit(
                  baseSalesPrice: baseList,
                  packSalesPrice: pack.packSalesPrice,
                  sellingAsPack: sellingAsPack,
                  unitsPerPack: pack.unitsPerPack,
                );
          final billName = Product.formatBillName(
            batch.productName,
            size: group.fallbackProduct?.size,
            color: group.fallbackProduct?.color,
            batchNumber: batch.batchNumber,
          );
          widget.onBatchItemAdded(
            batch.productId,
            billName,
            batch.companyName,
            batch.id,
            lineSellPrice,
            batch.purchasePrice,
            quantity,
            batch.quantityRemaining,
            group.cgstPercent,
            group.sgstPercent,
            group.hsnCode,
            group.unit,
            sellUnit,
            pack.unitsPerPack,
          );
          Navigator.pop(ctx);
        },
        onItemRemoved: (uniqueKey) {
          widget.onItemRemoved(uniqueKey);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final side = DesktopCanvas.isDesktopPlatform;
    // Same forest-green chrome as Add New Product (AppFormSheetHeader).
    return GlassDraggableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
        children: [
          AppFormSheetHeader(
            icon: Icons.add_shopping_cart_rounded,
            title: widget.localizations.addItems,
            subtitle: widget.localizations.tapToAddItems,
            trailing: _totalItems > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_totalItems ${widget.localizations.items.toLowerCase()}',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppTheme.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                : null,
          ),
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: _filterProducts,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.primaryText(context),
              ),
              decoration: InputDecoration(
                hintText: widget.localizations.searchProducts,
                hintStyle: TextStyle(color: AppColors.mutedText(context)),
                prefixIcon: Icon(
                  Icons.search,
                  color: AppColors.mutedText(context),
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _filterProducts('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.scaffold(context),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Grouped products list (Step 1)
          Expanded(
              child: _filteredGroups.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: AppTheme.grey400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.localizations.noProductsFound,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: controller,
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _filteredGroups.length,
                      itemBuilder: (context, index) {
                        final group = _filteredGroups[index];
                        final qtyInBill = _getGroupQuantityInBill(group);
                        final isAdded = qtyInBill > 0;
                        final hasMultipleBatches = group.batches.length > 1;

                        return Container(
                          margin: EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.inputFill(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isAdded
                                  ? AppColors.action(context)
                                  : AppColors.border(context),
                              width: isAdded ? 1.5 : 1,
                            ),
                          ),
                          child: Material(
                            color: AppTheme.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _showBatchSelection(group),
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    // Product index number badge
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.isDark(context)
                                            ? AppTheme.headerDarkStart
                                            : AppColors.action(context).withValues(
                                                alpha: 0.16,
                                              ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Center(
                                        child: Text(
                                          group.indexNo > 0
                                              ? '${group.indexNo}'
                                              : '#',
                                          style: AppTextStyle(
                                            color: AppColors.actionBright(context),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            fontFamily: 'Poppins',
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Product details
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  group.productName,
                                                  style: AppTextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 14,
                                                    color:
                                                        AppColors.primaryText(
                                                          context,
                                                        ),
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (_topNames.contains(
                                                BillingProductRanking.keyOf(
                                                  group.productName,
                                                ),
                                              )) ...[
                                                const SizedBox(width: 6),
                                                _topLabel(context),
                                              ],
                                            ],
                                          ),
                                          if (MedicalStorageLocation.showInBilling(
                                            isPharmacy: widget.isPharmacy,
                                            storageLocation:
                                                group.storageLocation,
                                          )) ...[
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.place_outlined,
                                                  size: 13,
                                                  color: AppColors.accent(
                                                    context,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    '${widget.localizations.medicineLocationLabel}: ${group.storageLocation!.trim()}',
                                                    style: AppTextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.accent(
                                                        context,
                                                      ),
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 3),
                                          // Company names (show unique companies)
                                          if (group
                                              .allCompanyNames
                                              .isNotEmpty) ...[
                                            Text(
                                              group.allCompanyNames.join(', '),
                                              style: AppTextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 11,
                                                color: AppColors.mutedText(
                                                  context,
                                                ),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            SizedBox(height: 3),
                                          ],
                                          Row(
                                            children: [
                                              // Price range
                                              Text(
                                                group.priceRangeDisplay,
                                                style: AppTextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                  color: AppColors.actionBright(context),
                                                ),
                                              ),
                                              // Variant count badge
                                              if (hasMultipleBatches) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.toneBlue
                                                        .withValues(alpha: 0.16),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '${group.batches.length} ${widget.localizations.variants}',
                                                    style: AppTextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: AppTheme.toneBlue,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(width: 6),
                                              // Total stock badge
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: group.totalStock > 10
                                                      ? AppColors.action(context).withValues(
                                                          alpha: 0.16,
                                                        )
                                                      : group.totalStock > 0
                                                      ? AppTheme.toneAmber
                                                            .withValues(
                                                              alpha: 0.16,
                                                            )
                                                      : AppTheme.error
                                                            .withValues(
                                                              alpha: 0.16,
                                                            ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '${group.totalStock} left',
                                                  style: AppTextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: group.totalStock > 10
                                                        ? AppColors.actionBright(context)
                                                        : group.totalStock > 0
                                                        ? AppTheme.toneAmber
                                                        : AppTheme.error,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    if (side)
                                      Container(
                                        width: 28,
                                        height: 28,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isAdded
                                              ? AppColors.accentSoft(context, 0.18)
                                              : AppTheme.transparent,
                                          shape: BoxShape.circle,
                                          border: isAdded
                                              ? null
                                              : Border.all(
                                                  color: AppColors.border(context),
                                                ),
                                        ),
                                        child: Icon(
                                          isAdded ? Icons.check : Icons.add,
                                          size: 16,
                                          color: isAdded
                                              ? AppColors.actionBright(context)
                                              : AppColors.secondaryText(context),
                                        ),
                                      )
                                    else if (isAdded)
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.action(context),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.check,
                                              color: AppTheme.white,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '$qtyInBill',
                                              style: const AppTextStyle(
                                                fontFamily: 'Poppins',
                                                color: AppTheme.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.action(context)
                                              .withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.add,
                                          color: AppColors.actionBright(context),
                                          size: 20,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          AppFormSheetFooter(
            cancelLabel: widget.localizations.cancel,
            onCancel: () => Navigator.pop(context),
            primaryLabel: _totalItems > 0
                ? 'Add $_totalItems'
                : widget.localizations.done,
            primaryIcon: Icons.check_rounded,
            onPrimary: () => Navigator.pop(context),
            leading: Text(
              '$_totalItems ${widget.localizations.items.toLowerCase()}',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.mutedText(context),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

// Represents a billable item in the Add Items sheet. Wraps product data with FIFO batch information. Groups products by name, aggregating all batches across companies/prices.
class GroupedBillingProduct {
  final String productName;
  final int indexNo;
  final String category;
  final List<PurchaseBatchEntity>
  batches; // All batches for this product name (FIFO / FEFO sorted)
  final Product? fallbackProduct; // For products without batch data
  /// Medical: product-level rack / compartment for quick find on billing.
  final String? storageLocation;
  /// When true, force earliest-expiry-first ordering (Medical shops).
  final bool preferFefo;
  final double cgstPercent;
  final double sgstPercent;
  final String? hsnCode;
  final String? unit; // Base unit (kg, ltr, pcs, Tablet, etc.)
  final String? packUnit; // Pack / strip / bag when bulk↔loose enabled
  final int unitsPerPack;
  final double? packSalesPrice;
  final double? baseSalesPrice;
  final String? innerUnit;
  final int? innerUnitsPerPack;
  final double? baseQtyPerInner;
  /// Catalog product behind this group (nested levels, default sale unit).
  final Product? sourceProduct;

  GroupedBillingProduct({
    required this.productName,
    required this.indexNo,
    required this.category,
    required this.batches,
    this.preferFefo = false,
    this.storageLocation,
    this.fallbackProduct,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.hsnCode,
    this.unit,
    this.packUnit,
    this.unitsPerPack = 1,
    this.packSalesPrice,
    this.baseSalesPrice,
    this.innerUnit,
    this.innerUnitsPerPack,
    this.baseQtyPerInner,
    this.sourceProduct,
  }) {
    // Medical shops: FEFO; otherwise purchase-settings FIFO/FEFO.
    batches.sort(
      (a, b) => InventoryBatchSort.compareEntities(
        a,
        b,
        useFefo: preferFefo ? true : null,
      ),
    );
  }

  // Check if this product supports sub-unit selling (kg -> gm, ltr -> ml)
  bool get supportsSubUnit =>
      unit?.toLowerCase() == 'kg' || unit?.toLowerCase() == 'ltr';

  // Get the sub-unit for this product (gm for kg, ml for ltr)
  String? get subUnit {
    final lowerUnit = unit?.toLowerCase();
    if (lowerUnit == 'kg') return 'gm';
    if (lowerUnit == 'ltr') return 'ml';
    return null;
  }

  bool get supportsPackSell => PackUnitConversion.hasPack(
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
      );

  // Total stock across all batches
  double get totalStock {
    if (batches.isNotEmpty) {
      return batches.fold<double>(0.0, (s, b) => s + b.quantityRemaining);
    }
    return fallbackProduct?.currentStock ?? 0;
  }

  // All unique company names across batches
  List<String> get allCompanyNames {
    final names = <String>{};
    for (final batch in batches) {
      if (batch.companyName.isNotEmpty) {
        names.add(batch.companyName);
      }
    }
    if (names.isEmpty &&
        fallbackProduct != null &&
        fallbackProduct!.companyName.isNotEmpty) {
      names.add(fallbackProduct!.companyName);
    }
    return names.toList();
  }

  // Price range display: single price or range (unit price; show pack if set)
  String get priceRangeDisplay {
    final unitPrice = baseSalesPrice ??
        fallbackProduct?.salesPrice ??
        (batches.isNotEmpty ? batches.first.sellingPrice : 0.0);
    if (packSalesPrice != null &&
        packSalesPrice! > 0 &&
        supportsPackSell) {
      return '${MoneyFormat.rupee(unitPrice)}/${unit ?? 'pcs'} · ${MoneyFormat.rupee(packSalesPrice)}/$packUnit';
    }
    if (batches.isEmpty) {
      return MoneyFormat.rupee(unitPrice);
    }
    final prices = batches.map((b) => b.sellingPrice).toSet().toList()..sort();
    if (prices.length == 1) {
      return MoneyFormat.rupee(prices.first);
    }
    return '${MoneyFormat.rupee(prices.first)} - ${MoneyFormat.rupee(prices.last)}';
  }
}

// Bottom sheet for selecting a specific batch/stock entry from a product Step 2 of the billing flow: shows all available stock entries
class BatchSelectionSheet extends StatefulWidget {
  final String productName;
  final int productCode;
  final List<PurchaseBatchEntity> batches;
  final AppLocalizations localizations;
  final List<BillItem> existingBillItems;
  final Function(PurchaseBatchEntity batch, double quantity, String sellUnit)
  onBatchSelected;
  final Function(String uniqueKey) onItemRemoved;
  final double cgstPercent;
  final double sgstPercent;
  final String? hsnCode;
  final String? unit; // Base unit (kg, ltr, pcs, Tablet)
  final String? packUnit;
  final int unitsPerPack;
  final double? packSalesPrice;
  final double? baseSalesPrice;
  /// Nested levels between master and stock unit, biggest first.
  final List<UnitLevel> midUnitLevels;
  /// Second sale units of a loose product (Feet for cable kept in Meter).
  final List<ProductUomConversion> linkedUnits;
  final String? defaultSalesUnit;
  /// Medical: product-level compartment / rack (shown when non-empty).
  final String? storageLocation;

  const BatchSelectionSheet({
    super.key,
    required this.productName,
    this.productCode = 0,
    required this.batches,
    required this.localizations,
    required this.existingBillItems,
    required this.onBatchSelected,
    required this.onItemRemoved,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.hsnCode,
    this.unit,
    this.packUnit,
    this.unitsPerPack = 1,
    this.packSalesPrice,
    this.baseSalesPrice,
    this.midUnitLevels = const [],
    this.linkedUnits = const [],
    this.defaultSalesUnit,
    this.storageLocation,
  });

  // Check if this product supports sub-unit selling (kg -> gm, ltr -> ml)
  bool get supportsSubUnit =>
      unit?.toLowerCase() == 'kg' || unit?.toLowerCase() == 'ltr';

  // Get the sub-unit for this product (gm for kg, ml for ltr)
  String? get subUnit {
    final lowerUnit = unit?.toLowerCase();
    if (lowerUnit == 'kg') return 'gm';
    if (lowerUnit == 'ltr') return 'ml';
    return null;
  }

  bool get supportsPackSell => PackUnitConversion.hasPack(
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
      );

  @override
  State<BatchSelectionSheet> createState() => BatchSelectionSheetState();
}

class BatchSelectionSheetState extends State<BatchSelectionSheet> {
  int? _selectedBatchIndex;
  final _qtyController = TextEditingController(text: '1');
  final _batchSearchController = TextEditingController();
  String? _qtyError;
  late List<PurchaseBatchEntity> _filteredBatches;
  late String _selectedSellUnit; // Current sell unit selection

  @override
  void initState() {
    super.initState();
    _filteredBatches = widget.batches;
    // Start on the child unit (matches barcode/index quick-add).
    final preferred = PackUnitConversion.resolveDefaultSalesUnit(
      stockUnit: widget.unit,
      packUnit: widget.packUnit,
      unitsPerPack: widget.unitsPerPack,
      stockUnitPrice: widget.batches.isEmpty
          ? widget.baseSalesPrice
          : _baseListPrice(widget.batches.first),
      packSalesPrice: widget.packSalesPrice,
    );
    // The product's own default wins when it is one of the chips shown here
    // (nested units open on their last child unit).
    final own = [
      widget.unit,
      ...widget.midUnitLevels.map((l) => l.unit),
      widget.packUnit,
    ].whereType<String>().where(
      (u) =>
          u.trim().toLowerCase() ==
          widget.defaultSalesUnit?.trim().toLowerCase(),
    );
    _selectedSellUnit = widget.supportsPackSell
        ? (own.isEmpty ? preferred : own.first)
        : (widget.unit ?? 'pcs');
    if (widget.batches.isNotEmpty) {
      _selectedBatchIndex = 0;
    }
  }

  /// Pack values for the selected chip (master, nested level or stock unit).
  SalePack get _pack => UnitChain.salePack(
        sellUnit: _selectedSellUnit,
        mids: widget.midUnitLevels,
        packUnit: widget.packUnit,
        unitsPerPack: widget.unitsPerPack,
        packSalesPrice: widget.packSalesPrice,
      );

  ProductUomConversion? get _linked {
    for (final c in widget.linkedUnits) {
      if (c.unit == _selectedSellUnit) return c;
    }
    return null;
  }

  bool get _sellingAsPack => PackUnitConversion.isSellingAsPack(
        sellUnit: _selectedSellUnit,
        baseUnit: widget.unit,
        packUnit: _pack.packUnit,
        unitsPerPack: _pack.unitsPerPack,
      );

  double _baseListPrice(PurchaseBatchEntity batch) {
    final base = widget.baseSalesPrice;
    if (base != null && base > 0) return base;
    return batch.sellingPrice;
  }

  double _lineSellPrice(PurchaseBatchEntity batch) {
    final linked = _linked;
    if (linked != null) return _displaySellPrice(batch) / linked.factorToStock;
    return PackUnitConversion.sellPricePerBaseUnit(
      baseSalesPrice: _baseListPrice(batch),
      packSalesPrice: _pack.packSalesPrice,
      sellingAsPack: _sellingAsPack,
      unitsPerPack: _pack.unitsPerPack,
    );
  }

  double _displaySellPrice(PurchaseBatchEntity batch) {
    final linked = _linked;
    if (linked != null) return linked.salePriceFrom(_baseListPrice(batch));
    return PackUnitConversion.displaySellPrice(
      baseSalesPrice: _baseListPrice(batch),
      packSalesPrice: _pack.packSalesPrice,
      sellingAsPack: _sellingAsPack,
      unitsPerPack: _pack.unitsPerPack,
    );
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _batchSearchController.dispose();
    super.dispose();
  }

  void _filterBatches(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredBatches = widget.batches;
      } else {
        final lowerQuery = query.toLowerCase();
        _filteredBatches = widget.batches.where((batch) {
          return batch.companyName.toLowerCase().contains(lowerQuery) ||
              batch.sellingPrice.toStringAsFixed(0).contains(lowerQuery) ||
              batch.purchasePrice.toStringAsFixed(0).contains(lowerQuery) ||
              DateFormat(
                'dd MMM yyyy',
              ).format(batch.purchaseDate).toLowerCase().contains(lowerQuery) ||
              (batch.supplierName?.toLowerCase().contains(lowerQuery) ?? false);
        }).toList();
      }
      _selectedBatchIndex = _filteredBatches.isEmpty ? null : 0;
      _qtyController.text = '1';
      _qtyError = null;
    });
  }

  double _toBaseQty(double displayQty) {
    return PackUnitConversion.displayToBaseQty(
      displayQty: displayQty,
      sellUnit: _selectedSellUnit,
      baseUnit: widget.unit,
      packUnit: _pack.packUnit,
      unitsPerPack: _pack.unitsPerPack,
      innerUnit: _linked?.unit,
      baseQtyPerInner: _linked?.factorToStock,
    );
  }

  double _getExistingQtyForBatch(PurchaseBatchEntity batch) {
    final uniqueKey = '${batch.productId}_batch_${batch.id}';
    return widget.existingBillItems
        .where((item) => item.productId == uniqueKey)
        .fold<double>(0, (s, item) => s + item.quantity);
  }

  // Get max stock in display unit
  double _getMaxStockInDisplayUnit(num maxStock) {
    return PackUnitConversion.maxStockInDisplayUnit(
      baseStock: maxStock,
      sellUnit: _selectedSellUnit,
      baseUnit: widget.unit,
      packUnit: _pack.packUnit,
      unitsPerPack: _pack.unitsPerPack,
      innerUnit: _linked?.unit,
      baseQtyPerInner: _linked?.factorToStock,
    );
  }

  void _validateQuantity() {
    if (_selectedBatchIndex == null) return;
    final batch = _filteredBatches[_selectedBatchIndex!];
    final existingQty = _getExistingQtyForBatch(batch);
    final maxAvailable = batch.quantityRemaining - existingQty;
    final maxInDisplayUnit = _getMaxStockInDisplayUnit(maxAvailable);
    final qty = billQtyWithinShownLimit(
      Qty.parseOrZero(_qtyController.text),
      maxInDisplayUnit,
      linked: _linked != null,
    );

    setState(() {
      if (qty <= 0) {
        _qtyError = widget.localizations.pleaseEnterValidNumber;
      } else if (qty > maxInDisplayUnit) {
        _qtyError =
            '${widget.localizations.quantityExceedsStock} (${Qty.formatDisplay(maxInDisplayUnit)} $_selectedSellUnit)';
      } else {
        _qtyError = null;
      }
    });
  }

  // Show dialog to adjust quantity or remove a batch item
  void _showBatchQuantityDialog({
    required PurchaseBatchEntity batch,
    required double existingQty,
  }) {
    String localSellUnit = _selectedSellUnit;
    final initialDisplay = PackUnitConversion.baseToDisplayQty(
      baseQty: existingQty,
      sellUnit: localSellUnit,
      baseUnit: widget.unit,
      packUnit: _pack.packUnit,
      unitsPerPack: _pack.unitsPerPack,
      innerUnit: _linked?.unit,
      baseQtyPerInner: _linked?.factorToStock,
    );
    final qtyController = TextEditingController(
      text: initialDisplay == initialDisplay.roundToDouble()
          ? initialDisplay.toInt().toString()
          : initialDisplay.toStringAsFixed(2),
    );
    final maxStock = batch.quantityRemaining;
    String? errorText;

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          double maxInDisplayUnit() {
            return PackUnitConversion.maxStockInDisplayUnit(
              baseStock: maxStock,
              sellUnit: localSellUnit,
              baseUnit: widget.unit,
              packUnit: _pack.packUnit,
              unitsPerPack: _pack.unitsPerPack,
              innerUnit: _linked?.unit,
              baseQtyPerInner: _linked?.factorToStock,
            );
          }

          void validateQty() {
            final maxDisplay = maxInDisplayUnit();
            final qty = billQtyWithinShownLimit(
              double.tryParse(qtyController.text) ?? 0,
              maxDisplay,
              linked: _linked != null,
            );
            setDialogState(() {
              if (qty < 0) {
                errorText = widget.localizations.pleaseEnterValidNumber;
              } else if (qty > maxDisplay) {
                errorText =
                    '${widget.localizations.maxStock}: ${maxDisplay.toStringAsFixed(maxDisplay == maxDisplay.roundToDouble() ? 0 : 1)} $localSellUnit';
              } else {
                errorText = null;
              }
            });
          }

          return AlertDialog(
            backgroundColor: AppColors.card(context),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.edit,
                    color: AppColors.accent(context),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        batch.productName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (batch.companyName.isNotEmpty)
                        Text(
                          batch.companyName,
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
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Price info
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.scaffold(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Price: ${MoneyFormat.rupee(_displaySellPrice(batch))}/$_selectedSellUnit',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent(context),
                        ),
                      ),
                      Text(
                        '${widget.localizations.stock}: $maxStock',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Quantity input with +/- buttons
                Row(
                  children: [
                    // Minus button
                    IconButton(
                      onPressed: () {
                        final current =
                            double.tryParse(qtyController.text.trim()) ?? 0;
                        final step = (_selectedSellUnit == widget.subUnit)
                            ? 100.0
                            : 1.0;
                        if (current > 0) {
                          final next = (current - step).clamp(0.0, double.infinity);
                          qtyController.text = next == next.roundToDouble()
                              ? next.toInt().toString()
                              : next.toStringAsFixed(2);
                          validateQty();
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.error.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.remove,
                          color: AppTheme.error,
                          size: 20,
                        ),
                      ),
                    ),
                    // Quantity field
                    Expanded(
                      child: TextField(
                        controller: qtyController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.center,
                        onChanged: (_) => validateQty(),
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          errorText: errorText,
                          errorStyle: TextStyle(fontSize: 11),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(
                              color: AppColors.accent(context),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Plus button
                    IconButton(
                      onPressed: () {
                        final current =
                            double.tryParse(qtyController.text.trim()) ?? 0;
                        final maxDisplay = maxInDisplayUnit();
                        final step = (_selectedSellUnit == widget.subUnit)
                            ? 100.0
                            : 1.0;
                        if (current < maxDisplay) {
                          final next = (current + step).clamp(0.0, maxDisplay);
                          qtyController.text = next == next.roundToDouble()
                              ? next.toInt().toString()
                              : next.toStringAsFixed(2);
                          validateQty();
                        }
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.action(context).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.add,
                          color: AppColors.actionBright(context),
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              // Remove button
              TextButton.icon(
                onPressed: () {
                  final uniqueKey = '${batch.productId}_batch_${batch.id}';
                  widget.onItemRemoved(uniqueKey);
                  setState(() {});
                  Navigator.pop(ctx);
                  GlassyToast.show(
                    context,
                    '${batch.productName} ${widget.localizations.delete}d',
                  );
                },
                icon: Icon(
                  Icons.delete_outline,
                  color: AppTheme.red700,
                  size: 20,
                ),
                label: Text(
                  widget.localizations.delete,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppTheme.red700,
                  ),
                ),
              ),
              const Spacer(),
              // Cancel button
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  widget.localizations.cancel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
              // Update button
              ElevatedButton(
                onPressed: errorText == null
                    ? () {
                        final displayQty = billQtyWithinShownLimit(
                          double.tryParse(qtyController.text) ?? 0,
                          maxInDisplayUnit(),
                          linked: _linked != null,
                        );
                        final baseQty = PackUnitConversion.displayToBaseQty(
                          displayQty: displayQty,
                          sellUnit: localSellUnit,
                          baseUnit: widget.unit,
                          packUnit: _pack.packUnit,
                          unitsPerPack: _pack.unitsPerPack,
                          innerUnit: _linked?.unit,
                          baseQtyPerInner: _linked?.factorToStock,
                        );
                        if (baseQty <= 0.001) {
                          // Remove item
                          final uniqueKey =
                              '${batch.productId}_batch_${batch.id}';
                          widget.onItemRemoved(uniqueKey);
                          setState(() {});
                          Navigator.pop(ctx);
                          GlassyToast.show(
                            context,
                            '${batch.productName} ${widget.localizations.delete}d',
                          );
                        } else {
                          // Update quantity in base units for stock/FIFO.
                          widget.onBatchSelected(
                            batch,
                            baseQty,
                            localSellUnit,
                          );
                          setState(() {});
                          Navigator.pop(ctx);
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  widget.localizations.update,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedBatchIndex != null &&
            _selectedBatchIndex! < _filteredBatches.length
        ? _filteredBatches[_selectedBatchIndex!]
        : null;

    return GlassDraggableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.88,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
        children: [
          AppFormSheetHeader(
            icon: Icons.inventory_2_outlined,
            title: widget.productName,
            subtitle: widget.localizations.chooseSpecificBatch,
            trailing: widget.productCode > 0
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '#${widget.productCode}',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.white,
                      ),
                    ),
                  )
                : null,
          ),
            if (widget.storageLocation != null &&
                widget.storageLocation!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.accent(context).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 18,
                        color: AppColors.accent(context),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${widget.localizations.medicineLocationLabel}: ${widget.storageLocation!.trim()}',
                          key: const Key('batch_sheet_storage_location'),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (widget.supportsPackSell ||
                widget.linkedUnits.isNotEmpty ||
                (widget.supportsSubUnit && widget.subUnit != null))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _unitChip(
                        widget.unit ?? 'pcs',
                        widget.unit ?? 'pcs',
                      ),
                      for (final linked in widget.linkedUnits)
                        _unitChip(linked.unit, linked.unit),
                      for (final level in widget.midUnitLevels.reversed)
                        _unitChip(level.unit, level.unit),
                      if (widget.supportsPackSell)
                        _unitChip(widget.packUnit!, widget.packUnit!),
                      if (widget.supportsSubUnit && widget.subUnit != null)
                        _unitChip(widget.subUnit!, widget.subUnit!),
                    ],
                  ),
                ),
              ),
            if (widget.batches.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: TextField(
                  controller: _batchSearchController,
                  onChanged: _filterBatches,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: AppColors.primaryText(context),
                  ),
                  decoration: InputDecoration(
                    hintText: widget.localizations.searchBatches,
                    hintStyle: TextStyle(color: AppColors.mutedText(context)),
                    prefixIcon: Icon(
                      Icons.search,
                      color: AppColors.mutedText(context),
                      size: 20,
                    ),
                    suffixIcon: _batchSearchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _batchSearchController.clear();
                              _filterBatches('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.inputFill(context),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.action(context)),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  Text(
                    widget.localizations.availableEntries,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.action(context),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${_filteredBatches.length}',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _filteredBatches.isEmpty
                  ? Center(
                      child: Text(
                        widget.localizations.noBatchesFound,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _filteredBatches.length,
                      itemBuilder: (context, index) {
                        final batch = _filteredBatches[index];
                        final existingQty = _getExistingQtyForBatch(batch);
                        return _buildBatchCard(
                          batch: batch,
                          isSelected: _selectedBatchIndex == index,
                          existingQty: existingQty,
                          onTap: () {
                            if (existingQty > 0) {
                              _showBatchQuantityDialog(
                                batch: batch,
                                existingQty: existingQty,
                              );
                              return;
                            }
                            setState(() {
                              _selectedBatchIndex = index;
                              _qtyController.text = '1';
                              _qtyError = null;
                            });
                            _validateQuantity();
                          },
                        );
                      },
                    ),
            ),
            if (selected != null)
              _buildQuantityBar(selected, _getExistingQtyForBatch(selected)),
          ],
        ),
      ),
    );
  }

  Widget _unitChip(String unit, String value) {
    final selected = _selectedSellUnit == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedSellUnit = value;
            _qtyController.text = '1';
            _qtyError = null;
          });
          _validateQuantity();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.action(context) : AppTheme.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              unit.toUpperCase(),
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected
                    ? AppTheme.white
                    : AppColors.mutedText(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBatchCard({
    required PurchaseBatchEntity batch,
    required bool isSelected,
    required double existingQty,
    required VoidCallback onTap,
  }) {
    final initial = batch.companyName.isNotEmpty
        ? batch.companyName[0].toUpperCase()
        : '?';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? AppColors.action(context) : AppColors.border(context),
          width: isSelected ? 1.6 : 1,
        ),
      ),
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.isDark(context)
                            ? AppTheme.headerDarkStart
                            : AppColors.action(context).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        initial,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            batch.companyName.isNotEmpty
                                ? batch.companyName
                                : '-',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.primaryText(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${widget.localizations.purchasedOn} ${DateFormat('dd MMM yyyy').format(batch.purchaseDate)}',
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
                if (existingQty > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '✓ $existingQty in bill',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.actionBright(context),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildBatchInfoChip(
                      label: widget.localizations.sellPrice,
                      value:
                          '₹${_money(_displaySellPrice(batch))}/$_selectedSellUnit',
                      valueColor: AppColors.action(context),
                    ),
                    const SizedBox(width: 8),
                    _buildBatchInfoChip(
                      label: widget.localizations.inStock,
                      value: PackUnitConversion.formatStockLabel(
                        baseStock: batch.quantityRemaining,
                        baseUnit: widget.unit ?? batch.unit,
                        packUnit: widget.packUnit,
                        unitsPerPack: widget.unitsPerPack,
                      ),
                      valueColor: AppColors.primaryText(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuantityBar(PurchaseBatchEntity batch, double existingQty) {
    final maxAvailable = batch.quantityRemaining - existingQty;
    final maxDisplay = _getMaxStockInDisplayUnit(
      maxAvailable < 0 ? 0.0 : maxAvailable,
    );
    final displayQty = billQtyWithinShownLimit(
      Qty.parseOrZero(_qtyController.text),
      maxDisplay,
      linked: _linked != null,
    );
    final baseQty = _toBaseQty(displayQty < 0 ? 0 : displayQty);
    final lineTotal = _lineSellPrice(batch) * baseQty;
    final canAdd = _qtyError == null && displayQty > 0;

    void changeQty(double delta) {
      final current = Qty.parseOrZero(_qtyController.text);
      final next = current + delta;
      if (next <= 0) return;
      if (next > maxDisplay) return;
      setState(() {
        _qtyController.text = Qty.formatDisplay(next);
      });
      _validateQuantity();
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.paddingOf(context).bottom + 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.isDark(context)
            ? AppTheme.darkSurface
            : AppColors.card(context),
        border: Border(top: BorderSide(color: AppColors.border(context))),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.localizations.quantity,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Max ${Qty.formatDisplay(maxDisplay)} $_selectedSellUnit',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.2,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Polished qty stepper: 48px taps, unit outside the editable number.
              Container(
                key: const Key('batch_sheet_qty_stepper'),
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.inputFill(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stepButton(
                      Icons.remove,
                      () => changeQty(-1),
                      accent: false,
                    ),
                    SizedBox(
                      width: 56,
                      child: TextField(
                        controller: _qtyController,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,3}'),
                          ),
                        ],
                        onTap: () {
                          _qtyController.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: _qtyController.text.length,
                          );
                        },
                        onChanged: (_) => _validateQuantity(),
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText(context),
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        _selectedSellUnit,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ),
                    _stepButton(
                      Icons.add,
                      () => changeQty(1),
                      accent: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_qtyError != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _qtyError!,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppTheme.error,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppPillButton(
            label: '${widget.localizations.addToBill} · ₹${_money(lineTotal)}',
            icon: Icons.add,
            expanded: true,
            onPressed: canAdd
                ? () {
                    widget.onBatchSelected(
                      batch,
                      existingQty + baseQty,
                      _selectedSellUnit,
                    );
                  }
                : null,
          ),
        ],
      ),
    );
  }

  String _money(double amount) => MoneyFormat.amount(amount);

  /// Batch-sheet qty −/+ control. [accent] uses Action green (plus side).
  Widget _stepButton(
    IconData icon,
    VoidCallback onTap, {
    required bool accent,
  }) {
    final radius = BorderRadius.horizontal(
      left: accent ? Radius.zero : const Radius.circular(13),
      right: accent ? const Radius.circular(13) : Radius.zero,
    );
    final fill = accent
        ? AppColors.action(context).withValues(alpha: 0.14)
        : AppColors.accentSoft(context, 0.1);
    final iconColor = accent
        ? AppColors.action(context)
        : AppColors.primaryText(context);
    return Material(
      color: fill,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 22, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildBatchInfoChip({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.inputFill(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 10,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
