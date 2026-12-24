import '../../../../core/utils/money_paise.dart';
import '../../../billing/domain/entities/bill.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/offline/entities/bill_entity.dart';
import '../../../employee/offline/controllers/salary_slip_offline_controller.dart';
import '../../../employee/offline/entities/salary_slip_entity.dart';
import '../../../expense/offline/controllers/expense_offline_controller.dart';
import '../../../expense/offline/entities/expense_entity.dart';
import '../../../inventory_management/offline/controllers/purchase_offline_controller.dart';
import '../../../inventory_management/offline/entities/purchase_entity.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/gst_bill_tax_math.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_sale_report_policy.dart';
import '../../domain/gst_summary_engine.dart';
import '../../domain/gst_tally_models.dart';
import '../../domain/gst_tally_report_engine.dart';
import 'gst_data_loader.dart';

/// Loads Drift bills / purchases / expenses / salary slips into [GstTallyReport].
/// Read-only — never writes ledger or Firestore.
class GstTallyDataLoader {
  GstTallyDataLoader._();

  static Future<GstTallyReport> loadReport(GstPeriod period) async {
    // Load independent sources together. Typed locals keep extension methods.
    final billsFuture = BillOfflineController.instance.getBillsByDateRange(
      period.start,
      period.end,
    );
    final purchasesFuture =
        PurchaseOfflineController.instance.getPurchasesByDateRange(
      period.start,
      period.end,
    );
    final expensesFuture =
        ExpenseOfflineController.instance.getExpensesByDateRange(
      startDate: period.start,
      endDate: period.end,
    );
    final salaryFuture = SalarySlipOfflineController.instance.getByPeriodRange(
      start: period.start,
      end: period.end,
    );
    final shopFuture = ShopRepository().getShopDetails();
    final loaded = await Future.wait<Object>([
      billsFuture,
      purchasesFuture,
      expensesFuture,
      salaryFuture,
      shopFuture,
      GstDataLoader.loadPurchaseReturns(period),
    ]);
    final billEntities = loaded[0] as List<BillEntity>;
    final purchaseEntities = loaded[1] as List<PurchaseEntity>;
    final expenseEntities = loaded[2] as List<ExpenseEntity>;
    final salaryEntities = loaded[3] as List<SalarySlipEntity>;
    final Shop shop = loaded[4] as Shop;
    final purchaseReturns = loaded[5] as List<GstPurchaseReturnInput>;
    final compositionDealer = shop.isCompositionDealer == true;

    final sales = <GstTallySaleLine>[];
    final nonGstSales = <GstTallySaleLine>[];
    var salesReturns = 0;
    for (final BillEntity entity in billEntities) {
      final sale = saleLine(Bill.fromBillEntity(entity));
      salesReturns += sale.returnedPaise;
      final line = sale.line;
      if (line == null) continue;
      if (GstSaleReportPolicy.includeSaleInReport(
        billGstApplied: line.gstCharged,
        compositionDealer: compositionDealer,
      )) {
        sales.add(line);
      } else {
        nonGstSales.add(line);
      }
    }

    final purchases = <GstTallyPurchaseLine>[];
    final nonGstPurchases = <GstTallyPurchaseLine>[];
    for (final PurchaseEntity p in purchaseEntities) {
      (p.isGstApplied ? purchases : nonGstPurchases).add(purchaseLine(p));
    }
    final returned = purchaseReturnLines(purchaseEntities, purchaseReturns);
    for (final line in returned.lines) {
      (line.gstCharged ? purchases : nonGstPurchases).add(line);
    }

    final expenses = <GstTallyExpenseLine>[];
    for (final ExpenseEntity e in expenseEntities) {
      final gst = e.isGstApplied
          ? toPaise(e.cgstAmount + e.sgstAmount + e.igstAmount)
          : 0;
      final taxable = e.isGstApplied && e.taxableValue > 0
          ? toPaise(e.taxableValue)
          : toPaise(e.amount);
      expenses.add(
        GstTallyExpenseLine(
          date: e.expenseDate,
          category: e.category.displayName,
          description: e.title,
          amountPaise: taxable,
          ratePercent: e.gstRate,
          gstPaise: gst,
          claimItc: e.claimItc,
          isInterstate: e.isInterstate || e.igstAmount > 0,
        ),
      );
    }

    final salaries = <GstTallySalaryLine>[];
    for (final SalarySlipEntity s in salaryEntities) {
      salaries.add(
        GstTallySalaryLine(
          monthLabel: s.monthLabel,
          employeeName: s.employeeName,
          grossPaise: toPaise(s.grossAmount),
          employeePfPaise: toPaise(s.employeePf),
          employeeEsiPaise: toPaise(s.employeeEsi),
          tdsPaise: toPaise(s.tds),
          employerPfPaise: toPaise(s.employerPf),
          employerEsiPaise: toPaise(s.employerEsi),
          paymentDone: s.paymentDone,
          paymentMethod: s.paymentType ?? 'cash',
        ),
      );
    }

    final isComposition = shop.isCompositionDealer == true;

    return GstTallyReportEngine.build(
      from: period.start,
      to: period.end,
      shopName: shop.shopName,
      shopGstin: shop.gstNumber,
      registrationType: isComposition
          ? GstRegistrationType.composition
          : GstRegistrationType.regular,
      sales: sales,
      purchases: purchases,
      expenses: expenses,
      salaries: salaries,
      nonGstSales: nonGstSales,
      nonGstPurchases: nonGstPurchases,
      salesReturnsPaise: salesReturns,
      unmatchedPurchaseReturns: returned.unmatched,
    );
  }

  /// Register line of one bill, net of returned goods. [line] is null when
  /// everything was returned. A bill saved without GST keeps zero tax: tax is
  /// never rebuilt from product rates.
  static ({GstTallySaleLine? line, int returnedPaise}) saleLine(Bill b) {
    final billPaise = toPaise(b.finalAmount);
    final netFraction = GstTallyReportEngine.saleNetFraction(
      totalAmount: b.totalAmount,
      finalAmount: b.finalAmount,
      extraChargesTotal: b.extraChargesTotal,
      returnStatus: b.returnStatus,
      lines: b.items.map(
        (i) => (
          sellingPrice: i.sellingPrice,
          returnedQuantity: i.returnedQuantity,
        ),
      ),
    );
    if (netFraction <= 0.0001) return (line: null, returnedPaise: billPaise);
    int net(int paise) =>
        netFraction >= 1.0 ? paise : (paise * netFraction).round();

    final gst = b.isGstApplied;
    // Goods taxable from Include/Exclude bill snapshot — never finalAmount−tax
    // (that would pull labour/extra charges into taxable).
    final heads = MoneyHeads(
      taxablePaise: net(
        toPaise(
          GstBillTaxMath.taxableValue(
            isTaxInclusive: gst && b.isTaxInclusive,
            totalAmount: b.totalAmount,
            discountAmount: b.discountAmount,
            totalTaxAmount: gst ? b.totalTaxAmount : 0,
            cgstAmount: gst ? b.cgstAmount : 0,
            sgstAmount: gst ? b.sgstAmount : 0,
            igstAmount: gst ? b.igstAmount : 0,
            otherTaxAmount: gst ? b.otherTaxAmount : 0,
          ),
        ),
      ),
      cgstPaise: gst ? net(toPaise(b.cgstAmount)) : 0,
      sgstPaise: gst ? net(toPaise(b.sgstAmount)) : 0,
      igstPaise: gst ? net(toPaise(b.igstAmount)) : 0,
    );
    final rate = !gst
        ? 0.0
        : (b.isInterstate ? b.igstPercent : (b.cgstPercent + b.sgstPercent));
    final invoice = net(billPaise);
    return (
      returnedPaise: billPaise - invoice,
      line: GstTallySaleLine(
        date: b.billDate,
        invoiceNumber: b.billNumber,
        customerName: (b.customerName?.trim().isNotEmpty ?? false)
            ? b.customerName!.trim()
            : 'Walk-in Customer',
        customerGstin: b.customerGstin?.trim(),
        isInterstate: b.isInterstate,
        taxablePaise: heads.taxablePaise,
        ratePercent: rate,
        cgstPaise: heads.cgstPaise,
        sgstPaise: heads.sgstPaise,
        igstPaise: heads.igstPaise,
        cessPaise: gst ? net(toPaise(b.otherTaxAmount)) : 0,
        invoicePaise: invoice,
        gstCharged: gst,
        parts: GstTallyReportEngine.splitBill(
          heads: heads,
          isTaxInclusive: gst && b.isTaxInclusive,
          billRate: rate,
          items: [
            for (final i in b.items)
              (
                hsn: i.hsnCode ?? '',
                description: i.productName,
                unit: i.unit ?? '',
                netQuantity: i.quantity - i.returnedQuantity,
                netAmount: i.quantity > 0
                    ? i.subtotal *
                          (i.quantity - i.returnedQuantity) /
                          i.quantity
                    : i.subtotal,
                rate: gst
                    ? i.effectiveCgstPercent + i.effectiveSgstPercent
                    : 0.0,
              ),
          ],
        ),
      ),
    );
  }

  static GstTallyPurchaseLine purchaseLine(
    PurchaseEntity p, {
    double fraction = 1,
    DateTime? returnDate,
  }) {
    final gst = p.isGstApplied;
    int part(double amount) => toPaise(amount * fraction);
    return GstTallyPurchaseLine(
      date: returnDate ?? p.createdAt,
      billNumber: p.serverId ?? 'local_${p.id}',
      supplierName: (p.supplierName?.trim().isNotEmpty ?? false)
          ? p.supplierName!.trim()
          : 'Supplier',
      supplierGstin: p.supplierGstin?.trim(),
      isInterstate: p.isInterstate,
      taxablePaise: part(
        !gst
            ? p.totalAmount
            : p.taxableValue > 0
            ? p.taxableValue
            : (p.totalAmount - p.totalTaxAmount).clamp(0.0, double.infinity),
      ),
      ratePercent: !gst
          ? 0
          : (p.isInterstate ? p.igstPercent : (p.cgstPercent + p.sgstPercent)),
      cgstPaise: gst ? part(p.cgstAmount) : 0,
      sgstPaise: gst ? part(p.sgstAmount) : 0,
      igstPaise: gst ? part(p.igstAmount) : 0,
      claimItc: gst && p.claimItc,
      gstCharged: gst,
      isReturn: returnDate != null,
    );
  }

  /// Goods sent back to the supplier as negative purchase lines, so their
  /// credit is given up. Same purchase matching as [GstSummaryEngine].
  static ({List<GstTallyPurchaseLine> lines, int unmatched})
  purchaseReturnLines(
    List<PurchaseEntity> purchases,
    List<GstPurchaseReturnInput> returns,
  ) {
    final inputs = [for (final p in purchases) GstDataLoader.purchaseInput(p)];
    final lines = <GstTallyPurchaseLine>[];
    var unmatched = 0;
    for (final ret in returns) {
      if (ret.quantity <= 0.0001 && ret.amount <= 0.0001) continue;
      final match =
          GstSummaryEngine.matchPurchaseForReturn(inputs, ret) ??
          GstSummaryEngine.matchPurchaseForReturn(
            inputs,
            ret,
            includeWithoutCredit: true,
          );
      final fraction = match == null
          ? 0.0
          : GstSummaryEngine.purchaseReturnFraction(match: match, ret: ret);
      if (match == null || fraction <= 0.0001) {
        unmatched++;
        continue;
      }
      lines.add(
        purchaseLine(
          purchases[inputs.indexOf(match)],
          fraction: -fraction,
          returnDate: ret.returnDate,
        ),
      );
    }
    return (lines: lines, unmatched: unmatched);
  }
}
