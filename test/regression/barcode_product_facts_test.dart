// Barcode product facts still resolve stock/price from the same batches as Stock.
// The barcode screen itself does not display quantity. Feature: barcode-labels.
import 'dart:io';

import 'package:c_billing/features/inventory_management/domain/utils/barcode_product_facts.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:flutter_test/flutter_test.dart';

ProductEntity _product({
  int id = 4,
  String? serverId,
  double currentStock = 0,
  double salesPrice = 0,
  String company = 'Dewalt',
}) {
  return ProductEntity(
    serverId: serverId,
    indexNo: 3,
    name: 'Wood Cutter',
    companyName: company,
    category: 'Hardware',
    purchasePrice: 100,
    salesPrice: salesPrice,
    currentStock: currentStock,
    updatedAt: DateTime(2026, 1, 1),
    createdAt: DateTime(2026, 1, 1),
  )..id = id;
}

PurchaseBatchEntity _batch({
  required String productId,
  double remaining = 8,
  double sellingPrice = 250,
  String company = 'Dewalt',
}) {
  return PurchaseBatchEntity(
    productId: productId,
    productName: 'Wood Cutter',
    companyName: company,
    productUniqueKey: 'wood cutter|${company.toLowerCase()}|',
    purchasePrice: 100,
    sellingPrice: sellingPrice,
    quantityPurchased: remaining,
    quantityRemaining: remaining,
    purchaseDate: DateTime(2026, 1, 1),
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  test('stock uses batch remaining when product.currentStock is stale 0', () {
    final product = _product(currentStock: 0, serverId: 'srv-wood');
    final batches = batchesForBarcodeProduct(product, [
      _batch(productId: 'local_4', remaining: 8),
    ]);
    expect(batches, hasLength(1));
    expect(barcodeDisplayStock(product, batches), 8);
    expect(barcodeStockQtyText(barcodeDisplayStock(product, batches)), '8');
  });

  test('stock falls back to currentStock when the product has no batches', () {
    final product = _product(currentStock: 8);
    expect(barcodeDisplayStock(product, const []), 8);
  });

  test(
    'price comes from the batch selling price, not a zero catalog price',
    () {
      final product = _product(salesPrice: 0);
      final batches = [_batch(productId: '4', sellingPrice: 250)];
      expect(barcodeDisplayPrice(product, batches), '₹250.00');
    },
  );

  test('company falls back to the batch company when the catalog is blank', () {
    final product = _product(company: '');
    expect(barcodeDisplayCompany(product, [_batch(productId: '4')]), 'Dewalt');
  });

  test('recycled local id does not attach another product batch or price', () {
    final plier = ProductEntity(
      indexNo: 1,
      name: 'PLIER',
      companyName: 'TAPARIA',
      category: 'Hardware',
      purchasePrice: 150,
      salesPrice: 250,
      currentStock: 0,
      unit: 'Item',
      updatedAt: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
    )..id = 3;
    final woodCutterBatch = PurchaseBatchEntity(
      productId: 'local_3',
      productName: 'Wood Cutter',
      companyName: 'Dewalt',
      productUniqueKey: 'wood cutter|dewalt|',
      purchasePrice: 2500,
      sellingPrice: 3500,
      quantityPurchased: 10,
      quantityRemaining: 0,
      purchaseDate: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
    final plierBatch = PurchaseBatchEntity(
      productId: 'local_1',
      productName: 'PLIER',
      companyName: 'TAPARIA',
      productUniqueKey: 'plier|taparia|',
      purchasePrice: 150,
      sellingPrice: 250,
      quantityPurchased: 20,
      quantityRemaining: 8,
      purchaseDate: DateTime(2026, 12, 17),
      createdAt: DateTime(2026, 12, 17),
      updatedAt: DateTime(2026, 12, 17),
    );

    final matched = batchesForBarcodeProduct(plier, [
      woodCutterBatch,
      plierBatch,
    ]);
    expect(matched, hasLength(1));
    expect(matched.single.sellingPrice, 250);
    expect(barcodeDisplayStock(plier, matched), 8);
    expect(barcodeDisplayPrice(plier, matched), '₹250.00');
  });

  test('barcode screen source does not display product quantity', () {
    final src = File(
      'lib/features/inventory_management/presentation/pages/barcode_generator_page.dart',
    ).readAsStringSync();
    expect(src.contains('barcodeStockQtyText'), isFalse);
    expect(src.contains('barcodeViewStock'), isFalse);
    expect(src.contains('quantityRemaining} left'), isFalse);
  });
}
