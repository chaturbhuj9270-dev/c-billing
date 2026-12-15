/// Shared newest-first ordering for list screens and offline controllers.
///
/// Inventory FIFO / payment-application / calendar (upcoming) sorts stay
/// elsewhere — this helper is only for "latest entry on top" lists.
class ListOrdering {
  ListOrdering._();

  /// Primary [created] descending; optional stable [tieBreak] (e.g. name).
  static int newestCreatedFirst(
    DateTime aCreated,
    DateTime bCreated, {
    int Function()? tieBreak,
  }) {
    final byCreated = bCreated.compareTo(aCreated);
    if (byCreated != 0) return byCreated;
    return tieBreak?.call() ?? 0;
  }

  /// Business date descending, then created descending (expenses, bills, returns).
  static int newestDatedFirst({
    required DateTime aDate,
    required DateTime bDate,
    required DateTime aCreated,
    required DateTime bCreated,
    int Function()? tieBreak,
  }) {
    final byDate = bDate.compareTo(aDate);
    if (byDate != 0) return byDate;
    final byCreated = bCreated.compareTo(aCreated);
    if (byCreated != 0) return byCreated;
    return tieBreak?.call() ?? 0;
  }
}
