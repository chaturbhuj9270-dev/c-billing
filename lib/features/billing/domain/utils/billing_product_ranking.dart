/// Order of the products in billing search: best sellers on top.
///
/// Display order only. Stock, prices, FIFO and the ledger never read this.
abstract final class BillingProductRanking {
  /// Sales older than this no longer count, so the order follows the season.
  static const Duration window = Duration(days: 90);

  /// How many products carry the "Top" label.
  static const int topCount = 10;

  /// Key of a product in the bill counts (billing groups products by name).
  static String keyOf(String productName) => productName.trim().toLowerCase();

  /// [billCounts] plus one new bill, without counting all bills again.
  static Map<String, int> withNewBill(
    Map<String, int> billCounts,
    Iterable<String> productNames,
  ) => {
    ...billCounts,
    for (final name in productNames.map(keyOf).toSet())
      name: (billCounts[name] ?? 0) + 1,
  };

  /// Most billed first, then A–Z.
  static List<T> bestSellersFirst<T>(
    Iterable<T> products, {
    required String Function(T product) nameOf,
    required Map<String, int> billCounts,
  }) =>
      _sorted(products, nameOf: nameOf, billCounts: billCounts, tier: (_) => 0);

  /// Search results: the exact code or name typed, then products whose name
  /// matches, then matches on company, category, location or composition.
  /// Best sellers lead each of the last two groups.
  static List<T> searchResults<T>(
    Iterable<T> matches, {
    required String query,
    required String Function(T product) nameOf,
    required int Function(T product) codeOf,
    required Map<String, int> billCounts,
  }) {
    final typed = keyOf(query);
    final code = int.tryParse(typed);
    return _sorted(
      matches,
      nameOf: nameOf,
      billCounts: billCounts,
      tier: (product) {
        final name = keyOf(nameOf(product));
        if (name == typed || (code != null && codeOf(product) == code)) {
          return 0;
        }
        return name.contains(typed) ? 1 : 2;
      },
    );
  }

  /// Names (see [keyOf]) of the [topCount] most billed of [productNames].
  static Set<String> topNames(
    Iterable<String> productNames,
    Map<String, int> billCounts,
  ) => {
    for (final name in bestSellersFirst(
      productNames.where((n) => (billCounts[keyOf(n)] ?? 0) > 0),
      nameOf: (n) => n,
      billCounts: billCounts,
    ).take(topCount))
      keyOf(name),
  };

  static List<T> _sorted<T>(
    Iterable<T> products, {
    required String Function(T product) nameOf,
    required Map<String, int> billCounts,
    required int Function(T product) tier,
  }) {
    final rows = [
      for (final product in products)
        (
          product: product,
          tier: tier(product),
          name: keyOf(nameOf(product)),
          bills: billCounts[keyOf(nameOf(product))] ?? 0,
        ),
    ];
    rows.sort((a, b) {
      if (a.tier != b.tier) return a.tier.compareTo(b.tier);
      if (a.bills != b.bills) return b.bills.compareTo(a.bills);
      return a.name.compareTo(b.name);
    });
    return [for (final row in rows) row.product];
  }
}
