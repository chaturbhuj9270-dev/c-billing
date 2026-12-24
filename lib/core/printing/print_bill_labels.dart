import '../localization/app_localizations.dart';
import '../services/language_service.dart';

/// Localized label strings for POS / Normal bill PDFs.
///
/// English values match the previous hard-coded PDF copy exactly so English
/// bills keep the same layout. Thermal ESC/POS stays Latin-1 English separately.
///
/// Prefer this helper over scattering [LanguageService] calls in page builders.
class PrintBillLabels {
  PrintBillLabels._(this._l);

  final AppLocalizations _l;

  /// App UI language ([LanguageService.currentLanguage]).
  factory PrintBillLabels.current() => PrintBillLabels._(
        AppLocalizations(LanguageService.instance.currentLanguage),
      );

  /// Explicit language (tests / previews).
  factory PrintBillLabels.forLanguage(String language) =>
      PrintBillLabels._(AppLocalizations(language));

  // ── Header / meta ──────────────────────────────────────────────────────────
  String get propPrefix => _l.pdfBillPropPrefix;
  String get phPrefix => _l.pdfBillPhPrefix;
  String get gstin => _l.pdfBillGstin;
  String get gstinColon => _l.pdfBillGstinColon;
  String get dateColon => _l.pdfBillDateColon;
  String get date => _l.pdfBillDate;
  String get time => _l.pdfBillTime;
  String get tokenColon => _l.pdfBillTokenColon;
  String get titleColon => _l.pdfBillTitleColon;
  String get eventDateColon => _l.pdfBillEventDateColon;
  String get eventDate => _l.pdfBillEventDate;
  String get billTo => _l.pdfBillBillTo;
  String get cash => _l.pdfBillCash;
  String get customerColon => _l.customerColon;
  String get mobileColon => _l.pdfBillMobileColon;
  String get mobilePrefix => _l.pdfBillMobilePrefix;

  // ── Table ──────────────────────────────────────────────────────────────────
  String get item => _l.pdfBillItem;
  String get qty => _l.pdfBillQty;
  String get rate => _l.pdfBillRate;
  String get amt => _l.pdfBillAmt;
  String get sr => _l.pdfBillSr;
  String get particulars => _l.pdfBillParticulars;
  String get hsn => _l.pdfBillHsn;
  String get company => _l.pdfBillCompany;
  String get unit => _l.pdfBillUnit;
  String get disc => _l.pdfBillDisc;
  String get tax => _l.pdfBillTax;
  String get amount => _l.pdfBillAmount;
  String get batch => _l.pdfBillBatch;
  String get exp => _l.pdfBillExp;
  String get mrp => _l.pdfBillMrp;

  // ── Pharmacy header ────────────────────────────────────────────────────────
  String get dlColon => _l.pdfBillDlColon;
  String get patientColon => _l.pdfBillPatientColon;
  String get doctorColon => _l.pdfBillDoctorColon;
  String get rxColon => _l.pdfBillRxColon;

  // ── Totals ─────────────────────────────────────────────────────────────────
  String get totalItems => _l.pdfBillTotalItems;
  String get qtyLabel => _l.pdfBillQtyLabel;
  /// Normal A4 summary line ("Total Qty") — distinct from POS "Qty:".
  String get totalQty => _l.totalQty;
  String get returned => _l.pdfBillReturned;
  String get subtotal => _l.pdfBillSubtotal;
  String get subTotal => _l.pdfBillSubTotal;
  String get discount => _l.pdfBillDiscount;
  String get totalTax => _l.pdfBillTotalTax;
  String get roundOff => _l.pdfBillRoundOff;
  String get pricesInclusiveGst => _l.pdfBillPricesInclusiveGst;
  String get grandTotal => _l.pdfBillGrandTotal;
  String get paid => _l.pdfBillPaid;
  String get paidAmount => _l.pdfBillPaidAmount;
  String get balanceDue => _l.pdfBillBalanceDue;
  String get balanceDueTitle => _l.pdfBillBalanceDueTitle;
  String get previousDue => _l.pdfBillPreviousDue;
  String get totalDueTillDate => _l.pdfBillTotalDueTillDate;
  String get totalDueAmountTillDate => _l.pdfBillTotalDueAmountTillDate;
  String get amountInWords => _l.pdfBillAmountInWords;

  // ── Footer ─────────────────────────────────────────────────────────────────
  String get bankDetails => _l.bankDetails;
  String get acPrefix => _l.pdfBillAcPrefix;
  String get acNamePrefix => _l.pdfBillAcNamePrefix;
  String get noPrefix => _l.pdfBillNoPrefix;
  String get acNoPrefix => _l.pdfBillAcNoPrefix;
  String get ifscPrefix => _l.pdfBillIfscPrefix;
  String get termsAndConditions => _l.pdfBillTermsAndConditions;
  String get thankYou => _l.pdfBillThankYou;
  String get pleaseVisitAgain => _l.pdfBillPleaseVisitAgain;
  String get scanToPay => _l.pdfBillScanToPay;
  String get authorizedSignatory => _l.pdfBillAuthorizedSignatory;
  String get customerSignature => _l.pdfBillCustomerSignature;

  // ── POS receipt (own copy, so the A4 invoice wording is untouched) ─────────
  String get receiptBill => _l.receiptBill;
  String get receiptItems => _l.receiptItems;
  String get receiptItem => _l.receiptItem;
  String get receiptQty => _l.receiptQty;
  String get receiptRate => _l.receiptRate;
  String get receiptTotal => _l.receiptTotal;
  String get receiptPaid => _l.receiptPaid;
  String get receiptBalanceDue => _l.receiptBalanceDue;
  String get receiptPreviousDue => _l.receiptPreviousDue;
  String get receiptTotalDue => _l.receiptTotalDue;
  String get receiptTaxable => _l.receiptTaxable;
  String get receiptPricesIncludeGst => _l.receiptPricesIncludeGst;
  String get receiptDlNo => _l.receiptDlNo;
  String get receiptAcPrefix => _l.receiptAcPrefix;
  String get receiptScanToPay => _l.receiptScanToPay;
  String get receiptVisitAgain => _l.receiptVisitAgain;

  /// All user-facing label strings (for Indic warm when HI/MR).
  List<String> get warmTexts => [
        propPrefix,
        phPrefix,
        gstin,
        gstinColon,
        dateColon,
        date,
        time,
        tokenColon,
        titleColon,
        eventDateColon,
        eventDate,
        billTo,
        cash,
        customerColon,
        mobileColon,
        mobilePrefix,
        item,
        qty,
        rate,
        amt,
        sr,
        particulars,
        hsn,
        company,
        unit,
        disc,
        tax,
        amount,
        batch,
        exp,
        mrp,
        dlColon,
        patientColon,
        doctorColon,
        rxColon,
        totalItems,
        qtyLabel,
        totalQty,
        returned,
        subtotal,
        subTotal,
        discount,
        totalTax,
        roundOff,
        pricesInclusiveGst,
        grandTotal,
        paid,
        paidAmount,
        balanceDue,
        balanceDueTitle,
        previousDue,
        totalDueTillDate,
        totalDueAmountTillDate,
        amountInWords,
        bankDetails,
        acPrefix,
        acNamePrefix,
        noPrefix,
        acNoPrefix,
        ifscPrefix,
        termsAndConditions,
        thankYou,
        pleaseVisitAgain,
        scanToPay,
        authorizedSignatory,
        customerSignature,
      ];
}
