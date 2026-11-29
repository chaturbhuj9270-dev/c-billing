// Pure helpers for the event / sales order screen's customer + product pickers
// and quick-add sheets. No Flutter / Firebase imports. Feature:
// event-order-pickers.

/// Customer mobile numbers are exactly 10 digits (same rule the billing screen
/// uses before it creates a customer).
bool isValidCustomerMobile(String value) =>
    RegExp(r'^\d{10}$').hasMatch(value.trim());

/// Price typed in a quick-add field: a positive number, else null.
double? parsePositivePrice(String value) {
  final v = double.tryParse(value.trim().replaceAll(',', '.'));
  if (v == null || v.isNaN || v <= 0) return null;
  return v;
}

/// Non-negative optional price: empty -> 0, invalid -> null.
double? parseOptionalPrice(String value) {
  final t = value.trim();
  if (t.isEmpty) return 0;
  final v = double.tryParse(t.replaceAll(',', '.'));
  if (v == null || v.isNaN || v < 0) return null;
  return v;
}

/// Whether the manual name / contact / address fields start open. A new order
/// starts with the picker only; an order that has a typed name but is not
/// linked to a saved customer (walk-in) opens the fields so it can be edited.
bool initialCustomerFieldsOpen({String? customerId, required String name}) {
  final linked = customerId != null && customerId.isNotEmpty;
  return !linked && name.trim().isNotEmpty;
}

/// "98xxxxxx12 • Main road" - the non-empty parts joined for a subtitle.
String customerSubtitle({String? mobile, String? address}) {
  final parts = <String>[
    if (mobile != null && mobile.trim().isNotEmpty) mobile.trim(),
    if (address != null && address.trim().isNotEmpty) address.trim(),
  ];
  return parts.join(' • ');
}

/// Case/space-insensitive product name key used to find an existing product
/// before quick add creates a new one.
String productNameKey(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
