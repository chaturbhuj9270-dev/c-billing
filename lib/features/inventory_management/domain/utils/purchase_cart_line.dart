import 'package:c_billing/core/services/purchase_unit_link.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart'
    show ProductUomConversion;
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';

/// One in-memory cart line before checkout commits via [processPurchase].
class PurchaseCartLine {
  final String id;
  final String productId;
  final String productName;
  final String? companyId;
  final String? companyName;
  final String modelName;
  final String category;
  /// Base/stock quantity for FIFO.
  final double quantity;
  final String unit;
  /// Display qty (packs or entered units) for the cart list.
  final double displayQty;
  final String displayUnit;
  final double purchasePrice;
  final double salesPrice;
  final double? packSalesPrice;
  final String? batchNumber;
  final DateTime? productionDate;
  final DateTime? expiryDate;
  final int? warrantyMonths;
  final String? notes;
  final bool isGstApplied;
  final bool isInterstate;
  final double cgstPercent;
  final double sgstPercent;
  final GstMode gstMode;
  final String? hsnCode;
  final bool claimItc;
  final PurchaseTaxResult taxSnapshot;
  /// Invoice line total (incl. GST when applied) for cart grand total.
  final double lineTotal;
  /// Optional product master updates after commit (pack / custom fields).
  final int? unitsPerPack;
  final String? packUnit;
  final String? storageLocation;
  final String? customFieldsJson;
  final String? innerUnit;
  final int? innerUnitsPerPack;
  final double? baseQtyPerInner;
  /// Nested levels below [innerUnit] (Bottle in Bunch → Box → Bottle → ml).
  final List<ProductUomConversion> unitLevels;
  /// Set for a nested master so billing opens on its smallest unit.
  final String? defaultSalesUnit;
  /// Bought in one unit, sold in another; saved on the product after commit.
  final PurchaseUnitLink? purchaseLink;

  const PurchaseCartLine({
    required this.id,
    required this.productId,
    required this.productName,
    this.companyId,
    this.companyName,
    this.modelName = '',
    this.category = '',
    required this.quantity,
    required this.unit,
    required this.displayQty,
    required this.displayUnit,
    required this.purchasePrice,
    required this.salesPrice,
    this.packSalesPrice,
    this.batchNumber,
    this.productionDate,
    this.expiryDate,
    this.warrantyMonths,
    this.notes,
    required this.isGstApplied,
    required this.isInterstate,
    required this.cgstPercent,
    required this.sgstPercent,
    required this.gstMode,
    this.hsnCode,
    required this.claimItc,
    required this.taxSnapshot,
    required this.lineTotal,
    this.unitsPerPack,
    this.packUnit,
    this.storageLocation,
    this.customFieldsJson,
    this.innerUnit,
    this.innerUnitsPerPack,
    this.baseQtyPerInner,
    this.unitLevels = const [],
    this.defaultSalesUnit,
    this.purchaseLink,
  });
}
