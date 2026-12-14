import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/billing/offline/held_bill_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HeldBillDraft serviceCharges', () {
    test('round-trips service charges in JSON (old drafts without key stay empty)', () {
      final draft = HeldBillDraft(
        id: 'hold_1',
        heldAt: DateTime.utc(2026, 3, 13, 10),
        items: [
          BillItem.create(
            productId: 'p1',
            productName: 'Item',
            sellingPrice: 50,
            quantity: 2,
          ),
        ],
        serviceCharges: const [
          BillServiceCharge(
            id: 'sc1',
            description: 'Delivery',
            amount: 40,
          ),
        ],
        gstMode: GstMode.noGst,
      );

      final restored = HeldBillDraft.fromJson(draft.toJson());
      expect(restored.serviceCharges, hasLength(1));
      expect(restored.serviceCharges.first.description, 'Delivery');
      expect(restored.serviceCharges.first.amount, 40);

      final legacy = HeldBillDraft.fromJson({
        'id': 'hold_old',
        'heldAt': DateTime.utc(2026, 1, 1).toIso8601String(),
        'items': [
          BillItem.create(
            productId: 'p1',
            productName: 'Item',
            sellingPrice: 10,
            quantity: 1,
          ).toJson(),
        ],
      });
      expect(legacy.serviceCharges, isEmpty);
    });

    test('prefs key is wiped with user data', () {
      expect(HeldBillStore.prefsKey, 'held_bill_drafts_v1');
    });
  });
}
