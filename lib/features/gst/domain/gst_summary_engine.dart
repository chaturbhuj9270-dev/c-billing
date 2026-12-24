import '../../../core/gst/gst_utils.dart';
import '../../billing/domain/sale_return_math.dart';
import 'gst_bill_tax_math.dart';
import 'gst_models.dart';
import 'gst_monthly_rollup.dart';

/// Pure-Dart GST aggregation engine for GSTR-1, GSTR-2 (ITC), GSTR-3B,
/// HSN Summary, IGST-first net payable set-off, and filing readiness checks.
///
/// 100% read-only: never writes to Drift, Firestore, or customer ledger.
class GstSummaryEngine {
  GstSummaryEngine._();

  /// Interstate B2C large (B2CL) invoice-value threshold.
  /// Notification 12/2024 lowered this from ₹2.5L to ₹1L.
  static const double b2clThreshold = 100000.0;

  /// Computes a complete [GstSummaryReport] from sales and purchases in [period].
  ///
  /// [purchaseReturns] optionally reverse claimable ITC for returned stock
  /// (matched by productId against [purchases]).
  ///
  /// CDNR/CDNUR rows are dated by [GstSaleInput.returnDate] (latest return) and
  /// listed when that date falls in [period]. Output-tax netting of returns
  /// still applies in the original bill's month when the bill itself is in
  /// [period].
  static GstSummaryReport build({
    required GstPeriod period,
    required String shopName,
    String? shopGstin,
    required List<GstSaleInput> sales,
    required List<GstPurchaseInput> purchases,
    List<GstPurchaseReturnInput> purchaseReturns = const [],
  }) {
    final normalizedShopGstin = GstUtils.normalizeGstin(shopGstin);
    final shopStateCode = GstUtils.stateCodeFromGstin(normalizedShopGstin);

    bool inPeriod(DateTime d) =>
        !d.isBefore(period.start) && !d.isAfter(period.end);

    final b2bRows = <Gstr1B2bRow>[];
    final cdnRows = <Gstr1CdnRow>[];
    final b2csMap = <String, _B2csAcc>{};
    final hsnMap = <String, _HsnAcc>{};
    final purchaseRows = <Gstr2PurchaseRow>[];
    final outputByMonth = <int, TaxHeadTotals>{};
    final itcByMonth = <int, TaxHeadTotals>{};

    double grossTaxable = 0;
    double grossCgst = 0;
    double grossSgst = 0;
    double grossIgst = 0;
    double grossCess = 0;
    double grossInv = 0;

    double retTaxable = 0;
    double retCgst = 0;
    double retSgst = 0;
    double retIgst = 0;
    double retCess = 0;
    double retInv = 0;

    int gstSalesInvoices = 0;
    int invalidCustomerGstinCount = 0;
    int missingHsnLineCount = 0;
    int missingSupplierGstinCount = 0;

    for (final s in sales) {
      if (!s.isGstApplied) continue;

      final billInPeriod = inPeriod(s.billDate);
      final noteDate = s.returnDate ?? s.billDate;

      final rawCustomerGstin = GstUtils.normalizeGstin(s.customerGstin);
      final hasCustomerGstin =
          rawCustomerGstin != null && rawCustomerGstin.isNotEmpty;
      final validCustomerGstin =
          hasCustomerGstin && GstUtils.isValidGstinFormat(rawCustomerGstin);

      final pos =
          (s.placeOfSupply != null && s.placeOfSupply!.trim().isNotEmpty)
          ? s.placeOfSupply!.trim()
          : (GstUtils.placeOfSupplyStateCode(
                  shopGstin: normalizedShopGstin,
                  customerGstin: rawCustomerGstin,
                ) ??
                shopStateCode ??
                '-');

      final billTaxable = _computeBillTaxable(s);
      final billCgst = s.cgstAmount;
      final billSgst = s.sgstAmount;
      final billIgst = s.igstAmount;
      final billCess = s.otherTaxAmount;
      final billTotalTax = billCgst + billSgst + billIgst + billCess;
      final billInvoiceVal = s.finalAmount;
      final effectiveRate = _effectiveRate(
        taxable: billTaxable,
        cgst: billCgst,
        sgst: billSgst,
        igst: billIgst,
        cgstPercent: s.cgstPercent,
        sgstPercent: s.sgstPercent,
        igstPercent: s.igstPercent,
      );

      // Compute returned share using SaleReturnMath so GST net output aligns
      // with Dashboard Net Sales & customer ledger.
      final chargeRatio = SaleReturnMath.chargeRatio(
        totalAmount: s.totalAmount,
        finalAmount: (s.finalAmount - s.extraChargesTotal).clamp(
          0.0,
          double.infinity,
        ),
      );
      final retResult = s.returnStatus
          ? (returned: billInvoiceVal, net: 0.0)
          : SaleReturnMath.billReturnedAndNet(
              finalAmount: billInvoiceVal,
              chargeRatio: chargeRatio,
              lines: s.items.map(
                (i) => (
                  sellingPrice: i.sellingPrice,
                  returnedQuantity: i.returnedQuantity,
                ),
              ),
            );
      final returnedFraction = billInvoiceVal > 0
          ? (retResult.returned / billInvoiceVal).clamp(0.0, 1.0)
          : (s.returnStatus ? 1.0 : 0.0);
      final netFraction = (1.0 - returnedFraction).clamp(0.0, 1.0);

      // CDNR/CDNUR listing follows returnDate (not the original bill month).
      final cdnInPeriod =
          returnedFraction > 0.0001 && inPeriod(noteDate);
      if (cdnInPeriod) {
        final rTaxable = billTaxable * returnedFraction;
        final rCgst = billCgst * returnedFraction;
        final rSgst = billSgst * returnedFraction;
        final rIgst = billIgst * returnedFraction;
        final rCess = billCess * returnedFraction;
        final rVal = billInvoiceVal * returnedFraction;

        cdnRows.add(
          Gstr1CdnRow(
            billId: s.id,
            invoiceNumber: s.invoiceNumber,
            noteDate: noteDate,
            customerName: s.customerName.trim().isEmpty
                ? 'Customer'
                : s.customerName.trim(),
            customerGstin: rawCustomerGstin,
            isRegistered: validCustomerGstin,
            placeOfSupply: pos,
            isInterstate: s.isInterstate || billIgst > 0,
            effectiveRate: effectiveRate,
            taxableValue: rTaxable,
            cgst: rCgst,
            sgst: rSgst,
            igst: rIgst,
            cessOrOther: rCess,
            noteValue: rVal,
          ),
        );
      }

      // Output / B2B / HSN stay on the original bill month.
      if (!billInPeriod) continue;

      gstSalesInvoices++;
      if (hasCustomerGstin && !validCustomerGstin) {
        invalidCustomerGstinCount++;
      }

      // Gross outward supply
      grossTaxable += billTaxable;
      grossCgst += billCgst;
      grossSgst += billSgst;
      grossIgst += billIgst;
      grossCess += billCess;
      grossInv += billInvoiceVal;

      // Net returns against the original bill month for output tax.
      if (returnedFraction > 0.0001) {
        final rTaxable = billTaxable * returnedFraction;
        final rCgst = billCgst * returnedFraction;
        final rSgst = billSgst * returnedFraction;
        final rIgst = billIgst * returnedFraction;
        final rCess = billCess * returnedFraction;
        final rVal = billInvoiceVal * returnedFraction;

        retTaxable += rTaxable;
        retCgst += rCgst;
        retSgst += rSgst;
        retIgst += rIgst;
        retCess += rCess;
        retInv += rVal;
      }

      // Skip fully returned bills from active B2B / B2CS / HSN net outward
      if (netFraction <= 0.0001) continue;

      final nTaxable = billTaxable * netFraction;
      final nCgst = billCgst * netFraction;
      final nSgst = billSgst * netFraction;
      final nIgst = billIgst * netFraction;
      final nCess = billCess * netFraction;
      final nInv = billInvoiceVal * netFraction;

      _addToMonth(
        outputByMonth,
        s.billDate,
        TaxHeadTotals(
          taxable: nTaxable,
          cgst: nCgst,
          sgst: nSgst,
          igst: nIgst,
          cessOrOther: nCess,
          invoiceTotal: nInv,
        ),
      );

      if (hasCustomerGstin) {
        b2bRows.add(
          Gstr1B2bRow(
            billId: s.id,
            invoiceNumber: s.invoiceNumber,
            billDate: s.billDate,
            customerName: s.customerName.trim().isEmpty
                ? 'Customer'
                : s.customerName.trim(),
            customerGstin: rawCustomerGstin,
            placeOfSupply: pos,
            isInterstate: s.isInterstate || nIgst > 0,
            isTaxInclusive: s.isTaxInclusive,
            effectiveRate: effectiveRate,
            taxableValue: nTaxable,
            cgst: nCgst,
            sgst: nSgst,
            igst: nIgst,
            cessOrOther: nCess,
            invoiceValue: nInv,
          ),
        );
      } else {
        final isInter = s.isInterstate || nIgst > 0;
        final isB2cl = isInter && nInv > b2clThreshold;
        final key =
            '$pos|${isInter ? 'INTER' : 'INTRA'}|${isB2cl ? 'L' : 'S'}|${effectiveRate.toStringAsFixed(2)}';
        final acc = b2csMap.putIfAbsent(
          key,
          () => _B2csAcc(
            placeOfSupply: pos,
            isInterstate: isInter,
            isB2cl: isB2cl,
            rate: effectiveRate,
          ),
        );
        acc.invoiceCount += 1;
        acc.taxable += nTaxable;
        acc.cgst += nCgst;
        acc.sgst += nSgst;
        acc.igst += nIgst;
        acc.cess += nCess;
        acc.invoiceValue += nInv;
      }

      // HSN aggregation (net of returned quantities): allocate the bill's
      // taxable + stored tax snapshot by line weight so Σ HSN = GSTR-1 net.
      // Line rates only for weight / exempt detection — never bill-level rate
      // fallback. A 0% (exempt) line gets taxable weight but zero tax weight.
      final discountRatio = (s.discountAmount > 0 && s.totalAmount > 0)
          ? (s.discountAmount / s.totalAmount).clamp(0.0, 1.0)
          : 0.0;
      if (s.items.isNotEmpty) {
        final hsnLines = <({
          String hsn,
          String uqc,
          String description,
          double netQty,
          double weightTaxable,
          double weightTax,
        })>[];
        var sumWeightTaxable = 0.0;
        var sumWeightTax = 0.0;

        for (final item in s.items) {
          final netQty = (item.quantity - item.returnedQuantity).clamp(
            0.0,
            double.infinity,
          );
          if (netQty <= 0.0001) continue;

          final rawHsn = item.hsnCode?.trim() ?? '';
          if (rawHsn.isEmpty) missingHsnLineCount++;
          final hsn = rawHsn.isEmpty ? 'UNMAPPED' : rawHsn;
          final uqc = _normalizeUqc(item.unit);

          final qtyRatio = item.quantity > 0 ? netQty / item.quantity : 1.0;
          final lineNet = item.subtotal * qtyRatio * (1 - discountRatio);
          // Line rates only — never fall back to bill-level rate.
          final lineRate = item.cgstPercent + item.sgstPercent;
          final weightTaxable = (s.isTaxInclusive && lineRate > 0)
              ? lineNet / (1 + lineRate / 100)
              : lineNet;
          // By rate, so a bill with 5% and 18% items is split correctly.
          final weightTax = weightTaxable * lineRate;

          hsnLines.add((
            hsn: hsn,
            uqc: uqc,
            description: item.productName,
            netQty: netQty,
            weightTaxable: weightTaxable,
            weightTax: weightTax,
          ));
          sumWeightTaxable += weightTaxable;
          sumWeightTax += weightTax;
        }

        for (final line in hsnLines) {
          final lineTaxable = sumWeightTaxable > 0.0001
              ? nTaxable * (line.weightTaxable / sumWeightTaxable)
              : 0.0;
          final taxShare = sumWeightTax > 0.0001
              ? line.weightTax / sumWeightTax
              : 0.0;
          final lineCgst = nCgst * taxShare;
          final lineSgst = nSgst * taxShare;
          final lineIgst = nIgst * taxShare;
          final lineCess = nCess * taxShare;

          final acc = hsnMap.putIfAbsent(
            '${line.hsn}|${line.uqc}',
            () => _HsnAcc(
              hsnCode: line.hsn,
              description: line.description,
              uqc: line.uqc,
            ),
          );
          acc.qty += line.netQty;
          acc.taxable += lineTaxable;
          acc.cgst += lineCgst;
          acc.sgst += lineSgst;
          acc.igst += lineIgst;
          acc.cess += lineCess;
          acc.totalValue +=
              lineTaxable + lineCgst + lineSgst + lineIgst + lineCess;
        }
      } else if (billTotalTax > 0 || nTaxable > 0) {
        missingHsnLineCount++;
        final acc = hsnMap.putIfAbsent(
          'UNMAPPED|NOS',
          () => _HsnAcc(
            hsnCode: 'UNMAPPED',
            description: 'General Supplies',
            uqc: 'NOS',
          ),
        );
        acc.qty += 1;
        acc.taxable += nTaxable;
        acc.cgst += nCgst;
        acc.sgst += nSgst;
        acc.igst += nIgst;
        acc.cess += nCess;
        acc.totalValue += nInv;
      }
    }

    // —— GSTR-2 / Input Tax Credit (Purchases) ——
    double itcTaxable = 0;
    double itcCgst = 0;
    double itcSgst = 0;
    double itcIgst = 0;
    double itcCess = 0;
    double itcInv = 0;
    int gstPurchaseEntries = 0;

    for (final p in purchases) {
      if (!p.isGstApplied) continue;
      gstPurchaseEntries++;

      final normSupGstin = GstUtils.normalizeGstin(p.supplierGstin);
      if (normSupGstin == null || !GstUtils.isValidGstinFormat(normSupGstin)) {
        missingSupplierGstinCount++;
      }

      final taxable = p.taxableValue > 0
          ? p.taxableValue
          : (p.totalAmount - p.totalTaxAmount).clamp(0.0, double.infinity);

      if (p.claimItc) {
        itcTaxable += taxable;
        itcCgst += p.cgstAmount;
        itcSgst += p.sgstAmount;
        itcIgst += p.igstAmount;
        itcCess += p.otherTaxAmount;
        itcInv += p.totalAmount;
        _addToMonth(
          itcByMonth,
          p.purchaseDate,
          TaxHeadTotals(
            taxable: taxable,
            cgst: p.cgstAmount,
            sgst: p.sgstAmount,
            igst: p.igstAmount,
            cessOrOther: p.otherTaxAmount,
            invoiceTotal: p.totalAmount,
          ),
        );
      }

      purchaseRows.add(
        Gstr2PurchaseRow(
          purchaseId: p.id,
          purchaseDate: p.purchaseDate,
          supplierName: p.supplierName.trim().isEmpty
              ? 'Supplier'
              : p.supplierName.trim(),
          supplierGstin: normSupGstin,
          productName: p.productName,
          hsnCode: p.hsnCode?.trim().isEmpty == true ? null : p.hsnCode?.trim(),
          isTaxInclusive: p.isTaxInclusive,
          isInterstate: p.isInterstate || p.igstAmount > 0,
          taxableValue: taxable,
          cgst: p.cgstAmount,
          sgst: p.sgstAmount,
          igst: p.igstAmount,
          cessOrOther: p.otherTaxAmount,
          invoiceValue: p.totalAmount,
          claimItc: p.claimItc,
        ),
      );
    }

    // Reverse claimable ITC for purchase returns in this period (debit-note).
    for (final pr in purchaseReturns) {
      if (!inPeriod(pr.returnDate)) continue;
      if (pr.quantity <= 0.0001 && pr.amount <= 0.0001) continue;
      final match = matchPurchaseForReturn(purchases, pr);
      if (match == null || !match.claimItc || !match.isGstApplied) continue;

      final matchTaxable = match.taxableValue > 0
          ? match.taxableValue
          : (match.totalAmount - match.totalTaxAmount).clamp(
              0.0,
              double.infinity,
            );
      if (matchTaxable <= 0.0001) continue;

      final frac = purchaseReturnFraction(match: match, ret: pr);
      if (frac <= 0.0001) continue;

      final rTaxable = matchTaxable * frac;
      final rCgst = match.cgstAmount * frac;
      final rSgst = match.sgstAmount * frac;
      final rIgst = match.igstAmount * frac;
      final rCess = match.otherTaxAmount * frac;
      final rInv = match.totalAmount * frac;

      itcTaxable = (itcTaxable - rTaxable).clamp(0.0, double.infinity);
      itcCgst = (itcCgst - rCgst).clamp(0.0, double.infinity);
      itcSgst = (itcSgst - rSgst).clamp(0.0, double.infinity);
      itcIgst = (itcIgst - rIgst).clamp(0.0, double.infinity);
      itcCess = (itcCess - rCess).clamp(0.0, double.infinity);
      itcInv = (itcInv - rInv).clamp(0.0, double.infinity);

      _addToMonth(
        itcByMonth,
        pr.returnDate,
        TaxHeadTotals(
          taxable: -rTaxable,
          cgst: -rCgst,
          sgst: -rSgst,
          igst: -rIgst,
          cessOrOther: -rCess,
          invoiceTotal: -rInv,
        ),
      );
    }

    final grossOutputTotals = TaxHeadTotals(
      taxable: grossTaxable,
      cgst: grossCgst,
      sgst: grossSgst,
      igst: grossIgst,
      cessOrOther: grossCess,
      invoiceTotal: grossInv,
    );
    final returnsTotals = TaxHeadTotals(
      taxable: retTaxable,
      cgst: retCgst,
      sgst: retSgst,
      igst: retIgst,
      cessOrOther: retCess,
      invoiceTotal: retInv,
    );
    final outputTotals = TaxHeadTotals(
      taxable: (grossTaxable - retTaxable).clamp(0.0, double.infinity),
      cgst: (grossCgst - retCgst).clamp(0.0, double.infinity),
      sgst: (grossSgst - retSgst).clamp(0.0, double.infinity),
      igst: (grossIgst - retIgst).clamp(0.0, double.infinity),
      cessOrOther: (grossCess - retCess).clamp(0.0, double.infinity),
      invoiceTotal: (grossInv - retInv).clamp(0.0, double.infinity),
    );
    final itcTotals = TaxHeadTotals(
      taxable: itcTaxable,
      cgst: itcCgst,
      sgst: itcSgst,
      igst: itcIgst,
      cessOrOther: itcCess,
      invoiceTotal: itcInv,
    );

    final GstNetPayable netPayable;
    if (GstMonthlyRollup.spansSingleMonth(period.start, period.end)) {
      netPayable = computeNetPayable(output: outputTotals, itc: itcTotals);
    } else {
      final keys = GstMonthlyRollup.sortedMonthKeys([
        ...outputByMonth.keys,
        ...itcByMonth.keys,
      ]);
      netPayable = computeMonthlyNetPayable(
        months: [
          for (final k in keys)
            (
              output: outputByMonth[k] ?? TaxHeadTotals.zero,
              itc: itcByMonth[k] ?? TaxHeadTotals.zero,
            ),
        ],
        periodOutput: outputTotals,
        periodItc: itcTotals,
      );
    }

    // —— Filing readiness / Audit issues ——
    final auditIssues = <GstAuditIssue>[];
    if (normalizedShopGstin == null || normalizedShopGstin.isEmpty) {
      auditIssues.add(
        const GstAuditIssue(
          code: 'MISSING_SHOP_GSTIN',
          severity: GstAuditSeverity.error,
          title: 'Shop GSTIN not configured',
          detail: 'Add your 15-digit GSTIN in Shop Details before filing GSTR-1/3B.',
        ),
      );
    } else if (!GstUtils.isValidGstinFormat(normalizedShopGstin)) {
      auditIssues.add(
        GstAuditIssue(
          code: 'INVALID_SHOP_GSTIN',
          severity: GstAuditSeverity.error,
          title: 'Shop GSTIN format looks invalid',
          detail: 'Verify "$normalizedShopGstin" in Shop Details (15-character GSTIN).',
        ),
      );
    }
    final salesWithoutGst = sales
        .where((s) => !s.isGstApplied && !s.returnStatus && inPeriod(s.billDate))
        .length;
    if (salesWithoutGst > 0) {
      auditIssues.add(
        GstAuditIssue(
          code: 'SALES_WITHOUT_GST',
          severity: GstAuditSeverity.warning,
          title: '$salesWithoutGst sale bill(s) saved without GST',
          detail:
              'No GST was charged on these bills. If the goods are taxable, GST may still be due. To charge GST on new bills, turn on GST in Bill Settings.',
          count: salesWithoutGst,
        ),
      );
    }
    if (invalidCustomerGstinCount > 0) {
      auditIssues.add(
        GstAuditIssue(
          code: 'INVALID_CUSTOMER_GSTIN',
          severity: GstAuditSeverity.warning,
          title: '$invalidCustomerGstinCount B2B invoice(s) have invalid GSTIN',
          detail: 'GST portal rejects B2B invoices with malformed customer GSTINs.',
          count: invalidCustomerGstinCount,
        ),
      );
    }
    if (missingHsnLineCount > 0) {
      auditIssues.add(
        GstAuditIssue(
          code: 'MISSING_HSN',
          severity: GstAuditSeverity.warning,
          title: '$missingHsnLineCount line item(s) missing HSN code',
          detail: 'Add HSN codes on products for accurate Table 12 HSN Summary.',
          count: missingHsnLineCount,
        ),
      );
    }
    if (missingSupplierGstinCount > 0) {
      auditIssues.add(
        GstAuditIssue(
          code: 'MISSING_SUPPLIER_GSTIN',
          severity: GstAuditSeverity.info,
          title: '$missingSupplierGstinCount purchase(s) missing valid Supplier GSTIN',
          detail: 'Supplier GSTIN is required to reconcile ITC against GSTR-2B.',
          count: missingSupplierGstinCount,
        ),
      );
    }

    b2bRows.sort((a, b) => b.billDate.compareTo(a.billDate));
    cdnRows.sort((a, b) => b.noteDate.compareTo(a.noteDate));
    purchaseRows.sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));

    final b2csRows = b2csMap.values
        .map(
          (a) => Gstr1B2csRow(
            placeOfSupply: a.placeOfSupply,
            isInterstate: a.isInterstate,
            isB2cl: a.isB2cl,
            rate: a.rate,
            invoiceCount: a.invoiceCount,
            taxableValue: a.taxable,
            cgst: a.cgst,
            sgst: a.sgst,
            igst: a.igst,
            cessOrOther: a.cess,
            invoiceValue: a.invoiceValue,
          ),
        )
        .toList()
      ..sort((a, b) {
        final posCmp = a.placeOfSupply.compareTo(b.placeOfSupply);
        return posCmp != 0 ? posCmp : a.rate.compareTo(b.rate);
      });

    final hsnRows = hsnMap.values
        .map(
          (a) => GstHsnRow(
            hsnCode: a.hsnCode,
            description: a.description,
            uqc: a.uqc,
            totalQuantity: a.qty,
            taxableValue: a.taxable,
            cgst: a.cgst,
            sgst: a.sgst,
            igst: a.igst,
            cessOrOther: a.cess,
            totalValue: a.totalValue,
          ),
        )
        .toList()
      ..sort((a, b) => a.hsnCode.compareTo(b.hsnCode));

    return GstSummaryReport(
      period: period,
      shopName: shopName,
      shopGstin: normalizedShopGstin,
      shopStateCode: shopStateCode,
      grossOutputTotals: grossOutputTotals,
      returnsTotals: returnsTotals,
      outputTotals: outputTotals,
      itcTotals: itcTotals,
      netPayable: netPayable,
      b2bRows: b2bRows,
      b2csRows: b2csRows,
      cdnRows: cdnRows,
      hsnRows: hsnRows,
      purchaseRows: purchaseRows,
      auditIssues: auditIssues,
      totalSalesInvoices: sales.length,
      gstSalesInvoices: gstSalesInvoices,
      totalPurchaseEntries: purchases.length,
      gstPurchaseEntries: gstPurchaseEntries,
    );
  }

  /// Applies Indian GST ITC set-off order (Section 49B / Rule 88A):
  /// 1. IGST credit -> IGST liability -> CGST liability -> SGST liability.
  /// 2. CGST credit -> CGST liability -> IGST liability (never SGST).
  /// 3. SGST credit -> SGST liability -> IGST liability (never CGST).
  static GstNetPayable computeNetPayable({
    required TaxHeadTotals output,
    required TaxHeadTotals itc,
  }) {
    var outIgst = output.igst;
    var outCgst = output.cgst;
    var outSgst = output.sgst;
    final outCess = output.cessOrOther;

    var crIgst = itc.igst;
    var crCgst = itc.cgst;
    var crSgst = itc.sgst;

    // Step 1: IGST credit against IGST, then CGST, then SGST
    final igstToIgst = _min(crIgst, outIgst);
    crIgst -= igstToIgst;
    outIgst -= igstToIgst;

    final igstToCgst = _min(crIgst, outCgst);
    crIgst -= igstToCgst;
    outCgst -= igstToCgst;

    final igstToSgst = _min(crIgst, outSgst);
    crIgst -= igstToSgst;
    outSgst -= igstToSgst;

    // Step 2: CGST credit against CGST, then IGST
    final cgstToCgst = _min(crCgst, outCgst);
    crCgst -= cgstToCgst;
    outCgst -= cgstToCgst;

    final cgstToIgst = _min(crCgst, outIgst);
    crCgst -= cgstToIgst;
    outIgst -= cgstToIgst;

    // Step 3: SGST credit against SGST, then IGST
    final sgstToSgst = _min(crSgst, outSgst);
    crSgst -= sgstToSgst;
    outSgst -= sgstToSgst;

    final sgstToIgst = _min(crSgst, outIgst);
    crSgst -= sgstToIgst;
    outIgst -= sgstToIgst;

    return GstNetPayable(
      output: output,
      itc: itc,
      igstPayable: _cleanZero(outIgst),
      cgstPayable: _cleanZero(outCgst),
      sgstPayable: _cleanZero(outSgst),
      cessPayable: _cleanZero(outCess),
      igstCreditCarryForward: _cleanZero(crIgst),
      cgstCreditCarryForward: _cleanZero(crCgst),
      sgstCreditCarryForward: _cleanZero(crSgst),
    );
  }

  /// GSTR-3B is monthly: runs [computeNetPayable] once per calendar month in
  /// [months] (chronological), adding each month's closing credit to the next
  /// month's ITC. Cash payable is the sum of monthly payables; carry-forward is
  /// the credit left after the last month. [periodOutput] / [periodItc] are
  /// reported as the period totals (defaults to the sum of [months]).
  static GstNetPayable computeMonthlyNetPayable({
    required List<({TaxHeadTotals output, TaxHeadTotals itc})> months,
    TaxHeadTotals? periodOutput,
    TaxHeadTotals? periodItc,
  }) {
    var sumOutput = TaxHeadTotals.zero;
    var sumItc = TaxHeadTotals.zero;
    double payIgst = 0, payCgst = 0, paySgst = 0, payCess = 0;
    double crIgst = 0, crCgst = 0, crSgst = 0;

    for (final m in months) {
      sumOutput += m.output;
      sumItc += m.itc;
      final r = computeNetPayable(
        output: m.output,
        itc: TaxHeadTotals(
          taxable: m.itc.taxable,
          cgst: m.itc.cgst + crCgst,
          sgst: m.itc.sgst + crSgst,
          igst: m.itc.igst + crIgst,
          cessOrOther: m.itc.cessOrOther,
          invoiceTotal: m.itc.invoiceTotal,
        ),
      );
      payIgst += r.igstPayable;
      payCgst += r.cgstPayable;
      paySgst += r.sgstPayable;
      payCess += r.cessPayable;
      crIgst = r.igstCreditCarryForward;
      crCgst = r.cgstCreditCarryForward;
      crSgst = r.sgstCreditCarryForward;
    }

    return GstNetPayable(
      output: periodOutput ?? sumOutput,
      itc: periodItc ?? sumItc,
      igstPayable: _cleanZero(payIgst),
      cgstPayable: _cleanZero(payCgst),
      sgstPayable: _cleanZero(paySgst),
      cessPayable: _cleanZero(payCess),
      igstCreditCarryForward: _cleanZero(crIgst),
      cgstCreditCarryForward: _cleanZero(crCgst),
      sgstCreditCarryForward: _cleanZero(crSgst),
    );
  }

  static void _addToMonth(
    Map<int, TaxHeadTotals> map,
    DateTime date,
    TaxHeadTotals heads,
  ) {
    final key = GstMonthlyRollup.monthKey(date);
    map[key] = (map[key] ?? TaxHeadTotals.zero) + heads;
  }

  /// Pick a claimable purchase line to reverse ITC against a return.
  static GstPurchaseInput? matchPurchaseForReturn(
    List<GstPurchaseInput> purchases,
    GstPurchaseReturnInput ret, {
    bool includeWithoutCredit = false,
  }) {
    final pid = ret.productId?.trim() ?? '';
    final name = ret.productName.trim().toLowerCase();
    GstPurchaseInput? best;
    for (final p in purchases) {
      if (!includeWithoutCredit && (!p.isGstApplied || !p.claimItc)) continue;
      final pPid = p.productId?.trim() ?? '';
      final idMatch = pid.isNotEmpty && pPid.isNotEmpty && pPid == pid;
      final nameMatch =
          name.isNotEmpty && p.productName.trim().toLowerCase() == name;
      if (!idMatch && !nameMatch) continue;
      if (best == null || p.purchaseDate.isAfter(best.purchaseDate)) {
        best = p;
      }
    }
    return best;
  }

  static double purchaseReturnFraction({
    required GstPurchaseInput match,
    required GstPurchaseReturnInput ret,
  }) {
    if (match.quantity > 0.0001 && ret.quantity > 0.0001) {
      return (ret.quantity / match.quantity).clamp(0.0, 1.0);
    }
    final matchTaxable = match.taxableValue > 0
        ? match.taxableValue
        : (match.totalAmount - match.totalTaxAmount).clamp(0.0, double.infinity);
    if (matchTaxable > 0.0001 && ret.amount > 0.0001) {
      return (ret.amount / matchTaxable).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  static double _computeBillTaxable(GstSaleInput s) {
    return GstBillTaxMath.taxableValue(
      isTaxInclusive: s.isTaxInclusive,
      totalAmount: s.totalAmount,
      discountAmount: s.discountAmount,
      totalTaxAmount: s.totalTaxAmount,
      cgstAmount: s.cgstAmount,
      sgstAmount: s.sgstAmount,
      igstAmount: s.igstAmount,
      otherTaxAmount: s.otherTaxAmount,
    );
  }

  static double _effectiveRate({
    required double taxable,
    required double cgst,
    required double sgst,
    required double igst,
    required double cgstPercent,
    required double sgstPercent,
    required double igstPercent,
  }) {
    final declared = igstPercent > 0 ? igstPercent : (cgstPercent + sgstPercent);
    if (declared > 0) return declared;
    final tax = cgst + sgst + igst;
    if (taxable <= 0 || tax <= 0) return 0.0;
    final raw = (tax / taxable) * 100;
    // Snap to standard Indian GST slabs when within 0.25%
    for (final slab in const [0.0, 5.0, 12.0, 18.0, 28.0]) {
      if ((raw - slab).abs() < 0.25) return slab;
    }
    return double.parse(raw.toStringAsFixed(2));
  }

  static String _normalizeUqc(String? unit) {
    final u = (unit ?? '').trim().toUpperCase();
    if (u.isEmpty) return 'NOS';
    switch (u) {
      case 'PCS':
      case 'PC':
      case 'PIECE':
      case 'PIECES':
      case 'NO':
      case 'NOS':
        return 'NOS';
      case 'KG':
      case 'KGS':
        return 'KGS';
      case 'GM':
      case 'G':
      case 'GMS':
        return 'GMS';
      case 'LTR':
      case 'L':
      case 'LITRE':
      case 'LITRES':
        return 'LTR';
      case 'ML':
        return 'MLT';
      case 'BOX':
      case 'BOXES':
        return 'BOX';
      case 'PKT':
      case 'PACK':
      case 'PACKS':
        return 'PAC';
      case 'MTR':
      case 'M':
        return 'MTR';
      default:
        return u.length > 3 ? u.substring(0, 3) : u;
    }
  }

  static double _min(double a, double b) => a < b ? a : b;
  static double _cleanZero(double v) => v < 0.005 ? 0.0 : v;
}

class _B2csAcc {
  final String placeOfSupply;
  final bool isInterstate;
  final bool isB2cl;
  final double rate;
  int invoiceCount = 0;
  double taxable = 0;
  double cgst = 0;
  double sgst = 0;
  double igst = 0;
  double cess = 0;
  double invoiceValue = 0;

  _B2csAcc({
    required this.placeOfSupply,
    required this.isInterstate,
    required this.isB2cl,
    required this.rate,
  });
}

class _HsnAcc {
  final String hsnCode;
  final String description;
  final String uqc;
  double qty = 0;
  double taxable = 0;
  double cgst = 0;
  double sgst = 0;
  double igst = 0;
  double cess = 0;
  double totalValue = 0;

  _HsnAcc({
    required this.hsnCode,
    required this.description,
    required this.uqc,
  });
}
