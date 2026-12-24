import '../../../billing/domain/entities/bill.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../inventory_management/offline/controllers/purchase_offline_controller.dart';
import '../../../inventory_management/offline/entities/purchase_entity.dart';
import '../../../purchase_return/data/services/purchase_return_service.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_sale_report_policy.dart';
import '../../domain/gst_summary_engine.dart';

/// Read-only offline-first data loader for the GST module.
/// Aggregates Drift bills, Drift purchases, and cached shop details into a
/// [GstSummaryReport] via [GstSummaryEngine].
class GstDataLoader {
  GstDataLoader._();

  static Future<GstSummaryReport> loadReport(GstPeriod period) async {
    final results = await Future.wait([
      // Bill-date range + returns whose returnDate falls in the period (CDNR).
      BillOfflineController.instance.getBillsForGstPeriod(
        period.start,
        period.end,
      ),
      PurchaseOfflineController.instance.getPurchasesByDateRange(
        period.start,
        period.end,
      ),
      ShopRepository().getShopDetails(),
      loadPurchaseReturns(period),
    ]);

    final billEntities = results[0] as List;
    final purchaseEntities = results[1] as List;
    final shop = results[2] as Shop;
    final purchaseReturns = results[3] as List<GstPurchaseReturnInput>;
    final compositionDealer = shop.isCompositionDealer == true;

    final sales = <GstSaleInput>[];
    for (final entity in billEntities) {
      final b = Bill.fromBillEntity(entity);
      // Composition bills are saved with GST off. Include them as turnover
      // without inventing CGST/SGST that was never charged.
      final reportGst = GstSaleReportPolicy.reportIsGstApplied(
        billGstApplied: b.isGstApplied,
        compositionDealer: compositionDealer,
      );
      final useSnapshot = b.isGstApplied;
      sales.add(
        GstSaleInput(
          id: b.id,
          invoiceNumber: b.billNumber,
          billDate: b.billDate,
          customerName: (b.customerName?.trim().isNotEmpty ?? false)
              ? b.customerName!.trim()
              : 'Walk-in Customer',
          customerGstin: b.customerGstin,
          placeOfSupply: b.placeOfSupply,
          isGstApplied: reportGst,
          isTaxInclusive: b.isTaxInclusive,
          isInterstate: b.isInterstate,
          returnStatus: b.returnStatus,
          returnDate: b.returnDate,
          totalAmount: b.totalAmount,
          discountAmount: b.discountAmount,
          extraChargesTotal: b.extraChargesTotal,
          finalAmount: b.finalAmount,
          cgstPercent: useSnapshot ? b.cgstPercent : 0,
          sgstPercent: useSnapshot ? b.sgstPercent : 0,
          igstPercent: useSnapshot ? b.igstPercent : 0,
          cgstAmount: useSnapshot ? b.cgstAmount : 0,
          sgstAmount: useSnapshot ? b.sgstAmount : 0,
          igstAmount: useSnapshot ? b.igstAmount : 0,
          otherTaxAmount: useSnapshot ? b.otherTaxAmount : 0,
          totalTaxAmount: useSnapshot ? b.totalTaxAmount : 0,
          items: b.items
              .map(
                (i) => GstSaleLineInput(
                  productName: i.productName,
                  hsnCode: i.hsnCode,
                  unit: i.unit,
                  quantity: i.quantity,
                  returnedQuantity: i.returnedQuantity,
                  sellingPrice: i.sellingPrice,
                  subtotal: i.subtotal,
                  cgstPercent: useSnapshot ? i.effectiveCgstPercent : 0,
                  sgstPercent: useSnapshot ? i.effectiveSgstPercent : 0,
                ),
              )
              .toList(),
        ),
      );
    }

    final purchases = [
      for (final PurchaseEntity p in purchaseEntities) purchaseInput(p),
    ];

    return GstSummaryEngine.build(
      period: period,
      shopName: shop.shopName,
      shopGstin: shop.gstNumber,
      sales: sales,
      purchases: purchases,
      purchaseReturns: purchaseReturns,
    );
  }

  static GstPurchaseInput purchaseInput(PurchaseEntity p) => GstPurchaseInput(
          id: p.serverId ?? '${p.id}',
          purchaseDate: p.createdAt,
          supplierName: (p.supplierName?.trim().isNotEmpty ?? false)
              ? p.supplierName!.trim()
              : 'Supplier',
          supplierGstin: p.supplierGstin,
          productName: p.productName,
          productId: p.productId,
          hsnCode: p.hsnCode,
          isGstApplied: p.isGstApplied,
          isTaxInclusive: p.isTaxInclusive,
          isInterstate: p.isInterstate,
          quantity: p.quantity,
          taxableValue: p.taxableValue,
          cgstAmount: p.cgstAmount,
          sgstAmount: p.sgstAmount,
          igstAmount: p.igstAmount,
          otherTaxAmount: p.otherTaxAmount,
          totalTaxAmount: p.totalTaxAmount,
          totalAmount: p.totalAmount,
          claimItc: p.claimItc,
        );

  static ({GstPeriod period, Future<List<GstPurchaseReturnInput>> result})?
  _returnsInFlight;

  /// Both reports of the My GST screen need the same list at the same moment,
  /// so they share one read.
  static Future<List<GstPurchaseReturnInput>> loadPurchaseReturns(
    GstPeriod period,
  ) {
    final running = _returnsInFlight;
    if (running != null && identical(running.period, period)) {
      return running.result;
    }
    final result = _readPurchaseReturns(period);
    _returnsInFlight = (period: period, result: result);
    result.whenComplete(() {
      if (identical(_returnsInFlight?.result, result)) _returnsInFlight = null;
    });
    return result;
  }

  static Future<List<GstPurchaseReturnInput>> _readPurchaseReturns(
    GstPeriod period,
  ) async {
    try {
      final returns = await PurchaseReturnService.instance
          .getReturnsByDateRange(period.start, period.end);
      final out = <GstPurchaseReturnInput>[];
      for (final r in returns) {
        for (final item in r.items) {
          out.add(
            GstPurchaseReturnInput(
              id: '${r.id}_${item.id}',
              returnDate: r.returnDate,
              supplierName: r.supplierName,
              productId: item.productId,
              productName: item.productName,
              quantity: item.quantity,
              amount: item.amount,
            ),
          );
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }
}
