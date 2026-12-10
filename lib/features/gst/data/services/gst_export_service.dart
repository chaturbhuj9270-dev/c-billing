import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/gst_models.dart';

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
    final fp = report.period.fp;
    switch (format) {
      case GstExportFormat.pdf:
        return 'GST_Summary_$fp.pdf';
      case GstExportFormat.excelCsv:
        return 'GST_CA_Summary_$fp.csv';
      case GstExportFormat.tallyXml:
        return 'TallyPrime_Vouchers_$fp.xml';
      case GstExportFormat.tallyCsv:
        return 'Tally_Excel_Vouchers_$fp.csv';
      case GstExportFormat.gstr1Json:
        return 'GSTR1_${report.shopGstin ?? 'NOGSTIN'}_$fp.json';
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

  /// Generates multi-section UTF-8 BOM CA Summary CSV.
  static String buildCaSummaryCsv(GstSummaryReport report) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln(_csvRow(['GST Summary Report', report.shopName]));
    buf.writeln(_csvRow(['Shop GSTIN', report.shopGstin ?? 'Not Set']));
    buf.writeln(_csvRow(['Period', report.period.label, 'FP', report.period.fp]));
    buf.writeln();

    // GSTR-3B Summary
    buf.writeln(_csvRow(['GSTR-3B SUMMARY']));
    buf.writeln(_csvRow(['Head', 'Taxable', 'CGST', 'SGST', 'IGST', 'Cess', 'Total Tax']));
    buf.writeln(
      _csvRow([
        'Outward Supplies (3.1 - Net)',
        _n(report.outputTotals.taxable),
        _n(report.outputTotals.cgst),
        _n(report.outputTotals.sgst),
        _n(report.outputTotals.igst),
        _n(report.outputTotals.cessOrOther),
        _n(report.outputTotals.totalTax),
      ]),
    );
    buf.writeln(
      _csvRow([
        'Eligible ITC (4A - Purchases)',
        _n(report.itcTotals.taxable),
        _n(report.itcTotals.cgst),
        _n(report.itcTotals.sgst),
        _n(report.itcTotals.igst),
        _n(report.itcTotals.cessOrOther),
        _n(report.itcTotals.totalTax),
      ]),
    );
    buf.writeln(
      _csvRow([
        'Net GST Payable (after IGST set-off)',
        '',
        _n(report.netPayable.cgstPayable),
        _n(report.netPayable.sgstPayable),
        _n(report.netPayable.igstPayable),
        _n(report.netPayable.cessPayable),
        _n(report.netPayable.totalPayable),
      ]),
    );
    buf.writeln();

    // B2B
    buf.writeln(_csvRow(['GSTR-1 B2B INVOICES (${report.b2bRows.length})']));
    buf.writeln(
      _csvRow([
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
      ]),
    );
    for (final r in report.b2bRows) {
      buf.writeln(
        _csvRow([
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
        ]),
      );
    }
    buf.writeln();

    // B2CS
    buf.writeln(_csvRow(['GSTR-1 B2CS SUMMARY (${report.b2csRows.length})']));
    buf.writeln(
      _csvRow(['POS', 'Supply', 'Rate %', 'Invoices', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total']),
    );
    for (final r in report.b2csRows) {
      buf.writeln(
        _csvRow([
          r.placeOfSupply,
          r.supplyType,
          _n(r.rate),
          '${r.invoiceCount}',
          _n(r.taxableValue),
          _n(r.cgst),
          _n(r.sgst),
          _n(r.igst),
          _n(r.invoiceValue),
        ]),
      );
    }
    buf.writeln();

    // HSN Summary
    buf.writeln(_csvRow(['HSN-WISE SUMMARY (${report.hsnRows.length})']));
    buf.writeln(
      _csvRow(['HSN', 'Description', 'UQC', 'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total']),
    );
    for (final h in report.hsnRows) {
      buf.writeln(
        _csvRow([
          h.hsnCode,
          h.description,
          h.uqc,
          _n(h.totalQuantity),
          _n(h.taxableValue),
          _n(h.cgst),
          _n(h.sgst),
          _n(h.igst),
          _n(h.totalValue),
        ]),
      );
    }
    buf.writeln();

    // GSTR-2 Purchase ITC
    buf.writeln(_csvRow(['GSTR-2 PURCHASE ITC REGISTER (${report.purchaseRows.length})']));
    buf.writeln(
      _csvRow([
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
      ]),
    );
    for (final p in report.purchaseRows) {
      buf.writeln(
        _csvRow([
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
        ]),
      );
    }
    return buf.toString();
  }

  /// Generates an executive A4 PDF summary for CAs and shop owners.
  static Future<Uint8List> buildPdf(GstSummaryReport report) async {
    final doc = pw.Document();
    final headerStyle = pw.TextStyle(
      fontSize: 16,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blueGrey900,
    );
    final sectionStyle = pw.TextStyle(
      fontSize: 11,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blueGrey800,
    );
    final smallStyle = const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    report.shopName.isEmpty ? 'GST Compliance Summary' : report.shopName,
                    style: headerStyle,
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'GSTIN: ${report.shopGstin ?? 'Not Configured'}',
                    style: smallStyle,
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('GST Summary (GSTR-1 / 2 / 3B)', style: sectionStyle),
                  pw.Text('Period: ${report.period.label} (FP: ${report.period.fp})', style: smallStyle),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text('Executive Summary', style: sectionStyle),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.teal900),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.center,
              2: pw.Alignment.centerRight,
            },
            headers: ['Particulars', 'Records', 'Amount (Rs.)'],
            data: [
              [
                'Total Sales (incl. GST, net of returns)',
                '${report.gstSalesInvoices} inv${report.cdnRows.isNotEmpty ? ' (${report.cdnRows.length} ret)' : ''}',
                _n(report.outputTotals.invoiceTotal),
              ],
              [
                'Total Purchases (incl. GST)',
                '${report.gstPurchaseEntries} inv',
                _n(report.itcTotals.invoiceTotal),
              ],
              [
                'GST Collected (Output Tax - GSTR-3B 3.1)',
                'Taxable ${_n(report.outputTotals.taxable)}',
                _n(report.outputTotals.totalTax),
              ],
              [
                'Eligible ITC (Input Tax Credit - GSTR-3B 4A)',
                'Taxable ${_n(report.itcTotals.taxable)}',
                _n(report.itcTotals.totalTax),
              ],
              [
                report.netPayable.hasNetPayable
                    ? 'Estimated Net GST Payable'
                    : 'Estimated ITC Credit Carry-Forward',
                'After Rule 88A set-off',
                _n(
                  report.netPayable.hasNetPayable
                      ? report.netPayable.totalPayable
                      : report.netPayable.totalCreditCarryForward,
                ),
              ],
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text('GST Tax-Head Breakdown (Collected vs Eligible ITC)', style: sectionStyle),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            headers: ['Tax Head', 'Collected (Output)', 'Eligible ITC', 'Net Payable', 'Credit C/F'],
            data: [
              [
                'CGST',
                _n(report.outputTotals.cgst),
                _n(report.itcTotals.cgst),
                _n(report.netPayable.cgstPayable),
                _n(report.netPayable.cgstCreditCarryForward),
              ],
              [
                'SGST',
                _n(report.outputTotals.sgst),
                _n(report.itcTotals.sgst),
                _n(report.netPayable.sgstPayable),
                _n(report.netPayable.sgstCreditCarryForward),
              ],
              [
                'IGST',
                _n(report.outputTotals.igst),
                _n(report.itcTotals.igst),
                _n(report.netPayable.igstPayable),
                _n(report.netPayable.igstCreditCarryForward),
              ],
              [
                'Total',
                _n(report.outputTotals.totalTax),
                _n(report.itcTotals.totalTax),
                _n(report.netPayable.totalPayable),
                _n(report.netPayable.totalCreditCarryForward),
              ],
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            report.auditIssues.isEmpty
                ? 'CA Readiness Check: All pre-filing checks passed (Shop GSTIN, Party GSTINs & HSN verified).'
                : 'CA Readiness Check: ${report.auditIssues.length} item(s) flagged for review before filing (${report.auditIssues.map((e) => e.title).join('; ')}).',
            style: smallStyle,
          ),
          if (report.hsnRows.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('HSN-Wise Summary (${report.hsnRows.length})', style: sectionStyle),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              headers: ['HSN', 'UQC', 'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total'],
              data: report.hsnRows
                  .map(
                    (h) => [
                      h.hsnCode,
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
          ],
          if (report.b2bRows.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('GSTR-1 B2B Invoices (${report.b2bRows.length})', style: sectionStyle),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              headers: ['Date', 'Invoice', 'Customer', 'GSTIN', 'Taxable', 'Tax', 'Total'],
              data: report.b2bRows
                  .map(
                    (r) => [
                      _isoDate(r.billDate),
                      r.invoiceNumber,
                      r.customerName,
                      r.customerGstin,
                      _n(r.taxableValue),
                      _n(r.totalTax),
                      _n(r.invoiceValue),
                    ],
                  )
                  .toList(),
            ),
          ],
          if (report.purchaseRows.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('GSTR-2 Purchase ITC (${report.purchaseRows.length})', style: sectionStyle),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              headers: ['Date', 'Supplier', 'GSTIN', 'Product', 'Taxable', 'ITC', 'Total'],
              data: report.purchaseRows
                  .map(
                    (p) => [
                      _isoDate(p.purchaseDate),
                      p.supplierName,
                      p.supplierGstin ?? '-',
                      p.productName,
                      _n(p.taxableValue),
                      _n(p.totalTax),
                      _n(p.invoiceValue),
                    ],
                  )
                  .toList(),
            ),
          ],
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
