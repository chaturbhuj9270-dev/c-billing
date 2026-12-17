/// Vertical / shop category stored on [Shop.shopType].
///
/// Legacy shops only had [Shop.isPharmacy]; [resolve] maps that to [medical].
class ShopType {
  ShopType._();

  static const String medical = 'medical';
  static const String hardware = 'hardware';
  static const String supermart = 'supermart';
  static const String other = 'other';

  static const List<String> values = [
    medical,
    hardware,
    supermart,
    other,
  ];

  static bool isValid(String? value) =>
      value != null && values.contains(value);

  /// Medical / pharmacy vertical — drives Rx, FEFO, compartment UX, etc.
  static bool isPharmacyType(String? shopType) => shopType == medical;

  /// Prefer explicit [shopType]; fall back to legacy [isPharmacy] boolean.
  static String resolve({String? shopType, bool isPharmacy = false}) {
    if (isValid(shopType)) return shopType!;
    return isPharmacy ? medical : other;
  }
}
