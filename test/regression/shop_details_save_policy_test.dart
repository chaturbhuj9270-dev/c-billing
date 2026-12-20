import 'dart:io';

import 'package:c_billing/features/shop/domain/shop_details_save_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Save Shop Details writes text/bank fields only', () {
    expect(
      ShopDetailsSavePolicy.textFieldKeys,
      containsAll([
        'shopName',
        'ownerName',
        'gst',
        'bankName',
        'upiId',
        'updatedAt',
      ]),
    );
    for (final imageKey in ShopDetailsSavePolicy.imageFieldKeys) {
      expect(ShopDetailsSavePolicy.textFieldKeys, isNot(contains(imageKey)));
    }
  });

  test('permission-denied maps separately from offline failures', () {
    expect(
      ShopDetailsSavePolicy.isPermissionDenied(code: 'permission-denied'),
      isTrue,
    );
    expect(
      ShopDetailsSavePolicy.isUnavailable(
        code: 'unavailable',
        message: 'Unable to resolve host firestore.googleapis.com',
      ),
      isTrue,
    );
    expect(
      ShopDetailsSavePolicy.isPermissionDenied(code: 'unavailable'),
      isFalse,
    );
  });

  test('successful cloud write is still a successful save', () {
    expect(
      ShopDetailsSavePolicy.cloudWriteSucceededMeansSaved(
        cloudWriteCompleted: true,
      ),
      isTrue,
    );
  });

  test('Save path still writes shop_details text fields and applyUiImages', () {
    final source = File(
      'lib/features/shop/presentation/pages/shop_details_page.dart',
    ).readAsStringSync();
    final saveStart = source.indexOf('Future<void> _saveShopDetails()');
    final saveEnd = source.indexOf('Future<void> _pickAndUploadQrCode()');
    expect(saveStart, greaterThanOrEqualTo(0));
    expect(saveEnd, greaterThan(saveStart));
    final saveBody = source.substring(saveStart, saveEnd);

    expect(saveBody.contains('prepareOwnerWrites()'), isTrue);
    expect(saveBody.contains('applyUiImages'), isTrue);
    expect(saveBody.contains('syncFromFirebase('), isFalse);
    expect(saveBody.contains("'shopName':"), isTrue);
    expect(saveBody.contains("'shopLogoBase64':"), isFalse);
    expect(saveBody.contains("'signatureBase64':"), isFalse);
    expect(saveBody.contains("'qrCodeBase64':"), isFalse);
    expect(saveBody.contains('TenantContext.dataOwnerId'), isFalse);
    expect(source.contains('TenantContext.dataOwnerId'), isTrue);
  });
}
