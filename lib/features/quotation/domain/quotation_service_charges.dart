import '../../billing/domain/entities/bill_service_charge.dart';

/// Other service charges on a quotation. Stored in the local quotation
/// `customData` JSON so Drift schema and Firestore stay unchanged.
class QuotationServiceCharges {
  QuotationServiceCharges._();

  static const String customDataKey = 'serviceCharges';

  static List<BillServiceCharge> fromCustomData(Map<String, dynamic> customData) {
    final raw = customData[customDataKey];
    if (raw is! List) return const [];
    final charges = <BillServiceCharge>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final charge = BillServiceCharge.fromJson(
        Map<String, dynamic>.from(entry),
      );
      if (charge.isValid) charges.add(charge);
    }
    return charges;
  }

  static Map<String, dynamic> mergeIntoCustomData({
    required Map<String, dynamic> customData,
    required List<BillServiceCharge> serviceCharges,
  }) {
    final next = Map<String, dynamic>.from(customData);
    final valid = serviceCharges.where((charge) => charge.isValid).toList();
    if (valid.isEmpty) {
      next.remove(customDataKey);
    } else {
      next[customDataKey] = valid.map((charge) => charge.toJson()).toList();
    }
    return next;
  }
}
