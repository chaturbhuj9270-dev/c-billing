import 'package:c_billing/core/utils/list_ordering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ListOrdering', () {
    test('newestCreatedFirst puts later createdAt first', () {
      final older = DateTime(2024, 1, 1);
      final newer = DateTime(2024, 6, 1);
      final items = [
        (created: older, name: 'A'),
        (created: newer, name: 'B'),
      ]..sort(
          (a, b) => ListOrdering.newestCreatedFirst(
            a.created,
            b.created,
            tieBreak: () => a.name.compareTo(b.name),
          ),
        );
      expect(items.map((e) => e.name).toList(), ['B', 'A']);
    });

    test('newestCreatedFirst ties break by name ascending', () {
      final same = DateTime(2024, 3, 1);
      final items = [
        (created: same, name: 'Zed'),
        (created: same, name: 'Amy'),
      ]..sort(
          (a, b) => ListOrdering.newestCreatedFirst(
            a.created,
            b.created,
            tieBreak: () => a.name.compareTo(b.name),
          ),
        );
      expect(items.map((e) => e.name).toList(), ['Amy', 'Zed']);
    });

    test('newestDatedFirst uses business date then created', () {
      final day1 = DateTime(2024, 1, 10);
      final day2 = DateTime(2024, 1, 11);
      final morning = DateTime(2024, 1, 11, 9);
      final evening = DateTime(2024, 1, 11, 18);
      final items = [
        (date: day1, created: day1, id: 'old-day'),
        (date: day2, created: morning, id: 'same-day-am'),
        (date: day2, created: evening, id: 'same-day-pm'),
      ]..sort(
          (a, b) => ListOrdering.newestDatedFirst(
            aDate: a.date,
            bDate: b.date,
            aCreated: a.created,
            bCreated: b.created,
          ),
        );
      expect(items.map((e) => e.id).toList(), [
        'same-day-pm',
        'same-day-am',
        'old-day',
      ]);
    });
  });
}
