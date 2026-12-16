import 'dart:convert';

import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_product_custom_fields.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PurchaseProductCustomFields', () {
    final columns = [
      CustomColumn(id: 'brand', name: 'Brand', type: CustomColumnType.text),
      CustomColumn(id: 'color', name: 'Color', type: CustomColumnType.text),
      CustomColumn(
        id: 'serial',
        name: 'Serial Number',
        type: CustomColumnType.text,
      ),
      CustomColumn(
        id: 'warranty_flag',
        name: 'Has Warranty',
        type: CustomColumnType.boolean,
      ),
      CustomColumn(
        id: 'finish',
        name: 'Finish',
        type: CustomColumnType.dropdown,
        dropdownOptions: const ['Matte', 'Gloss'],
      ),
    ];

    test('collect omits empty text and keeps filled values', () {
      final collected = PurchaseProductCustomFields.collect(
        columns: columns,
        textValues: {
          'brand': '  Acme  ',
          'color': '',
          'serial': '   ',
        },
        fieldValues: {
          'warranty_flag': true,
          'finish': 'Matte',
        },
      );

      expect(collected, {
        'brand': 'Acme',
        'warranty_flag': 'true',
        'finish': 'Matte',
      });
    });

    test('encodeJsonOrNull returns null when empty; encodeJsonForUpdate writes {}',
        () {
      expect(PurchaseProductCustomFields.encodeJsonOrNull({}), isNull);
      expect(
        PurchaseProductCustomFields.encodeJsonOrNull({'brand': 'X'}),
        jsonEncode({'brand': 'X'}),
      );
      expect(PurchaseProductCustomFields.encodeJsonForUpdate({}), '{}');
      expect(
        jsonDecode(
          PurchaseProductCustomFields.encodeJsonForUpdate({'color': 'Red'}),
        ),
        {'color': 'Red'},
      );
    });

    test('textSeed uses empty string (not dash) when unset', () {
      final brand = columns.first;
      expect(
        PurchaseProductCustomFields.textSeed(column: brand, existing: {}),
        '',
      );
      expect(
        PurchaseProductCustomFields.textSeed(
          column: brand,
          existing: {'brand': 'Acme'},
        ),
        'Acme',
      );
    });

    test('parseJson round-trips product customFieldsJson', () {
      expect(PurchaseProductCustomFields.parseJson(null), isEmpty);
      expect(PurchaseProductCustomFields.parseJson(''), isEmpty);
      expect(
        PurchaseProductCustomFields.parseJson('{"brand":"Acme","color":"Red"}'),
        {'brand': 'Acme', 'color': 'Red'},
      );
      expect(PurchaseProductCustomFields.parseJson('not-json'), isEmpty);
    });

    test('fieldSeed defaults boolean/dropdown without inventing dash', () {
      final boolCol = columns.firstWhere((c) => c.id == 'warranty_flag');
      final dropCol = columns.firstWhere((c) => c.id == 'finish');
      expect(
        PurchaseProductCustomFields.fieldSeed(column: boolCol, existing: {}),
        isFalse,
      );
      expect(
        PurchaseProductCustomFields.fieldSeed(
          column: boolCol,
          existing: {'warranty_flag': 'true'},
        ),
        isTrue,
      );
      expect(
        PurchaseProductCustomFields.fieldSeed(column: dropCol, existing: {}),
        'Matte',
      );
    });
  });
}
