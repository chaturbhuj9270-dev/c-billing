import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/billing/domain/utils/pharmacy_stock_policy.dart';

/// One Schedule H1 / X sale row for the pharmacy register (derived from bills).
class ScheduleH1RegisterRow {
  final String billId;
  final String billNumber;
  final DateTime billDate;
  final String productName;
  final double quantity;
  final String? batchNumber;
  final String? drugSchedule;
  final String? patientName;
  final String? doctorName;
  final String? rxNumber;

  const ScheduleH1RegisterRow({
    required this.billId,
    required this.billNumber,
    required this.billDate,
    required this.productName,
    required this.quantity,
    this.batchNumber,
    this.drugSchedule,
    this.patientName,
    this.doctorName,
    this.rxNumber,
  });
}

/// Builds the Schedule H1 / narcotics register from saved bills — no new
/// Firestore collection. Non-register schedules are skipped.
class ScheduleH1Register {
  ScheduleH1Register._();

  static List<ScheduleH1RegisterRow> fromBills(Iterable<Bill> bills) {
    final rows = <ScheduleH1RegisterRow>[];
    for (final bill in bills) {
      for (final item in bill.items) {
        if (BillServiceCharge.isServiceItem(productId: item.productId)) {
          continue;
        }
        if (!PharmacyStockPolicy.isRegisterSchedule(item.drugSchedule)) {
          continue;
        }
        final qty = item.quantity - item.returnedQuantity;
        if (qty <= 0.001) continue;
        rows.add(
          ScheduleH1RegisterRow(
            billId: bill.id,
            billNumber: bill.billNumber,
            billDate: bill.billDate,
            productName: item.productName,
            quantity: qty,
            batchNumber: item.batchNumber,
            drugSchedule: PharmacyStockPolicy.normalizeSchedule(
              item.drugSchedule,
            ),
            patientName: bill.patientName,
            doctorName: bill.doctorName,
            rxNumber: bill.rxNumber,
          ),
        );
      }
    }
    rows.sort((a, b) => b.billDate.compareTo(a.billDate));
    return rows;
  }
}
