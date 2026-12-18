import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/gst/gst_utils.dart';
import '../../../../core/printing/indic_pdf_table.dart';
import '../../../../core/printing/report_branding_footer.dart';
import '../../domain/gst_models.dart';
import '../../domain/gst_tally_models.dart';
import 'gst_tally_csv_builder.dart';
import 'gst_tally_pdf_builder.dart';

enum GstExportFormat {
  pdf,
  excelCsv,
  tallyXml,
  tallyCsv,
  gstr1Json,
}

/// Pure-Dart multi-format exporter for the GST module:
/// - Executive PDF (GSTR-3B, HSN, B2B, Purchase ITC)
/// - CA Excel CSV (multi-section UTF-8 BOM)
/// - TallyPrime XML (Gateway of Tally -> Import -> Vouchers)
/// - TallyPrime 4.0 Excel/CSV (flat voucher sheet)
/// - GSTR-1 JSON (GST Portal Offline Tool schema)
class GstExportService {
  GstExportService._();

  static String suggestedFileName(GstSummaryReport report, GstExportFormat format) {
    // Single-month → MMYYYY (portal FP). Multi-month → full from_to dates so
    // a Full year / Quarter export is never misnamed as one filing month.
    final tag = report.period.exportFileTag;
    switch (format) {
      case GstExportFormat.pdf:
        return 'GST_Summary_$tag.pdf';
      case GstExportFormat.excelCsv:
        return 'GST_CA_Summary_$tag.csv';
      case GstExportFormat.tallyXml:
        return 'TallyPrime_Vouchers_$tag.xml';
      case GstExportFormat.tallyCsv:
        return 'Tally_Excel_Vouchers_$tag.csv';
      case GstExportFormat.gstr1Json:
        return 'GSTR1_${report.shopGstin ?? 'NOGSTIN'}_$tag.json';
    }
  }

  /// Generates standards-compliant TallyPrime `<ENVELOPE>` XML for voucher import.
  static String buildTallyXml(GstSummaryReport report) {
    final buf = StringBuffer();
    final company = _xmlEsc(
      report.shopName.trim().isEmpty ? 'My Company' : report.shopName.trim(),
    );

    buf.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buf.writeln('<ENVELOPE>');
    buf.writeln('  <HEADER>');
    buf.writeln('    <TALLYREQUEST>Import Data</TALLYREQUEST>');
    buf.writeln('  </HEADER>');
    buf.writeln('  <BODY>');
    buf.writeln('    <IMPORTDATA>');
    buf.writeln('      <REQUESTDESC>');
    buf.writeln('        <REPORTNAME>Vouchers</REPORTNAME>');
    buf.writeln('        <STATICVARIABLES>');
    buf.writeln('          <SVCURRENTCOMPANY>$company</SVCURRENTCOMPANY>');
    buf.writeln('        </STATICVARIABLES>');
    buf.writeln('      </REQUESTDESC>');
    buf.writeln('      <REQUESTDATA>');

    // 1. B2B Sales Vouchers
    for (final row in report.b2bRows) {
      _writeSalesVoucherXml(
        buf,
        date: row.billDate,
        voucherNo: row.invoiceNumber,
        partyName: row.customerName,
        partyGstin: row.customerGstin,
        placeOfSupply: row.placeOfSupply,
        taxable: row.taxableValue,
        cgst: row.cgst,
        sgst: row.sgst,
        igst: row.igst,
        cess: row.cessOrOther,
        total: row.invoiceValue,
        narration: 'B2B GST Sales - ${row.invoiceNumber}',
      );
    }

    // 2. B2CS Summary Sales Vouchers
    for (var i = 0; i < report.b2csRows.length; i++) {
      final row = report.b2csRows[i];
      _writeSalesVoucherXml(
        buf,
        date: report.period.end,
        voucherNo: 'B2CS-${report.period.fp}-${i + 1}',
        partyName: 'Cash / Walk-in Customers',
        partyGstin: '',
        placeOfSupply: row.placeOfSupply,
        taxable: row.taxableValue,
        cgst: row.cgst,
        sgst: row.sgst,
        igst: row.igst,
        cess: row.cessOrOther,
        total: row.invoiceValue,
        narration:
            'B2CS Consolidated (${row.invoiceCount} invoices @ ${row.rate.toStringAsFixed(0)}%)',
      );
    }

    // 3. Sales Return Credit Notes
    for (final row in report.cdnRows) {
      _writeCreditNoteVoucherXml(buf, row);
    }

    // 4. Purchase Vouchers (ITC)
    for (final row in report.purchaseRows) {
      _writePurchaseVoucherXml(buf, row);
    }

    buf.writeln('      </REQUESTDATA>');
    buf.writeln('    </IMPORTDATA>');
    buf.writeln('  </BODY>');
    buf.writeln('</ENVELOPE>');
    return buf.toString();
  }

  static void _writeSalesVoucherXml(
    StringBuffer buf, {
    required DateTime date,
    required String voucherNo,
    required String partyName,
    required String partyGstin,
    required String placeOfSupply,
    required double taxable,
    required double cgst,
    required double sgst,
    required double igst,
    required double cess,
    required double total,
    required String narration,
  }) {
    final d = _tallyDate(date);
    final creditSum = taxable + cgst + sgst + igst + cess;
    final debitTotal = creditSum > 0 ? creditSum : total;

    buf.writeln('        <TALLYMESSAGE xmlns:UDF="TallyUDF">');
    buf.writeln('          <VOUCHER VCHTYPE="Sales" ACTION="Create">');
    buf.writeln('            <DATE>$d</DATE>');
    buf.writeln('            <VOUCHERTYPENAME>Sales</VOUCHERTYPENAME>');
    buf.writeln('            <VOUCHERNUMBER>${_xmlEsc(voucherNo)}</VOUCHERNUMBER>');
    buf.writeln('            <PARTYLEDGERNAME>${_xmlEsc(partyName)}</PARTYLEDGERNAME>');
    if (partyGstin.isNotEmpty) {
      buf.writeln('            <PARTYGSTIN>${_xmlEsc(partyGstin)}</PARTYGSTIN>');
    }
    buf.writeln('            <PLACEOFSUPPLY>${_xmlEsc(placeOfSupply)}</PLACEOFSUPPLY>');
    buf.writeln('            <NARRATION>${_xmlEsc(narration)}</NARRATION>');
    _writeLedgerEntry(buf, partyName, -debitTotal, isDeemedPositive: true);
    _writeLedgerEntry(buf, 'Sales', taxable, isDeemedPositive: false);
    if (cgst > 0.005) {
      _writeLedgerEntry(buf, 'Output CGST', cgst, isDeemedPositive: false);
    }
    if (sgst > 0.005) {
      _writeLedgerEntry(buf, 'Output SGST', sgst, isDeemedPositive: false);
    }
    if (igst > 0.005) {
      _writeLedgerEntry(buf, 'Output IGST', igst, isDeemedPositive: false);
    }
    if (cess > 0.005) {
      _writeLedgerEntry(buf, 'Output Cess', cess, isDeemedPositive: false);
    }
    buf.writeln('          </VOUCHER>');
    buf.writeln('        </TALLYMESSAGE>');
  }

  static void _writeCreditNoteVoucherXml(StringBuffer buf, Gstr1CdnRow row) {
    final d = _tallyDate(row.noteDate);
    final sum = row.taxableValue + row.cgst + row.sgst + row.igst + row.cessOrOther;
    final partyCredit = sum > 0 ? sum : row.noteValue;

    buf.writeln('        <TALLYMESSAGE xmlns:UDF="TallyUDF">');
    buf.writeln('          <VOUCHER VCHTYPE="Credit Note" ACTION="Create">');
    buf.writeln('            <DATE>$d</DATE>');
    buf.writeln('            <VOUCHERTYPENAME>Credit Note</VOUCHERTYPENAME>');
    buf.writeln('            <VOUCHERNUMBER>CN-${_xmlEsc(row.invoiceNumber)}</VOUCHERNUMBER>');
    buf.writeln('            <PARTYLEDGERNAME>${_xmlEsc(row.customerName)}</PARTYLEDGERNAME>');
    if (row.customerGstin != null && row.customerGstin!.isNotEmpty) {
      buf.writeln('            <PARTYGSTIN>${_xmlEsc(row.customerGstin!)}</PARTYGSTIN>');
    }
    buf.writeln('            <NARRATION>Sales Return against ${_xmlEsc(row.invoiceNumber)}</NARRATION>');
    _writeLedgerEntry(buf, row.customerName, partyCredit, isDeemedPositive: false);
    _writeLedgerEntry(buf, 'Sales Return', -row.taxableValue, isDeemedPositive: true);
    if (row.cgst > 0.005) {
      _writeLedgerEntry(buf, 'Output CGST', -row.cgst, isDeemedPositive: true);
    }
    if (row.sgst > 0.005) {
      _writeLedgerEntry(buf, 'Output SGST', -row.sgst, isDeemedPositive: true);
    }
    if (row.igst > 0.005) {
      _writeLedgerEntry(buf, 'Output IGST', -row.igst, isDeemedPositive: true);
    }
    if (row.cessOrOther > 0.005) {
      _writeLedgerEntry(buf, 'Output Cess', -row.cessOrOther, isDeemedPositive: true);
    }
    buf.writeln('          </VOUCHER>');
    buf.writeln('        </TALLYMESSAGE>');
  }

  static void _writePurchaseVoucherXml(StringBuffer buf, Gstr2PurchaseRow row) {
    final d = _tallyDate(row.purchaseDate);
    final debitSum = row.taxableValue + row.cgst + row.sgst + row.igst + row.cessOrOther;
    final partyCredit = debitSum > 0 ? debitSum : row.invoiceValue;

    buf.writeln('        <TALLYMESSAGE xmlns:UDF="TallyUDF">');
    buf.writeln('          <VOUCHER VCHTYPE="Purchase" ACTION="Create">');
    buf.writeln('            <DATE>$d</DATE>');
    buf.writeln('            <VOUCHERTYPENAME>Purchase</VOUCHERTYPENAME>');
    buf.writeln('            <VOUCHERNUMBER>PUR-${_xmlEsc(row.purchaseId)}</VOUCHERNUMBER>');
    buf.writeln('            <PARTYLEDGERNAME>${_xmlEsc(row.supplierName)}</PARTYLEDGERNAME>');
    if (row.supplierGstin != null && row.supplierGstin!.isNotEmpty) {
      buf.writeln('            <PARTYGSTIN>${_xmlEsc(row.supplierGstin!)}</PARTYGSTIN>');
    }
    buf.writeln('            <NARRATION>Purchase ITC - ${_xmlEsc(row.productName)}</NARRATION>');
    _writeLedgerEntry(buf, row.supplierName, partyCredit, isDeemedPositive: false);
    _writeLedgerEntry(buf, 'Purchase', -row.taxableValue, isDeemedPositive: true);
    if (row.cgst > 0.005) {
      _writeLedgerEntry(buf, 'Input CGST', -row.cgst, isDeemedPositive: true);
    }
    if (row.sgst > 0.005) {
      _writeLedgerEntry(buf, 'Input SGST', -row.sgst, isDeemedPositive: true);
    }
    if (row.igst > 0.005) {
      _writeLedgerEntry(buf, 'Input IGST', -row.igst, isDeemedPositive: true);
    }
    if (row.cessOrOther > 0.005) {
      _writeLedgerEntry(buf, 'Input Cess', -row.cessOrOther, isDeemedPositive: true);
    }
    buf.writeln('          </VOUCHER>');
    buf.writeln('        </TALLYMESSAGE>');
  }

  static void _writeLedgerEntry(
    StringBuffer buf,
    String ledgerName,
    double amount, {
    required bool isDeemedPositive,
  }) {
    buf.writeln('            <ALLLEDGERENTRIES.LIST>');
    buf.writeln('              <LEDGERNAME>${_xmlEsc(ledgerName)}</LEDGERNAME>');
    buf.writeln('              <ISDEEMEDPOSITIVE>${isDeemedPositive ? 'Yes' : 'No'}</ISDEEMEDPOSITIVE>');
    buf.writeln('              <AMOUNT>${amount.toStringAsFixed(2)}</AMOUNT>');
    buf.writeln('            </ALLLEDGERENTRIES.LIST>');
  }

  /// Generates UTF-8 BOM CSV for TallyPrime 4.0 Excel Import / Suvit / CA tools.
  static String buildTallyCsv(GstSummaryReport report) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln(
      _csvRow([
        'Date',
        'Voucher Type',
        'Voucher No',
        'Party Name',
        'Party GSTIN',
        'Place of Supply',
        'Taxable Value',
        'CGST',
        'SGST',
        'IGST',
        'Total',
        'Narration',
      ]),
    );

    for (final r in report.b2bRows) {
      buf.writeln(
        _csvRow([
          _isoDate(r.billDate),
          'Sales',
          r.invoiceNumber,
          r.customerName,
          r.customerGstin,
          r.placeOfSupply,
          _n(r.taxableValue),
          _n(r.cgst),
          _n(r.sgst),
          _n(r.igst),
          _n(r.invoiceValue),
          'B2B GST Sales',
        ]),
      );
    }
    for (var i = 0; i < report.b2csRows.length; i++) {
      final r = report.b2csRows[i];
      buf.writeln(
        _csvRow([
          _isoDate(report.period.end),
          'Sales',
          'B2CS-${report.period.fp}-${i + 1}',
          'Cash / Walk-in Customers',
          '',
          r.placeOfSupply,
          _n(r.taxableValue),
          _n(r.cgst),
          _n(r.sgst),
          _n(r.igst),
          _n(r.invoiceValue),
          'B2CS (${r.invoiceCount} invoices @ ${r.rate.toStringAsFixed(0)}%)',
        ]),
      );
    }
    for (final r in report.cdnRows) {
      buf.writeln(
        _csvRow([
          _isoDate(r.noteDate),
          'Credit Note',
          'CN-${r.invoiceNumber}',
          r.customerName,
          r.customerGstin ?? '',
          r.placeOfSupply,
          _n(r.taxableValue),
          _n(r.cgst),
          _n(r.sgst),
          _n(r.igst),
          _n(r.noteValue),
          'Sales Return against ${r.invoiceNumber}',
        ]),
      );
    }
    for (final r in report.purchaseRows) {
      buf.writeln(
        _csvRow([
          _isoDate(r.purchaseDate),
          'Purchase',
          'PUR-${r.purchaseId}',
          r.supplierName,
          r.supplierGstin ?? '',
          '',
          _n(r.taxableValue),
          _n(r.cgst),
          _n(r.sgst),
          _n(r.igst),
          _n(r.invoiceValue),
          'Purchase ITC - ${r.productName}',
        ]),
      );
    }
    return buf.toString();
  }

  /// Generates official GST Portal Offline Tool compatible GSTR-1 JSON.
  static String buildGstr1Json(GstSummaryReport report) {
    // Group B2B by customer GSTIN (ctin)
    final b2bByGstin = <String, List<Map<String, dynamic>>>{};
    for (final r in report.b2bRows) {
      final inv = {
        'inum': r.invoiceNumber,
        'idt': _ddMmYyyy(r.billDate),
        'val': _round2(r.invoiceValue),
        'pos': r.placeOfSupply,
        'rchrg': 'N',
        'inv_typ': 'R',
        'itms': [
          {
            'num': 1,
            'itm_det': {
              'rt': _round2(r.effectiveRate),
              'txval': _round2(r.taxableValue),
              if (r.isInterstate)
                'iamt': _round2(r.igst)
              else ...{
                'camt': _round2(r.cgst),
                'samt': _round2(r.sgst),
              },
              'csamt': _round2(r.cessOrOther),
            },
          },
        ],
      };
      b2bByGstin.putIfAbsent(r.customerGstin, () => []).add(inv);
    }

    final b2bList = b2bByGstin.entries
        .map((e) => {'ctin': e.key, 'inv': e.value})
        .toList();

    final b2csList = report.b2csRows
        .map(
          (r) => {
            'sply_ty': r.supplyType,
            'pos': r.placeOfSupply,
            'typ': 'OE',
            'rt': _round2(r.rate),
            'txval': _round2(r.taxableValue),
            if (r.isInterstate)
              'iamt': _round2(r.igst)
            else ...{
              'camt': _round2(r.cgst),
              'samt': _round2(r.sgst),
            },
            'csamt': _round2(r.cessOrOther),
          },
        )
        .toList();

    final cdnrByGstin = <String, List<Map<String, dynamic>>>{};
    final cdnurList = <Map<String, dynamic>>[];
    for (final r in report.cdnRows) {
      final nt = {
        'ntty': 'C',
        'nt_num': 'CN-${r.invoiceNumber}',
        'nt_dt': _ddMmYyyy(r.noteDate),
        'val': _round2(r.noteValue),
        'pos': r.placeOfSupply,
        'rchrg': 'N',
        'inv_typ': 'R',
        'itms': [
          {
            'num': 1,
            'itm_det': {
              'rt': _round2(r.effectiveRate),
              'txval': _round2(r.taxableValue),
              if (r.isInterstate)
                'iamt': _round2(r.igst)
              else ...{
                'camt': _round2(r.cgst),
                'samt': _round2(r.sgst),
              },
              'csamt': _round2(r.cessOrOther),
            },
          },
        ],
      };
      if (r.isRegistered && r.customerGstin != null) {
        cdnrByGstin.putIfAbsent(r.customerGstin!, () => []).add(nt);
      } else {
        cdnurList.add(nt);
      }
    }

    final cdnrList = cdnrByGstin.entries
        .map((e) => {'ctin': e.key, 'nt': e.value})
        .toList();

    final hsnData = <Map<String, dynamic>>[];
    for (var i = 0; i < report.hsnRows.length; i++) {
      final h = report.hsnRows[i];
      hsnData.add({
        'num': i + 1,
        'hsn_sc': h.hsnCode,
        'desc': h.description,
        'uqc': h.uqc,
        'qty': _round2(h.totalQuantity),
        'val': _round2(h.totalValue),
        'txval': _round2(h.taxableValue),
        'iamt': _round2(h.igst),
        'camt': _round2(h.cgst),
        'samt': _round2(h.sgst),
        'csamt': _round2(h.cessOrOther),
      });
    }

    final payload = {
      'gstin': report.shopGstin ?? '',
      'fp': report.period.fp,
      'gt': 0.0,
      'cur_gt': 0.0,
      'b2b': b2bList,
      'b2cs': b2csList,
      'cdnr': cdnrList,
      if (cdnurList.isNotEmpty) 'cdnur': cdnurList,
      'hsn': {'data': hsnData},
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static _TallyReportAggregates _computeAggregates(GstSummaryReport report) {
    double b2bTaxable = 0, b2bCgst = 0, b2bSgst = 0, b2bIgst = 0, b2bTotal = 0;
    for (final r in report.b2bRows) {
      b2bTaxable += r.taxableValue;
      b2bCgst += r.cgst;
      b2bSgst += r.sgst;
      b2bIgst += r.igst;
      b2bTotal += r.invoiceValue;
    }

    int b2clCount = 0, b2csCount = 0;
    double b2clTaxable = 0, b2clCgst = 0, b2clSgst = 0, b2clIgst = 0, b2clTotal = 0;
    double b2csTaxable = 0, b2csCgst = 0, b2csSgst = 0, b2csIgst = 0, b2csTotal = 0;
    for (final r in report.b2csRows) {
      if (r.isB2cl) {
        b2clCount += r.invoiceCount;
        b2clTaxable += r.taxableValue;
        b2clCgst += r.cgst;
        b2clSgst += r.sgst;
        b2clIgst += r.igst;
        b2clTotal += r.invoiceValue;
      } else {
        b2csCount += r.invoiceCount;
        b2csTaxable += r.taxableValue;
        b2csCgst += r.cgst;
        b2csSgst += r.sgst;
        b2csIgst += r.igst;
        b2csTotal += r.invoiceValue;
      }
    }

    int cdnrCount = 0, cdnurCount = 0;
    double cdnrTaxable = 0, cdnrCgst = 0, cdnrSgst = 0, cdnrIgst = 0, cdnrTotal = 0;
    double cdnurTaxable = 0, cdnurCgst = 0, cdnurSgst = 0, cdnurIgst = 0, cdnurTotal = 0;
    for (final c in report.cdnRows) {
      if (c.isRegistered) {
        cdnrCount++;
        cdnrTaxable += c.taxableValue;
        cdnrCgst += c.cgst;
        cdnrSgst += c.sgst;
        cdnrIgst += c.igst;
        cdnrTotal += c.noteValue;
      } else {
        cdnurCount++;
        cdnurTaxable += c.taxableValue;
        cdnurCgst += c.cgst;
        cdnurSgst += c.sgst;
        cdnurIgst += c.igst;
        cdnurTotal += c.noteValue;
      }
    }

    int verifiedItcCount = 0, unverifiedItcCount = 0;
    double verifiedTaxable = 0, verifiedCgst = 0, verifiedSgst = 0, verifiedIgst = 0, verifiedTax = 0;
    double unverifiedTaxable = 0, unverifiedCgst = 0, unverifiedSgst = 0, unverifiedIgst = 0, unverifiedTax = 0;
    for (final p in report.purchaseRows) {
      // Claim ITC = No stays on the purchase register but never in Eligible ITC.
      if (!p.claimItc) continue;
      final hasValidGstin = GstUtils.isValidGstinFormat(p.supplierGstin);
      if (hasValidGstin) {
        verifiedItcCount++;
        verifiedTaxable += p.taxableValue;
        verifiedCgst += p.cgst;
        verifiedSgst += p.sgst;
        verifiedIgst += p.igst;
        verifiedTax += p.totalTax;
      } else {
        unverifiedItcCount++;
        unverifiedTaxable += p.taxableValue;
        unverifiedCgst += p.cgst;
        unverifiedSgst += p.sgst;
        unverifiedIgst += p.igst;
        unverifiedTax += p.totalTax;
      }
    }

    return _TallyReportAggregates(
      b2bCount: report.b2bRows.length,
      b2bTaxable: b2bTaxable,
      b2bCgst: b2bCgst,
      b2bSgst: b2bSgst,
      b2bIgst: b2bIgst,
      b2bTotal: b2bTotal,
      b2clCount: b2clCount,
      b2clTaxable: b2clTaxable,
      b2clCgst: b2clCgst,
      b2clSgst: b2clSgst,
      b2clIgst: b2clIgst,
      b2clTotal: b2clTotal,
      b2csCount: b2csCount,
      b2csTaxable: b2csTaxable,
      b2csCgst: b2csCgst,
      b2csSgst: b2csSgst,
      b2csIgst: b2csIgst,
      b2csTotal: b2csTotal,
      cdnrCount: cdnrCount,
      cdnrTaxable: cdnrTaxable,
      cdnrCgst: cdnrCgst,
      cdnrSgst: cdnrSgst,
      cdnrIgst: cdnrIgst,
      cdnrTotal: cdnrTotal,
      cdnurCount: cdnurCount,
      cdnurTaxable: cdnurTaxable,
      cdnurCgst: cdnurCgst,
      cdnurSgst: cdnurSgst,
      cdnurIgst: cdnurIgst,
      cdnurTotal: cdnurTotal,
      verifiedItcCount: verifiedItcCount,
      verifiedTaxable: verifiedTaxable,
      verifiedCgst: verifiedCgst,
      verifiedSgst: verifiedSgst,
      verifiedIgst: verifiedIgst,
      verifiedTax: verifiedTax,
      unverifiedItcCount: unverifiedItcCount,
      unverifiedTaxable: unverifiedTaxable,
      unverifiedCgst: unverifiedCgst,
      unverifiedSgst: unverifiedSgst,
      unverifiedIgst: unverifiedIgst,
      unverifiedTax: unverifiedTax,
    );
  }

  /// Generates multi-section UTF-8 BOM Tally-style 10-Section CA Summary CSV.
  static String buildCaSummaryCsv(GstSummaryReport report) {
    final agg = _computeAggregates(report);
    final buf = StringBuffer('\uFEFF');
    buf.writeln(_csvRow(['Tally-Style GST Compliance Report', report.shopName]));
    buf.writeln(_csvRow(['Shop GSTIN', report.shopGstin ?? 'Not Set']));
    buf.writeln(_csvRow(['Period', report.period.label, 'FP', report.period.fp]));
    buf.writeln();

    // 1. GST Summary Report
    buf.writeln(_csvRow(['1. GST SUMMARY REPORT']));
    buf.writeln(_csvRow(['Particulars', 'Records', 'Taxable Value', 'Total Tax', 'Invoice Total']));
    buf.writeln(_csvRow([
      'Gross Outward Supplies (Sales)',
      '${report.gstSalesInvoices}',
      _n(report.grossOutputTotals.taxable),
      _n(report.grossOutputTotals.totalTax),
      _n(report.grossOutputTotals.invoiceTotal),
    ]));
    buf.writeln(_csvRow([
      'Less: Credit Notes (Sales Returns)',
      '${report.cdnRows.length}',
      _n(report.returnsTotals.taxable),
      _n(report.returnsTotals.totalTax),
      _n(report.returnsTotals.invoiceTotal),
    ]));
    buf.writeln(_csvRow([
      'Net Outward Supplies (Output GST)',
      '${report.gstSalesInvoices}',
      _n(report.outputTotals.taxable),
      _n(report.outputTotals.totalTax),
      _n(report.outputTotals.invoiceTotal),
    ]));
    buf.writeln(_csvRow([
      'Inward Supplies (Purchases / Eligible ITC)',
      '${report.gstPurchaseEntries}',
      _n(report.itcTotals.taxable),
      _n(report.itcTotals.totalTax),
      _n(report.itcTotals.invoiceTotal),
    ]));
    buf.writeln(_csvRow([
      report.netPayable.hasNetPayable
          ? 'Estimated Net GST Payable'
          : 'Estimated ITC Credit Carry-Forward',
      'Rule 88A set-off',
      '',
      _n(report.netPayable.hasNetPayable
          ? report.netPayable.totalPayable
          : report.netPayable.totalCreditCarryForward),
      '',
    ]));
    buf.writeln();

    // 2. Sales Register (Outward Supplies)
    buf.writeln(_csvRow(['2. SALES REGISTER (OUTWARD SUPPLIES) - GSTR-1 B2B INVOICES (${report.b2bRows.length})']));
    buf.writeln(_csvRow([
      'Date',
      'Invoice',
      'Customer',
      'GSTIN',
      'POS',
      'Rate %',
      'Taxable',
      'CGST',
      'SGST',
      'IGST',
      'Total',
    ]));
    for (final r in report.b2bRows) {
      buf.writeln(_csvRow([
        _isoDate(r.billDate),
        r.invoiceNumber,
        r.customerName,
        r.customerGstin,
        r.placeOfSupply,
        _n(r.effectiveRate),
        _n(r.taxableValue),
        _n(r.cgst),
        _n(r.sgst),
        _n(r.igst),
        _n(r.invoiceValue),
      ]));
    }
    buf.writeln();
    buf.writeln(_csvRow(['GSTR-1 B2CS SUMMARY (${report.b2csRows.length})']));
    buf.writeln(_csvRow(['POS', 'Supply', 'Rate %', 'Invoices', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total']));
    for (final r in report.b2csRows) {
      buf.writeln(_csvRow([
        r.placeOfSupply,
        r.supplyType,
        _n(r.rate),
        '${r.invoiceCount}',
        _n(r.taxableValue),
        _n(r.cgst),
        _n(r.sgst),
        _n(r.igst),
        _n(r.invoiceValue),
      ]));
    }
    buf.writeln();

    // 3. Purchase Register (Inward Supplies)
    buf.writeln(_csvRow(['3. PURCHASE REGISTER (INWARD SUPPLIES) - GSTR-2 PURCHASE ITC REGISTER (${report.purchaseRows.length})']));
    buf.writeln(_csvRow([
      'Date',
      'Supplier',
      'Supplier GSTIN',
      'Product',
      'HSN',
      'Mode',
      'Taxable',
      'CGST',
      'SGST',
      'IGST',
      'Total',
    ]));
    for (final p in report.purchaseRows) {
      buf.writeln(_csvRow([
        _isoDate(p.purchaseDate),
        p.supplierName,
        p.supplierGstin ?? '',
        p.productName,
        p.hsnCode ?? '',
        p.isTaxInclusive ? 'Incl' : 'Excl',
        _n(p.taxableValue),
        _n(p.cgst),
        _n(p.sgst),
        _n(p.igst),
        _n(p.invoiceValue),
      ]));
    }
    buf.writeln();

    // 4. GSTR-1 Summary
    buf.writeln(_csvRow(['4. GSTR-1 SUMMARY']));
    buf.writeln(_csvRow(['Table / Section', 'Vouchers', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Value']));
    buf.writeln(_csvRow(['4A/4B - B2B Invoices', '${agg.b2bCount}', _n(agg.b2bTaxable), _n(agg.b2bCgst), _n(agg.b2bSgst), _n(agg.b2bIgst), _n(agg.b2bTotal)]));
    buf.writeln(_csvRow(['5A - B2C (Large) Invoices', '${agg.b2clCount}', _n(agg.b2clTaxable), _n(agg.b2clCgst), _n(agg.b2clSgst), _n(agg.b2clIgst), _n(agg.b2clTotal)]));
    buf.writeln(_csvRow(['7 - B2C (Small) Invoices', '${agg.b2csCount}', _n(agg.b2csTaxable), _n(agg.b2csCgst), _n(agg.b2csSgst), _n(agg.b2csIgst), _n(agg.b2csTotal)]));
    buf.writeln(_csvRow(['9B - Credit/Debit Notes (Registered)', '${agg.cdnrCount}', _n(-agg.cdnrTaxable), _n(-agg.cdnrCgst), _n(-agg.cdnrSgst), _n(-agg.cdnrIgst), _n(-agg.cdnrTotal)]));
    buf.writeln(_csvRow(['9B - Credit/Debit Notes (Unregistered)', '${agg.cdnurCount}', _n(-agg.cdnurTaxable), _n(-agg.cdnurCgst), _n(-agg.cdnurSgst), _n(-agg.cdnurIgst), _n(-agg.cdnurTotal)]));
    buf.writeln(_csvRow(['Total Outward Supplies (Net)', '${report.gstSalesInvoices}', _n(report.outputTotals.taxable), _n(report.outputTotals.cgst), _n(report.outputTotals.sgst), _n(report.outputTotals.igst), _n(report.outputTotals.invoiceTotal)]));
    buf.writeln();

    // 5. GSTR-3B Summary
    buf.writeln(_csvRow(['5. GSTR-3B SUMMARY']));
    buf.writeln(_csvRow(['Head', 'Taxable', 'CGST', 'SGST', 'IGST', 'Cess', 'Total Tax']));
    buf.writeln(_csvRow([
      '3.1(a) Outward Taxable Supplies (Net)',
      _n(report.outputTotals.taxable),
      _n(report.outputTotals.cgst),
      _n(report.outputTotals.sgst),
      _n(report.outputTotals.igst),
      _n(report.outputTotals.cessOrOther),
      _n(report.outputTotals.totalTax),
    ]));
    buf.writeln(_csvRow([
      '4(A)(5) Eligible ITC (Purchases)',
      _n(report.itcTotals.taxable),
      _n(report.itcTotals.cgst),
      _n(report.itcTotals.sgst),
      _n(report.itcTotals.igst),
      _n(report.itcTotals.cessOrOther),
      _n(report.itcTotals.totalTax),
    ]));
    buf.writeln(_csvRow([
      '6.1 Net GST Payable (after IGST set-off)',
      '',
      _n(report.netPayable.cgstPayable),
      _n(report.netPayable.sgstPayable),
      _n(report.netPayable.igstPayable),
      _n(report.netPayable.cessPayable),
      _n(report.netPayable.totalPayable),
    ]));
    buf.writeln();

    // 6. HSN/SAC-wise Summary
    buf.writeln(_csvRow(['6. HSN/SAC-WISE SUMMARY (${report.hsnRows.length})']));
    buf.writeln(_csvRow(['HSN', 'Description', 'UQC', 'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total']));
    for (final h in report.hsnRows) {
      buf.writeln(_csvRow([
        h.hsnCode,
        h.description,
        h.uqc,
        _n(h.totalQuantity),
        _n(h.taxableValue),
        _n(h.cgst),
        _n(h.sgst),
        _n(h.igst),
        _n(h.totalValue),
      ]));
    }
    buf.writeln();

    // 7. Input Tax Credit (ITC) Report
    buf.writeln(_csvRow(['7. INPUT TAX CREDIT (ITC) REPORT']));
    buf.writeln(_csvRow(['Category', 'Vouchers', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total ITC']));
    buf.writeln(_csvRow(['Eligible ITC (Valid Supplier GSTIN)', '${agg.verifiedItcCount}', _n(agg.verifiedTaxable), _n(agg.verifiedCgst), _n(agg.verifiedSgst), _n(agg.verifiedIgst), _n(agg.verifiedTax)]));
    buf.writeln(_csvRow(['Needs Verification (Missing/Invalid GSTIN)', '${agg.unverifiedItcCount}', _n(agg.unverifiedTaxable), _n(agg.unverifiedCgst), _n(agg.unverifiedSgst), _n(agg.unverifiedIgst), _n(agg.unverifiedTax)]));
    buf.writeln(_csvRow(['Total ITC as per Books', '${report.purchaseRows.length}', _n(report.itcTotals.taxable), _n(report.itcTotals.cgst), _n(report.itcTotals.sgst), _n(report.itcTotals.igst), _n(report.itcTotals.totalTax)]));
    buf.writeln();

    // 8. GST Reconciliation Report
    buf.writeln(_csvRow(['8. GST RECONCILIATION REPORT']));
    buf.writeln(_csvRow(['Check / Metric', 'Books Value', 'Status / Remarks']));
    buf.writeln(_csvRow(['Output Tax (Gross Sales - Returns = GSTR-3B 3.1)', _n(report.outputTotals.totalTax), 'Reconciled (Gross ${_n(report.grossOutputTotals.totalTax)} - Returns ${_n(report.returnsTotals.totalTax)})']));
    buf.writeln(_csvRow(['Purchase ITC GSTIN Verified (for GSTR-2B Match)', _n(agg.verifiedTax), '${agg.verifiedItcCount}/${report.purchaseRows.length} entries have valid GSTIN']));
    if (report.auditIssues.isEmpty) {
      buf.writeln(_csvRow(['Pre-Filing Audit Readiness', '0 Issues', 'All checks passed - Ready for CA filing']));
    } else {
      for (final issue in report.auditIssues) {
        buf.writeln(_csvRow([issue.title, issue.severity.name.toUpperCase(), issue.detail]));
      }
    }
    buf.writeln();

    // 9. Credit/Debit Note Register
    buf.writeln(_csvRow(['9. CREDIT/DEBIT NOTE REGISTER (${report.cdnRows.length})']));
    buf.writeln(_csvRow(['Note Date', 'Note No', 'Party Name', 'Type', 'GSTIN', 'Taxable', 'CGST', 'SGST', 'IGST', 'Note Value']));
    for (final c in report.cdnRows) {
      buf.writeln(_csvRow([
        _isoDate(c.noteDate),
        'CN-${c.invoiceNumber}',
        c.customerName,
        c.isRegistered ? 'CDNR' : 'CDNUR',
        c.customerGstin ?? '',
        _n(c.taxableValue),
        _n(c.cgst),
        _n(c.sgst),
        _n(c.igst),
        _n(c.noteValue),
      ]));
    }
    buf.writeln();

    // 10. GST Tax Liability Report
    buf.writeln(_csvRow(['10. GST TAX LIABILITY REPORT']));
    buf.writeln(_csvRow(['Tax Head', 'Output Liability', 'Eligible ITC', 'Net Cash Payable', 'Credit Carry-Forward']));
    buf.writeln(_csvRow(['CGST', _n(report.outputTotals.cgst), _n(report.itcTotals.cgst), _n(report.netPayable.cgstPayable), _n(report.netPayable.cgstCreditCarryForward)]));
    buf.writeln(_csvRow(['SGST', _n(report.outputTotals.sgst), _n(report.itcTotals.sgst), _n(report.netPayable.sgstPayable), _n(report.netPayable.sgstCreditCarryForward)]));
    buf.writeln(_csvRow(['IGST', _n(report.outputTotals.igst), _n(report.itcTotals.igst), _n(report.netPayable.igstPayable), _n(report.netPayable.igstCreditCarryForward)]));
    buf.writeln(_csvRow(['Total', _n(report.outputTotals.totalTax), _n(report.itcTotals.totalTax), _n(report.netPayable.totalPayable), _n(report.netPayable.totalCreditCarryForward)]));

    return buf.toString();
  }

  /// "GST Report - Shop Summary" PDF (cash payable, ITC, profit, salary,
  /// set-off and registers) from the Tally report engine.
  static Future<Uint8List> buildTallyShopSummaryPdf(
    GstTallyReport report, {
    pw.Font? rupeeFont,
  }) =>
      GstTallyPdfBuilder.build(report, rupeeFont: rupeeFont);

  /// Same shop-summary content as [buildTallyShopSummaryPdf], as UTF-8 BOM CSV
  /// (sections 1–6 + sales/purchase/expense/salary registers).
  static String buildTallyShopSummaryCsv(GstTallyReport report) =>
      GstTallyCsvBuilder.build(report);

  /// Generates a complete Tally-style 10-Section A4 PDF Compliance Report for CAs.
  static Future<Uint8List> buildPdf(GstSummaryReport report) async {
    final agg = _computeAggregates(report);
    await ReportBrandingFooter.ensureLogoLoaded();
    final doc = pw.Document();

    final titleStyle = pw.TextStyle(
      fontSize: 15,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.teal900,
    );
    final sectionStyle = pw.TextStyle(
      fontSize: 10.5,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.teal900,
    );
    final subSectionStyle = pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blueGrey800,
    );
    const smallStyle = pw.TextStyle(fontSize: 8, color: PdfColors.grey700);
    final tableHeaderStyle = pw.TextStyle(
      fontSize: 7.8,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.white,
    );
    const tableCellStyle = pw.TextStyle(fontSize: 7.5);
    const headerDec = pw.BoxDecoration(color: PdfColors.teal900);
    const subHeaderDec = pw.BoxDecoration(color: PdfColors.blueGrey800);

    final shopLabel = report.shopName.isEmpty
        ? 'GST Compliance Report'
        : report.shopName;
    final indic = await IndicPdfTable.warm(
      const [],
      extraTexts: [
        shopLabel,
        report.shopName,
        for (final r in report.b2bRows) r.customerName,
        for (final p in report.purchaseRows) p.supplierName,
        for (final c in report.cdnRows) c.customerName,
      ],
      headerFontSize: 7.8,
      cellFontSize: 7.5,
      fontSizes: const [8, 9, 10.5, 15],
    );

    pw.Widget sectionHeading(String title) => pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(top: 12, bottom: 5),
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey200,
            border: pw.Border(
              left: pw.BorderSide(color: PdfColors.teal900, width: 3),
            ),
          ),
          child: pw.Text(title, style: sectionStyle),
        );

    pw.Widget nilNotice(String msg) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: pw.Text(msg, style: smallStyle),
        );

    pw.Widget indicTable({
      required List<String> headers,
      required List<List<String>> data,
      pw.TextStyle? headerStyle,
      pw.BoxDecoration? headerDecoration,
      pw.TextStyle? cellStyle,
      Map<int, pw.Alignment>? cellAlignments,
    }) =>
        IndicPdfTable.fromTextArray(
          cache: indic,
          headers: headers,
          data: data,
          headerStyle: headerStyle ?? tableHeaderStyle,
          headerDecoration: headerDecoration ?? headerDec,
          cellStyle: cellStyle ?? tableCellStyle,
          cellAlignments: cellAlignments,
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(22, 22, 22, 28),
        header: (ctx) => ReportBrandingFooter.withTopRightMark(
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 6),
            margin: const pw.EdgeInsets.only(bottom: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.teal900, width: 1),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    indic.text(
                      shopLabel,
                      style: titleStyle,
                      asciiSafe: IndicPdfTable.pdfSafe,
                    ),
                    pw.Text(
                      'GSTIN: ${report.shopGstin?.isNotEmpty == true ? report.shopGstin : 'Not Configured'}',
                      style: smallStyle,
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('GST COMPLIANCE REPORT (TALLY FORMAT)', style: subSectionStyle),
                    pw.Text(
                      'Period: ${report.period.label}  |  FP: ${report.period.fp}',
                      style: smallStyle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        footer: (ctx) => ReportBrandingFooter.below(
          pw.Container(
            padding: const pw.EdgeInsets.only(top: 5),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                indic.text(
                  'Generated for CA Review  •  ${report.shopName}  •  FP ${report.period.fp}',
                  style: smallStyle,
                  asciiSafe: IndicPdfTable.pdfSafe,
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: smallStyle,
                ),
              ],
            ),
          ),
        ),
        build: (ctx) => [
          // 1. GST Summary Report
          sectionHeading('1. GST Summary Report'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: headerDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.center,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            headers: ['Particulars', 'Records', 'Taxable (Rs.)', 'GST (Rs.)', 'Total (Rs.)'],
            data: [
              [
                'Gross Outward Supplies (Sales)',
                '${report.gstSalesInvoices}',
                _n(report.grossOutputTotals.taxable),
                _n(report.grossOutputTotals.totalTax),
                _n(report.grossOutputTotals.invoiceTotal),
              ],
              [
                'Less: Sales Returns / Credit Notes',
                '${report.cdnRows.length}',
                _n(report.returnsTotals.taxable),
                _n(report.returnsTotals.totalTax),
                _n(report.returnsTotals.invoiceTotal),
              ],
              [
                'Net Outward Supplies (Output GST)',
                '${report.gstSalesInvoices}',
                _n(report.outputTotals.taxable),
                _n(report.outputTotals.totalTax),
                _n(report.outputTotals.invoiceTotal),
              ],
              [
                'Inward Supplies (Purchases / ITC)',
                '${report.gstPurchaseEntries}',
                _n(report.itcTotals.taxable),
                _n(report.itcTotals.totalTax),
                _n(report.itcTotals.invoiceTotal),
              ],
              [
                report.netPayable.hasNetPayable
                    ? 'Estimated Net GST Payable'
                    : 'Estimated ITC Credit Carry-Forward',
                'Rule 88A',
                '-',
                _n(
                  report.netPayable.hasNetPayable
                      ? report.netPayable.totalPayable
                      : report.netPayable.totalCreditCarryForward,
                ),
                '-',
              ],
            ],
          ),

          // 2. Sales Register (Outward Supplies)
          sectionHeading('2. Sales Register (Outward Supplies)'),
          if (report.b2bRows.isEmpty && report.b2csRows.isEmpty)
            nilNotice('Nil - No GST sales invoices recorded in this period.')
          else ...[
            if (report.b2bRows.isNotEmpty) ...[
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text('B2B Registered Invoices (${report.b2bRows.length})', style: subSectionStyle),
              ),
              indicTable(
                headerStyle: tableHeaderStyle,
                headerDecoration: subHeaderDec,
                cellStyle: tableCellStyle,
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.centerLeft,
                  3: pw.Alignment.centerLeft,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.centerRight,
                  7: pw.Alignment.centerRight,
                  8: pw.Alignment.centerRight,
                },
                headers: ['Date', 'Invoice', 'Party Name', 'GSTIN', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total'],
                data: report.b2bRows
                    .map(
                      (r) => [
                        _isoDate(r.billDate),
                        r.invoiceNumber,
                        r.customerName,
                        r.customerGstin,
                        _n(r.taxableValue),
                        _n(r.cgst),
                        _n(r.sgst),
                        _n(r.igst),
                        _n(r.invoiceValue),
                      ],
                    )
                    .toList(),
              ),
              pw.SizedBox(height: 6),
            ],
            if (report.b2csRows.isNotEmpty) ...[
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text('B2C Outward Summary (${report.b2csRows.length} groups)', style: subSectionStyle),
              ),
              indicTable(
                headerStyle: tableHeaderStyle,
                headerDecoration: subHeaderDec,
                cellStyle: tableCellStyle,
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.center,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.centerRight,
                  7: pw.Alignment.centerRight,
                },
                headers: ['POS', 'Supply', 'Rate %', 'Inv', 'Taxable', 'CGST', 'SGST', 'IGST'],
                data: report.b2csRows
                    .map(
                      (r) => [
                        r.placeOfSupply,
                        r.supplyType,
                        _n(r.rate),
                        '${r.invoiceCount}',
                        _n(r.taxableValue),
                        _n(r.cgst),
                        _n(r.sgst),
                        _n(r.igst),
                      ],
                    )
                    .toList(),
              ),
            ],
          ],

          // 3. Purchase Register (Inward Supplies)
          sectionHeading('3. Purchase Register (Inward Supplies)'),
          if (report.purchaseRows.isEmpty)
            nilNotice('Nil - No GST purchase entries recorded in this period.')
          else
            indicTable(
              headerStyle: tableHeaderStyle,
              headerDecoration: subHeaderDec,
              cellStyle: tableCellStyle,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
                8: pw.Alignment.centerRight,
              },
              headers: ['Date', 'Supplier', 'GSTIN', 'Item / Mode', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total'],
              data: report.purchaseRows
                  .map(
                    (p) => [
                      _isoDate(p.purchaseDate),
                      p.supplierName,
                      p.supplierGstin ?? '-',
                      '${p.productName} (${p.isTaxInclusive ? 'Incl' : 'Excl'})',
                      _n(p.taxableValue),
                      _n(p.cgst),
                      _n(p.sgst),
                      _n(p.igst),
                      _n(p.invoiceValue),
                    ],
                  )
                  .toList(),
            ),

          // 4. GSTR-1 Summary
          sectionHeading('4. GSTR-1 Summary'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: headerDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
            },
            headers: ['GSTR-1 Table', 'Vch', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Value'],
            data: [
              ['4A, 4B - B2B Invoices', '${agg.b2bCount}', _n(agg.b2bTaxable), _n(agg.b2bCgst), _n(agg.b2bSgst), _n(agg.b2bIgst), _n(agg.b2bTotal)],
              ['5A - B2C (Large) Invoices', '${agg.b2clCount}', _n(agg.b2clTaxable), _n(agg.b2clCgst), _n(agg.b2clSgst), _n(agg.b2clIgst), _n(agg.b2clTotal)],
              ['7 - B2C (Small) Invoices', '${agg.b2csCount}', _n(agg.b2csTaxable), _n(agg.b2csCgst), _n(agg.b2csSgst), _n(agg.b2csIgst), _n(agg.b2csTotal)],
              ['9B - Credit/Debit Notes (Reg)', '${agg.cdnrCount}', _n(-agg.cdnrTaxable), _n(-agg.cdnrCgst), _n(-agg.cdnrSgst), _n(-agg.cdnrIgst), _n(-agg.cdnrTotal)],
              ['9B - Credit/Debit Notes (Unreg)', '${agg.cdnurCount}', _n(-agg.cdnurTaxable), _n(-agg.cdnurCgst), _n(-agg.cdnurSgst), _n(-agg.cdnurIgst), _n(-agg.cdnurTotal)],
              ['Total Outward Supplies (Net)', '${report.gstSalesInvoices}', _n(report.outputTotals.taxable), _n(report.outputTotals.cgst), _n(report.outputTotals.sgst), _n(report.outputTotals.igst), _n(report.outputTotals.invoiceTotal)],
            ],
          ),

          // 5. GSTR-3B Summary
          sectionHeading('5. GSTR-3B Summary'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: headerDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            },
            headers: ['GSTR-3B Section', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Tax'],
            data: [
              ['3.1(a) Outward Taxable Supplies (Net)', _n(report.outputTotals.taxable), _n(report.outputTotals.cgst), _n(report.outputTotals.sgst), _n(report.outputTotals.igst), _n(report.outputTotals.totalTax)],
              ['4(A)(5) Eligible ITC (Purchases)', _n(report.itcTotals.taxable), _n(report.itcTotals.cgst), _n(report.itcTotals.sgst), _n(report.itcTotals.igst), _n(report.itcTotals.totalTax)],
              ['6.1 Net Tax Payable in Cash', '-', _n(report.netPayable.cgstPayable), _n(report.netPayable.sgstPayable), _n(report.netPayable.igstPayable), _n(report.netPayable.totalPayable)],
              ['Closing Credit Ledger Carry-Forward', '-', _n(report.netPayable.cgstCreditCarryForward), _n(report.netPayable.sgstCreditCarryForward), _n(report.netPayable.igstCreditCarryForward), _n(report.netPayable.totalCreditCarryForward)],
            ],
          ),

          // 6. HSN/SAC-wise Summary
          sectionHeading('6. HSN/SAC-wise Summary'),
          if (report.hsnRows.isEmpty)
            nilNotice('Nil - No HSN/SAC summary entries in this period.')
          else
            indicTable(
              headerStyle: tableHeaderStyle,
              headerDecoration: subHeaderDec,
              cellStyle: tableCellStyle,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.center,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
                8: pw.Alignment.centerRight,
              },
              headers: ['HSN/SAC', 'Description', 'UQC', 'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total'],
              data: report.hsnRows
                  .map(
                    (h) => [
                      h.hsnCode,
                      h.description,
                      h.uqc,
                      _n(h.totalQuantity),
                      _n(h.taxableValue),
                      _n(h.cgst),
                      _n(h.sgst),
                      _n(h.igst),
                      _n(h.totalValue),
                    ],
                  )
                  .toList(),
            ),

          // 7. Input Tax Credit (ITC) Report
          sectionHeading('7. Input Tax Credit (ITC) Report'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: headerDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
            },
            headers: ['ITC Category', 'Vch', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total ITC'],
            data: [
              ['Eligible ITC (Valid Supplier GSTIN)', '${agg.verifiedItcCount}', _n(agg.verifiedTaxable), _n(agg.verifiedCgst), _n(agg.verifiedSgst), _n(agg.verifiedIgst), _n(agg.verifiedTax)],
              ['Needs GSTIN Verification (GSTR-2B Risk)', '${agg.unverifiedItcCount}', _n(agg.unverifiedTaxable), _n(agg.unverifiedCgst), _n(agg.unverifiedSgst), _n(agg.unverifiedIgst), _n(agg.unverifiedTax)],
              ['Total Input Tax Credit (Books)', '${report.purchaseRows.length}', _n(report.itcTotals.taxable), _n(report.itcTotals.cgst), _n(report.itcTotals.sgst), _n(report.itcTotals.igst), _n(report.itcTotals.totalTax)],
            ],
          ),

          // 8. GST Reconciliation Report
          sectionHeading('8. GST Reconciliation Report'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: subHeaderDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerLeft,
            },
            headers: ['Reconciliation Check', 'Amount / Count', 'Status & CA Remarks'],
            data: [
              [
                'Output Tax (GSTR-1 vs GSTR-3B 3.1)',
                _n(report.outputTotals.totalTax),
                'Matched (Gross ${_n(report.grossOutputTotals.totalTax)} - Returns ${_n(report.returnsTotals.totalTax)})',
              ],
              [
                'ITC with Valid Supplier GSTIN (GSTR-2B Ready)',
                _n(agg.verifiedTax),
                '${agg.verifiedItcCount} of ${report.purchaseRows.length} purchase entries verified',
              ],
              if (report.auditIssues.isEmpty)
                ['Pre-Filing Audit Readiness', '0 Issues', 'All checks passed - Ready to share with CA']
              else
                ...report.auditIssues.map(
                  (i) => [i.title, i.severity.name.toUpperCase(), i.detail],
                ),
            ],
          ),

          // 9. Credit/Debit Note Register
          sectionHeading('9. Credit/Debit Note Register'),
          if (report.cdnRows.isEmpty)
            nilNotice('Nil - No credit/debit notes (sales returns) recorded in this period.')
          else
            indicTable(
              headerStyle: tableHeaderStyle,
              headerDecoration: subHeaderDec,
              cellStyle: tableCellStyle,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
                8: pw.Alignment.centerRight,
              },
              headers: ['Date', 'Note No', 'Party Name', 'Type / GSTIN', 'Taxable', 'CGST', 'SGST', 'IGST', 'Note Value'],
              data: report.cdnRows
                  .map(
                    (c) => [
                      _isoDate(c.noteDate),
                      'CN-${c.invoiceNumber}',
                      c.customerName,
                      c.isRegistered ? 'CDNR ${c.customerGstin ?? ''}' : 'CDNUR',
                      _n(c.taxableValue),
                      _n(c.cgst),
                      _n(c.sgst),
                      _n(c.igst),
                      _n(c.noteValue),
                    ],
                  )
                  .toList(),
            ),

          // 10. GST Tax Liability Report
          sectionHeading('10. GST Tax Liability Report'),
          indicTable(
            headerStyle: tableHeaderStyle,
            headerDecoration: headerDec,
            cellStyle: tableCellStyle,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            headers: ['Tax Head', 'Output Liability', 'Eligible ITC', 'Net Cash Payable', 'Credit C/F'],
            data: [
              ['CGST', _n(report.outputTotals.cgst), _n(report.itcTotals.cgst), _n(report.netPayable.cgstPayable), _n(report.netPayable.cgstCreditCarryForward)],
              ['SGST', _n(report.outputTotals.sgst), _n(report.itcTotals.sgst), _n(report.netPayable.sgstPayable), _n(report.netPayable.sgstCreditCarryForward)],
              ['IGST', _n(report.outputTotals.igst), _n(report.itcTotals.igst), _n(report.netPayable.igstPayable), _n(report.netPayable.igstCreditCarryForward)],
              if (report.outputTotals.cessOrOther > 0 || report.itcTotals.cessOrOther > 0)
                ['Cess / Other', _n(report.outputTotals.cessOrOther), _n(report.itcTotals.cessOrOther), _n(report.netPayable.cessPayable), '0.00'],
              ['Total', _n(report.outputTotals.totalTax), _n(report.itcTotals.totalTax), _n(report.netPayable.totalPayable), _n(report.netPayable.totalCreditCarryForward)],
            ],
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            'Note: Net cash liability is computed per Section 49 / Rule 88A of the CGST Act (IGST ITC offsets IGST first, then CGST/SGST; CGST and SGST credits never cross-offset).',
            style: smallStyle,
          ),
        ],
      ),
    );

    return doc.save();
  }

  static String _n(double v) => v.toStringAsFixed(2);
  static double _round2(double v) => double.parse(v.toStringAsFixed(2));

  static String _tallyDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _ddMmYyyy(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.year.toString().padLeft(4, '0')}';

  static String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _csvRow(List<String> cells) => cells.map((c) {
    final needsQuotes =
        c.contains(',') || c.contains('"') || c.contains('\n') || c.contains('\r');
    if (!needsQuotes) return c;
    return '"${c.replaceAll('"', '""')}"';
  }).join(',');
}

class _TallyReportAggregates {
  final int b2bCount;
  final double b2bTaxable, b2bCgst, b2bSgst, b2bIgst, b2bTotal;
  final int b2clCount;
  final double b2clTaxable, b2clCgst, b2clSgst, b2clIgst, b2clTotal;
  final int b2csCount;
  final double b2csTaxable, b2csCgst, b2csSgst, b2csIgst, b2csTotal;
  final int cdnrCount;
  final double cdnrTaxable, cdnrCgst, cdnrSgst, cdnrIgst, cdnrTotal;
  final int cdnurCount;
  final double cdnurTaxable, cdnurCgst, cdnurSgst, cdnurIgst, cdnurTotal;
  final int verifiedItcCount;
  final double verifiedTaxable, verifiedCgst, verifiedSgst, verifiedIgst, verifiedTax;
  final int unverifiedItcCount;
  final double unverifiedTaxable, unverifiedCgst, unverifiedSgst, unverifiedIgst, unverifiedTax;

  const _TallyReportAggregates({
    required this.b2bCount,
    required this.b2bTaxable,
    required this.b2bCgst,
    required this.b2bSgst,
    required this.b2bIgst,
    required this.b2bTotal,
    required this.b2clCount,
    required this.b2clTaxable,
    required this.b2clCgst,
    required this.b2clSgst,
    required this.b2clIgst,
    required this.b2clTotal,
    required this.b2csCount,
    required this.b2csTaxable,
    required this.b2csCgst,
    required this.b2csSgst,
    required this.b2csIgst,
    required this.b2csTotal,
    required this.cdnrCount,
    required this.cdnrTaxable,
    required this.cdnrCgst,
    required this.cdnrSgst,
    required this.cdnrIgst,
    required this.cdnrTotal,
    required this.cdnurCount,
    required this.cdnurTaxable,
    required this.cdnurCgst,
    required this.cdnurSgst,
    required this.cdnurIgst,
    required this.cdnurTotal,
    required this.verifiedItcCount,
    required this.verifiedTaxable,
    required this.verifiedCgst,
    required this.verifiedSgst,
    required this.verifiedIgst,
    required this.verifiedTax,
    required this.unverifiedItcCount,
    required this.unverifiedTaxable,
    required this.unverifiedCgst,
    required this.unverifiedSgst,
    required this.unverifiedIgst,
    required this.unverifiedTax,
  });
}
