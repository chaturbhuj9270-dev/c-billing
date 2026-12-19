import 'package:c_billing/features/billing/offline/held_bill_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  test('LocalUserDataGuard wipe list includes held bill drafts prefs key', () {
    final guardSource = File(
      'lib/core/services/local_user_data_guard.dart',
    ).readAsStringSync();
    expect(
      guardSource.contains("'${HeldBillStore.prefsKey}'") ||
          guardSource.contains('"${HeldBillStore.prefsKey}"') ||
          guardSource.contains(HeldBillStore.prefsKey),
      isTrue,
      reason: 'logout wipe must clear ${HeldBillStore.prefsKey}',
    );
  });

  test('LogoutService flushes pending sync before wipe', () {
    final logout = File('lib/core/services/logout_service.dart').readAsStringSync();
    expect(logout.contains('flushPendingBeforeLogout'), isTrue);
    final bootstrap =
        File('lib/core/services/sync_bootstrap.dart').readAsStringSync();
    expect(bootstrap.contains('flushPendingBeforeLogout'), isTrue);
    expect(bootstrap.contains('.timeout('), isTrue);
  });

  test('LocalUserDataGuard clears ShopRepository static cache on wipe', () {
    final guardSource = File(
      'lib/core/services/local_user_data_guard.dart',
    ).readAsStringSync();
    expect(guardSource.contains('ShopRepository.clearSharedCache()'), isTrue);
  });

  test('LocalUserDataGuard wipe clears purchase unit prefs and catalog cache', () {
    final guardSource = File(
      'lib/core/services/local_user_data_guard.dart',
    ).readAsStringSync();
    expect(guardSource.contains("'purchase_available_units'"), isTrue);
    expect(guardSource.contains("'purchase_custom_units'"), isTrue);
    expect(guardSource.contains("'unit_catalog_cache_'"), isTrue);
    expect(guardSource.contains('UnitCatalogService.instance.clear()'), isTrue);
  });
}
