import 'package:shared_preferences/shared_preferences.dart';

/// Persist expand/collapse for list-page overview cards (not Dashboard).
///
/// Default is collapsed so list pages keep more room for content on small screens.
class OverviewCollapsePrefs {
  OverviewCollapsePrefs._();

  static const bool defaultExpanded = false;

  static const String pageCustomers = 'customers';
  static const String pagePurchase = 'purchase';
  static const String pageAvailability = 'availability';
  static const String pageProducts = 'products';
  static const String pageSuppliers = 'suppliers';
  static const String pageCompanies = 'companies';
  static const String pageExpenses = 'expenses';
  static const String pageBills = 'bills';

  static String keyFor(String pageId) => 'overview_expanded_$pageId';

  /// Missing / null prefs mean collapsed (more list space by default).
  static bool resolveExpanded(bool? stored) => stored ?? defaultExpanded;

  static Future<bool> isExpanded(String pageId) async {
    final prefs = await SharedPreferences.getInstance();
    return resolveExpanded(prefs.getBool(keyFor(pageId)));
  }

  static Future<void> setExpanded(String pageId, bool expanded) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyFor(pageId), expanded);
  }
}
