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
import '../../domain/gst_tally_models.dart';
import '../../domain/gst_tally_report_engine.dart';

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
    ]);
    final billEntities = loaded[0] as List<BillEntity>;
    final purchaseEntities = loaded[1] as List<PurchaseEntity>;
    final expenseEntities = loaded[2] as List<ExpenseEntity>;
    final salaryEntities = loaded[3] as List<SalarySlipEntity>;
    final Shop shop = loaded[4] as Shop;
    final compositionDealer = shop.isCompositionDealer == true;

    final sales = <GstTallySaleLine>[];
    for (final BillEntity entity in billEntities) {
      final b = Bill.fromBillEntity(entity);
      if (!GstSaleReportPolicy.includeSaleInReport(
        billGstApplied: b.isGstApplied,
        compositionDealer: compositionDealer,
      )) {
        continue;
      }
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
      if (netFraction <= 0.0001) continue;
      int net(int paise) =>
          netFraction >= 1.0 ? paise : (paise * netFraction).round();
      // Goods taxable from Include/Exclude bill snapshot — never finalAmount−tax
      // (that would pull labour/extra charges into taxable).
      // Non-GST composition bills keep tax at zero. Never rebuild tax from
      // product rates — billing did not charge GST on those invoices.
      final useSnapshot = b.isGstApplied;
      final taxable = net(
        toPaise(
          GstBillTaxMath.taxableValue(
            isTaxInclusive: useSnapshot ? b.isTaxInclusive : false,
            totalAmount: b.totalAmount,
            discountAmount: b.discountAmount,
            totalTaxAmount: useSnapshot ? b.totalTaxAmount : 0,
            cgstAmount: useSnapshot ? b.cgstAmount : 0,
            sgstAmount: useSnapshot ? b.sgstAmount : 0,
            igstAmount: useSnapshot ? b.igstAmount : 0,
            otherTaxAmount: useSnapshot ? b.otherTaxAmount : 0,
          ),
        ),
      );
      final rate = !useSnapshot
          ? 0.0
          : (b.isInterstate ? b.igstPercent : (b.cgstPercent + b.sgstPercent));
      sales.add(
        GstTallySaleLine(
          date: b.billDate,
          invoiceNumber: b.billNumber,
          customerName: (b.customerName?.trim().isNotEmpty ?? false)
              ? b.customerName!.trim()
              : 'Walk-in Customer',
          isInterstate: b.isInterstate,
          taxablePaise: taxable,
          ratePercent: rate,
          cgstPaise: useSnapshot ? net(toPaise(b.cgstAmount)) : 0,
          sgstPaise: useSnapshot ? net(toPaise(b.sgstAmount)) : 0,
          igstPaise: useSnapshot ? net(toPaise(b.igstAmount)) : 0,
        ),
      );
    }

    final purchases = <GstTallyPurchaseLine>[];
    for (final PurchaseEntity p in purchaseEntities) {
      if (!p.isGstApplied) continue;
      final rate = p.isInterstate
          ? p.igstPercent
          : (p.cgstPercent + p.sgstPercent);
      purchases.add(
        GstTallyPurchaseLine(
          date: p.createdAt,
          billNumber: p.serverId ?? 'local_${p.id}',
          supplierName: (p.supplierName?.trim().isNotEmpty ?? false)
              ? p.supplierName!.trim()
              : 'Supplier',
          isInterstate: p.isInterstate,
          taxablePaise: toPaise(p.taxableValue),
          ratePercent: rate,
          cgstPaise: toPaise(p.cgstAmount),
          sgstPaise: toPaise(p.sgstAmount),
          igstPaise: toPaise(p.igstAmount),
          claimItc: p.claimItc,
        ),
      );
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
    );
  }
}
