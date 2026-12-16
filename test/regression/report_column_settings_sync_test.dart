import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/report_column_settings_sync.dart';

void main() {
  group('ReportColumnSettingsSync', () {
    test('owner-scoped prefs keys and cloud doc ids stay stable', () {
      expect(
        ReportColumnSettingsSync.prefsKey(
          ReportColumnSettingsSync.billPrefsPrefix,
          'owner123',
        ),
        'bill_report_columns_owner123',
      );
      expect(
        ReportColumnSettingsSync.legacyPrefsKey(
          ReportColumnSettingsSync.billPrefsPrefix,
        ),
        'bill_report_columns',
      );
      expect(
        ReportColumnSettingsSync.billReportDocId,
        'bill_report_columns',
      );
      expect(
        ReportColumnSettingsSync.purchaseReportDocId,
        'purchase_report_columns',
      );
      expect(
        ReportColumnSettingsSync.stockReportDocId,
        'stock_report_columns',
      );
      expect(ReportColumnSettingsSync.settingsCollection, 'settings');
    });

    test('needsReload when tenant changes or not yet loaded', () {
      expect(
        ReportColumnSettingsSync.needsReload(
          initialized: false,
          loadedOwnerId: null,
          currentOwnerId: 'a',
        ),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.needsReload(
          initialized: true,
          loadedOwnerId: null,
          currentOwnerId: 'a',
        ),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.needsReload(
          initialized: true,
          loadedOwnerId: 'a',
          currentOwnerId: 'a',
        ),
        isFalse,
      );
      expect(
        ReportColumnSettingsSync.needsReload(
          initialized: true,
          loadedOwnerId: 'a',
          currentOwnerId: 'b',
        ),
        isTrue,
      );
    });

    test('refresh only persists when new columns were appended', () {
      expect(
        ReportColumnSettingsSync.shouldPersistAfterRefresh(
          beforeCount: 10,
          afterCount: 10,
        ),
        isFalse,
      );
      expect(
        ReportColumnSettingsSync.shouldPersistAfterRefresh(
          beforeCount: 10,
          afterCount: 11,
        ),
        isTrue,
      );
    });

    test('mergeSavedWithDefaults keeps visibility and custom_* columns', () {
      const defaults = [
        {
          'id': 'sr_no',
          'name': 'Sr No',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'hsn_code',
          'name': 'HSN Code',
          'isDefault': true,
          'isVisible': false,
        },
      ];
      final saved = [
        {
          'id': 'sr_no',
          'name': 'Sr No',
          'isDefault': true,
          'isVisible': false,
        },
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'custom_batch',
          'name': 'Batch',
          'isDefault': false,
          'isVisible': true,
        },
      ];

      final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
        defaults: defaults,
        saved: saved,
      );

      expect(merged.map((e) => e['id']).toList(), [
        'sr_no',
        'product_name',
        'hsn_code',
        'custom_batch',
      ]);
      expect(merged[0]['isVisible'], isFalse);
      expect(merged[1]['isVisible'], isTrue);
      expect(merged[2]['isVisible'], isFalse); // default for new built-in
      expect(merged[3]['isVisible'], isTrue);
      expect(merged[3]['name'], 'Batch');
    });

    test('applySavedColumnOrder restores drag-and-drop sequence', () {
      const defaults = [
        {
          'id': 'sr_no',
          'name': 'Sr No',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'rate',
          'name': 'Rate',
          'isDefault': true,
          'isVisible': true,
        },
      ];
      final saved = [
        {
          'id': 'rate',
          'name': 'Rate',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'product_name',
          'name': 'Product Name',
          'isDefault': true,
          'isVisible': true,
        },
        {
          'id': 'custom_imei',
          'name': 'IMEI',
          'isDefault': false,
          'isVisible': false,
        },
      ];
      final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
        defaults: defaults,
        saved: saved,
      );
      final ordered = ReportColumnSettingsSync.applySavedColumnOrder(
        merged: merged,
        saved: saved,
      );
      expect(ordered.map((e) => e['id']).toList(), [
        'rate',
        'product_name',
        'custom_imei',
        'sr_no',
      ]);
    });

    test('coerceBool accepts Firestore / JSON quirks without throwing', () {
      expect(
        ReportColumnSettingsSync.coerceBool(true, fallback: false),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.coerceBool(0, fallback: true),
        isFalse,
      );
      expect(
        ReportColumnSettingsSync.coerceBool('true', fallback: false),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.coerceBool('no', fallback: true),
        isFalse,
      );
      expect(
        ReportColumnSettingsSync.coerceBool(null, fallback: true),
        isTrue,
      );
    });

    test('merge coerces string/int isVisible from cloud payloads', () {
      const defaults = [
        {
          'id': 'hsn_code',
          'name': 'HSN Code',
          'isDefault': true,
          'isVisible': false,
        },
        {
          'id': 'unit',
          'name': 'Unit',
          'isDefault': true,
          'isVisible': false,
        },
      ];
      final saved = [
        {
          'id': 'hsn_code',
          'name': 'HSN Code',
          'isDefault': true,
          'isVisible': 'true',
        },
        {
          'id': 'unit',
          'name': 'Unit',
          'isDefault': true,
          'isVisible': 1,
        },
        {
          'id': 'custom_lot',
          'name': 'Lot',
          'isDefault': false,
          'isVisible': 'yes',
        },
      ];

      final merged = ReportColumnSettingsSync.mergeSavedWithDefaults(
        defaults: defaults,
        saved: saved,
      );
      expect(merged[0]['isVisible'], isTrue);
      expect(merged[1]['isVisible'], isTrue);
      expect(merged[2]['isVisible'], isTrue);
    });

    test('localCacheIsNewer protects toggles from stale cloud reload', () {
      expect(
        ReportColumnSettingsSync.localCacheIsNewer(
          localUpdatedAtMs: 200,
          remoteUpdatedAtMs: 100,
        ),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.localCacheIsNewer(
          localUpdatedAtMs: 100,
          remoteUpdatedAtMs: 200,
        ),
        isFalse,
      );
      expect(
        ReportColumnSettingsSync.localCacheIsNewer(
          localUpdatedAtMs: 50,
          remoteUpdatedAtMs: null,
        ),
        isTrue,
      );
      expect(
        ReportColumnSettingsSync.localCacheIsNewer(
          localUpdatedAtMs: null,
          remoteUpdatedAtMs: 50,
        ),
        isFalse,
      );
    });
  });
}
