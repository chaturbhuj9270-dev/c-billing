import 'package:flutter/material.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/pack_unit_conversion.dart';
import '../../../../core/utils/product_id_matching.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/qty.dart';
import '../../../inventory_management/domain/entities/product.dart';
import '../../../inventory_management/domain/utils/sale_price_policy.dart';
import '../../../inventory_management/offline/entities/purchase_batch_entity.dart';
import '../../domain/entities/bill_item.dart';
import '../../domain/utils/billing_stock_availability.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_motion.dart';

// Max available stock for a bill line (batch-aware), same logic as billing page.
// Never invents stock (old 999 fallback allowed negative / oversell).
double resolveBillItemMaxStock({
  required BillItem item,
  required List<Product> products,
  required List<PurchaseBatchEntity> availableBatches,
  List<Product> allProducts = const [],
}) {
  final realProductId = billLineProductId(item.productId);
  Product? product;
  for (final p in products) {
    if (productIdsMatch(p.id, realProductId)) {
      product = p;
      break;
    }
  }
  if (product == null) {
    for (final p in allProducts) {
      if (productIdsMatch(p.id, realProductId)) {
        product = p;
        break;
      }
    }
  }

  final parts = item.productId.split('_batch_');
  final batchLocalId = parts.length > 1 ? int.tryParse(parts.last) : null;
  if (batchLocalId != null) {
    PurchaseBatchEntity? batch;
    for (final b in availableBatches) {
      // Include zero-remaining batch so max reflects truth (0), not invent stock.
      if (b.id == batchLocalId) {
        batch = b;
        break;
      }
    }
    return batch != null
        ? (batch.quantityRemaining > 0 ? batch.quantityRemaining : 0.0)
        : 0.0;
  }

  return resolveEffectiveSaleStock(
    productId: realProductId,
    productCurrentStock: product?.currentStock ?? 0.0,
    productName: product?.name ?? item.productName,
    productCompanyName: product?.companyName ?? item.companyName,
    batches: availableBatches.map(
      (b) => BillingStockBatch(
        productId: b.productId,
        productName: b.productName,
        companyName: b.companyName,
        quantityRemaining: b.quantityRemaining,
      ),
    ),
  );
}

/// User-facing stock limit / out-of-stock copy for billing snackbars.
String billStockLimitMessage({
  required AppLocalizations localizations,
  required String productName,
  required double available,
  BillItem? line,
}) {
  if (available <= 0) {
    return '${localizations.outOfStockAlert} $productName';
  }
  // A line in a second sale unit (Feet) shows its limit in that unit.
  final linked = line?.linkedUnitFactor;
  if (linked != null) {
    return '$productName — ${localizations.maxStock}: '
        '${Qty.formatDisplay(available / linked)} ${line!.sellUnit}';
  }
  final avail = available == available.roundToDouble()
      ? available.toInt().toString()
      : Qty.formatDisplay(available);
  return '$productName — ${localizations.maxStock}: $avail';
}

/// Limits are shown with 3 decimals, so the shown limit of a second sale unit
/// (328.084 Feet of 100 Meter) can be a hair over the stock. Typing it means
/// "everything that is left".
double billQtyWithinShownLimit(double qty, double max, {required bool linked}) =>
    linked && qty > max && qty - max <= 0.0005 ? max : qty;

bool billItemSellingAsPack(BillItem item) {
  final pack = item.unitsPerPack < 1 ? 1 : item.unitsPerPack;
  if (pack <= 1) return false;
  final sell = item.sellUnit?.trim().toLowerCase();
  final base = item.unit?.trim().toLowerCase();
  if (sell == null || sell.isEmpty || base == null || base.isEmpty) {
    return false;
  }
  if (sell == 'gm' || sell == 'ml') return false;
  return sell != base;
}

/// True when the line is typed in gm/ml of a kg/ltr product. A product whose
/// stock unit is itself ml/gm is counted in whole units instead.
bool billItemInSubUnit(BillItem item) =>
    (item.sellUnit == 'gm' || item.sellUnit == 'ml') &&
    item.sellUnit != item.unit?.trim().toLowerCase();

/// Base units in one [BillItem.sellUnit]: 10 for a Strip of 10, 0.3048 for Feet
/// of a product kept in Meter, 1 for the base unit.
double billItemUnitFactor(BillItem item) =>
    item.linkedUnitFactor ??
    (billItemSellingAsPack(item) ? item.unitsPerPack.toDouble() : 1.0);

/// UI price for the line's sell unit (pack list price when selling Strip/Bag/Box).
double displayUnitSellPrice(BillItem item) =>
    item.sellingPrice * billItemUnitFactor(item);

/// Price typed for one sell unit → price per base unit kept on the line.
double baseUnitSellPrice(BillItem item, double perSellUnit) =>
    perSellUnit / billItemUnitFactor(item);

/// Saved product price of one [BillItem.sellUnit] (Reset in the price window).
/// Every unit of a nested product has its own price, so a Pack line goes back
/// to the Pack price, never to the Box price.
double catalogUnitSellPrice(BillItem item, Product product) {
  final linked = item.linkedUnitFactor;
  if (linked != null) {
    final own = product.linkedUnitFor(item.sellUnit);
    return own == null
        ? product.salesPrice * linked
        : own.salePriceFrom(product.salesPrice);
  }
  if (!billItemSellingAsPack(item)) return product.salesPrice;
  final own = product.salePackFor(item.sellUnit).packSalesPrice;
  if (own != null && own > 0) return own;
  return PackUnitConversion.toPackUnitPrice(
    product.salesPrice,
    item.unitsPerPack,
  );
}

/// True when the inline qty TextField's displayed value may change.
///
/// Pack↔base sell-unit switches often keep the same base [BillItem.quantity]
/// while display qty changes (1 Box → 10 Item).
bool billItemQtyDisplayBasisChanged(BillItem previous, BillItem next) {
  return previous.quantity != next.quantity ||
      previous.sellUnit != next.sellUnit ||
      previous.unit != next.unit ||
      previous.unitsPerPack != next.unitsPerPack ||
      previous.innerUnit != next.innerUnit ||
      previous.baseQtyPerInner != next.baseQtyPerInner;
}

/// Qty string shown in the cart line TextField for [item]'s current sell unit.
String billItemDisplayQtyText(BillItem item) {
  final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
  final displayQty = PackUnitConversion.baseToDisplayQty(
    baseQty: item.quantity,
    sellUnit: item.sellUnit,
    baseUnit: item.unit,
    packUnit: packUnit,
    unitsPerPack: item.unitsPerPack,
    innerUnit: item.innerUnit,
    baseQtyPerInner: item.baseQtyPerInner,
  );
  return Qty.formatDisplay(displayQty);
}

// Compact bill line list with +/- qty, inline qty edit, and tappable price - same as billing.
class BillItemsLineList extends StatelessWidget {
  final List<BillItem> items;
  final List<Product> products;
  final List<PurchaseBatchEntity> availableBatches;
  final AppLocalizations localizations;
  final ValueChanged<List<BillItem>> onItemsChanged;
  final void Function(String message, {bool isError, GlassyToastKind? kind})
  showSnackbar;

  const BillItemsLineList({
    super.key,
    required this.items,
    required this.products,
    required this.availableBatches,
    required this.localizations,
    required this.onItemsChanged,
    required this.showSnackbar,
  });

  void _updateItem(int index, BillItem updated) {
    final next = List<BillItem>.from(items);
    next[index] = updated;
    onItemsChanged(next);
  }

  void _removeAt(int index) {
    final next = List<BillItem>.from(items)..removeAt(index);
    onItemsChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.grey.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: items.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          thickness: 0.5,
          indent: 12,
          endIndent: 12,
          color: AppTheme.grey.withValues(alpha: 0.12),
        ),
        itemBuilder: (context, index) {
          final item = items[index];
          final maxStock = resolveBillItemMaxStock(
            item: item,
            products: products,
            availableBatches: availableBatches,
          );

          return Dismissible(
            key: Key('${item.productId}_$index'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              color: AppTheme.error,
              child: const Icon(
                Icons.delete_outline_rounded,
                color: AppTheme.white,
                size: 20,
              ),
            ),
            onDismissed: (_) => _removeAt(index),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.chipFill(context),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: Text(
                        '${index + 1}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.productName,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: AppColors.primaryText(context),
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () => showEditBillItemSellPriceDialog(
                            context: context,
                            index: index,
                            item: item,
                            products: products,
                            localizations: localizations,
                            onPriceUpdated: (price) {
                              final updated = BillItem.create(
                                productId: item.productId,
                                productName: item.productName,
                                companyName: item.companyName,
                                sellingPrice: price,
                                purchasePrice: item.purchasePrice,
                                quantity: item.quantity,
                                cgstPercent: item.cgstPercent,
                                sgstPercent: item.sgstPercent,
                                gstApplied: item.gstApplied,
                                hsnCode: item.hsnCode,
                                unit: item.unit,
                                sellUnit: item.sellUnit,
                                unitsPerPack: item.unitsPerPack,
                              );
                              _updateItem(index, updated);
                              showSnackbar(
                                'Price updated to ${MoneyFormat.rupee(displayUnitSellPrice(updated))}',
                              );
                            },
                          ),
                          child: Row(
                            children: [
                              Text(
                                () {
                                  final p = displayUnitSellPrice(item);
                                  return MoneyFormat.rupee(p);
                                }(),
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.actionBright(context).withValues(alpha: 0.8),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.edit_rounded,
                                size: 10,
                                color: AppTheme.grey400,
                              ),
                              if (item.cgstPercent > 0 ||
                                  item.sgstPercent > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.gstApplied
                                        ? AppTheme.orange50
                                        : AppTheme.grey100,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    item.gstApplied
                                        ? '${(item.cgstPercent + item.sgstPercent).toStringAsFixed(0)}%'
                                        : localizations.lineGstOffHint,
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 9,
                                      color: item.gstApplied
                                          ? AppTheme.orange700
                                          : AppColors.mutedText(context),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Tooltip(
                                  message: item.gstApplied
                                      ? localizations.lineGstOnHint
                                      : localizations.lineGstOffHint,
                                  child: SizedBox(
                                    height: 28,
                                    child: FittedBox(
                                      child: Switch(
                                        value: item.gstApplied,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        onChanged: (v) {
                                          _updateItem(
                                            index,
                                            item.copyWith(gstApplied: v),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8),
                  Container(
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.scaffold(context),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.grey.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () {
                            final step =
                                billItemInSubUnit(item)
                                ? 0.001
                                : (billItemSellingAsPack(item)
                                      ? item.unitsPerPack.toDouble()
                                      : 1.0);
                            if (item.quantity > step) {
                              _updateItem(
                                index,
                                BillItem.create(
                                  productId: item.productId,
                                  productName: item.productName,
                                  companyName: item.companyName,
                                  sellingPrice: item.sellingPrice,
                                  purchasePrice: item.purchasePrice,
                                  quantity: item.quantity - step,
                                  cgstPercent: item.cgstPercent,
                                  sgstPercent: item.sgstPercent,
                                  gstApplied: item.gstApplied,
                                  hsnCode: item.hsnCode,
                                  unit: item.unit,
                                  sellUnit: item.sellUnit,
                                  unitsPerPack: item.unitsPerPack,
                                  employeeToken: item.employeeToken,
                                ),
                              );
                            } else {
                              _removeAt(index);
                            }
                          },
                          child: Container(
                            width: 28,
                            height: 30,
                            decoration: BoxDecoration(
                              color: AppColors.action(
                                context,
                              ).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(7),
                                bottomLeft: Radius.circular(7),
                              ),
                            ),
                            child: Icon(
                              Icons.remove,
                              size: 14,
                              color: AppColors.accent(context),
                            ),
                          ),
                        ),
                        InlineBillQuantityField(
                          item: item,
                          maxStock: maxStock,
                          onQuantityChanged: (newQty) {
                            _updateItem(
                              index,
                              BillItem.create(
                                productId: item.productId,
                                productName: item.productName,
                                companyName: item.companyName,
                                sellingPrice: item.sellingPrice,
                                purchasePrice: item.purchasePrice,
                                quantity: newQty,
                                cgstPercent: item.cgstPercent,
                                sgstPercent: item.sgstPercent,
                                gstApplied: item.gstApplied,
                                hsnCode: item.hsnCode,
                                unit: item.unit,
                                sellUnit: item.sellUnit,
                                unitsPerPack: item.unitsPerPack,
                                employeeToken: item.employeeToken,
                              ),
                            );
                          },
                          onRemoveItem: () => _removeAt(index),
                        ),
                        GestureDetector(
                          onTap: () {
                            final step =
                                billItemInSubUnit(item)
                                ? 0.001
                                : (billItemSellingAsPack(item)
                                      ? item.unitsPerPack.toDouble()
                                      : 1.0);
                            if (item.quantity + step <= maxStock) {
                              _updateItem(
                                index,
                                BillItem.create(
                                  productId: item.productId,
                                  productName: item.productName,
                                  companyName: item.companyName,
                                  sellingPrice: item.sellingPrice,
                                  purchasePrice: item.purchasePrice,
                                  quantity: item.quantity + step,
                                  cgstPercent: item.cgstPercent,
                                  sgstPercent: item.sgstPercent,
                                  gstApplied: item.gstApplied,
                                  hsnCode: item.hsnCode,
                                  unit: item.unit,
                                  sellUnit: item.sellUnit,
                                  unitsPerPack: item.unitsPerPack,
                                  employeeToken: item.employeeToken,
                                ),
                              );
                            } else {
                              showSnackbar(
                                '${localizations.maxStock}: $maxStock',
                                kind: GlassyToastKind.warning,
                              );
                            }
                          },
                          child: Container(
                            width: 28,
                            height: 30,
                            decoration: BoxDecoration(
                              color: item.quantity < maxStock
                                  ? AppColors.action(
                                      context,
                                    ).withValues(alpha: 0.08)
                                  : AppColors.chipFill(context),
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(7),
                                bottomRight: Radius.circular(7),
                              ),
                            ),
                            child: Icon(
                              Icons.add,
                              size: 14,
                              color: item.quantity < maxStock
                                  ? AppColors.actionBright(context)
                                  : AppTheme.grey400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  SizedBox(
                    width: 68,
                    child: Text(
                      MoneyFormat.rupee(item.subtotal),
                      textAlign: TextAlign.right,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

void showEditBillItemSellPriceDialog({
  required BuildContext context,
  required int index,
  required BillItem item,
  required List<Product> products,
  required AppLocalizations localizations,
  required ValueChanged<double> onPriceUpdated,
}) {
  final asPack = billItemSellingAsPack(item);
  final priceController = TextEditingController(
    text: displayUnitSellPrice(item).toStringAsFixed(2),
  );
  String? errorText;

  double toBaseSellPrice(double entered) {
    if (asPack) {
      return PackUnitConversion.toBaseUnitPrice(entered, item.unitsPerPack);
    }
    return entered;
  }

  Product resolveProduct() {
    final realProductId = item.productId.split('_batch_').first;
    return products.firstWhere(
      (p) => p.id == realProductId,
      orElse: () => Product(
        id: realProductId,
        indexNo: 0,
        name: item.productName,
        companyName: '',
        category: '',
        purchasePrice: item.purchasePrice,
        salesPrice: item.sellingPrice,
        currentStock: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  double costPerBase() {
    final product = resolveProduct();
    return SalePricePolicy.resolveBillingCostPerBase(
      productPurchasePrice: product.purchasePrice,
      linePurchasePrice: item.purchasePrice,
    );
  }

  bool saleAboveCost(double enteredPerSellUnit) {
    return SalePricePolicy.isBillingSaleAboveCost(
      salePerSellUnit: enteredPerSellUnit,
      purchasePricePerBase: costPerBase(),
      sellingAsPack: asPack,
      unitsPerPack: item.unitsPerPack,
    );
  }

  showAppDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        void validatePrice() {
          final price = double.tryParse(priceController.text) ?? 0;
          setDialogState(() {
            if (price <= 0) {
              errorText = localizations.pleaseEnterValidPrice;
            } else if (!saleAboveCost(price)) {
              errorText = localizations.salePriceMustExceedPurchasePrice;
            } else {
              errorText = null;
            }
          });
        }

        return AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.headerGradient(context),
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accentSoft(context, 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.currency_rupee_rounded,
                  color: AppTheme.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${localizations.edit} ${localizations.price}',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                    Text(
                      item.productName,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: AppColors.mutedText(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.scaffold(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.grey.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          localizations.quantity,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                        Text(
                          item.displayQuantity,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: AppColors.accent(context),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: AppColors.border(context),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          localizations.subtotal,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                        Text(
                          () {
                            final entered =
                                double.tryParse(priceController.text) ??
                                displayUnitSellPrice(item);
                            final line =
                                toBaseSellPrice(entered) * item.quantity;
                            return MoneyFormat.rupee(line);
                          }(),
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: AppTheme.blue700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                autofocus: true,
                onChanged: (_) => validatePrice(),
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accent(context),
                ),
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  prefixStyle: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent(context),
                  ),
                  errorText: errorText,
                  errorStyle: TextStyle(fontSize: 11),
                  filled: true,
                  fillColor: AppColors.scaffold(context),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: AppColors.accent(context),
                      width: 2,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.border(context)),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                final realProductId = item.productId.split('_batch_').first;
                final product = products.firstWhere(
                  (p) => p.id == realProductId,
                  orElse: () => Product(
                    id: realProductId,
                    indexNo: 0,
                    name: item.productName,
                    companyName: '',
                    category: '',
                    purchasePrice: 0,
                    salesPrice: item.sellingPrice,
                    currentStock: 0,
                    createdAt: DateTime.now(),
                    updatedAt: DateTime.now(),
                  ),
                );
                final reset = catalogUnitSellPrice(item, product);
                priceController.text = reset.toStringAsFixed(2);
                validatePrice();
              },
              icon: Icon(
                Icons.refresh_rounded,
                color: AppTheme.orange700,
                size: 20,
              ),
              label: Text(
                localizations.reset,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppTheme.orange700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                localizations.cancel,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: errorText == null
                  ? () {
                      final price = double.tryParse(priceController.text) ?? 0;
                      if (price <= 0 || !saleAboveCost(price)) {
                        GlassyToast.warning(
                          context,
                          localizations.salePriceMustExceedPurchasePrice,
                        );
                        validatePrice();
                        return;
                      }
                      onPriceUpdated(toBaseSellPrice(price));
                      Navigator.pop(ctx);
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action(context),
                foregroundColor: AppTheme.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                elevation: 0,
              ),
              child: Text(
                localizations.update,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// Inline editable quantity field for bill items (billing page parity).
class InlineBillQuantityField extends StatefulWidget {
  final BillItem item;
  final double maxStock;
  final ValueChanged<double> onQuantityChanged;
  final VoidCallback onRemoveItem;

  const InlineBillQuantityField({
    super.key,
    required this.item,
    required this.maxStock,
    required this.onQuantityChanged,
    required this.onRemoveItem,
  });

  @override
  State<InlineBillQuantityField> createState() =>
      _InlineBillQuantityFieldState();
}

class _InlineBillQuantityFieldState extends State<InlineBillQuantityField> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _isEditing = false;
  bool _hasSubmitted = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _getDisplayValue());
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(InlineBillQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing &&
        billItemQtyDisplayBasisChanged(oldWidget.item, widget.item)) {
      _controller.text = _getDisplayValue();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      setState(() {
        _isEditing = true;
        _hasSubmitted = false;
      });
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      setState(() => _isEditing = false);
      if (!_hasSubmitted) {
        _validateAndSubmit();
      }
    }
  }

  String _getDisplayValue() => billItemDisplayQtyText(widget.item);

  String _getUnitSuffix() {
    final item = widget.item;
    return item.sellUnit ?? item.unit ?? '';
  }

  double _convertToBaseUnit(double displayQty) {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.displayToBaseQty(
      displayQty: displayQty,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  double _getMaxStockInDisplayUnit() {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.maxStockInDisplayUnit(
      baseStock: widget.maxStock,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  void _validateAndSubmit() {
    _hasSubmitted = true;

    final displayQty = Qty.tryParse(_controller.text);

    if (displayQty == null || displayQty <= 0) {
      _controller.text = _getDisplayValue();
      _focusNode.unfocus();
      return;
    }

    final maxDisplayStock = _getMaxStockInDisplayUnit();
    if (displayQty > maxDisplayStock) {
      final baseQty = _convertToBaseUnit(maxDisplayStock);
      widget.onQuantityChanged(baseQty);
      _focusNode.unfocus();
      return;
    }

    final baseQty = _convertToBaseUnit(displayQty);

    if (baseQty < 0.0005) {
      widget.onRemoveItem();
      return;
    }

    widget.onQuantityChanged(baseQty);
    _focusNode.unfocus();
  }

  void _onTextChanged(String text) {
    final displayQty = Qty.tryParse(text);

    if (displayQty == null || displayQty <= 0) {
      return;
    }

    final maxDisplayStock = _getMaxStockInDisplayUnit();
    final effectiveDisplayQty = displayQty > maxDisplayStock
        ? maxDisplayStock
        : displayQty;

    final baseQty = _convertToBaseUnit(effectiveDisplayQty);

    if (baseQty >= 0.0005) {
      widget.onQuantityChanged(baseQty);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unitSuffix = _getUnitSuffix();

    return Container(
      constraints: const BoxConstraints(minWidth: 48, maxWidth: 88),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
              ],
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 11,
                color: AppColors.accent(context),
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 2,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: _onTextChanged,
              onSubmitted: (_) => _validateAndSubmit(),
            ),
          ),
          if (unitSuffix.isNotEmpty)
            Text(
              ' $unitSuffix',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 9,
                color: AppColors.accent(context),
              ),
            ),
        ],
      ),
    );
  }
}
