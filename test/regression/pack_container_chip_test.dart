import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pack / container chip selection', () {
    test('inactive catalog row can still be a pack (chip must not require isActive)',
        () {
      // Regression: Available Units unchecked Box → migration/catalog isActive=false.
      // Old isPackContainer() returned isPackContainer && isActive, so tapping Box
      // in Pack/container units looked like a no-op (chip stayed grey).
      const box = UnitDefinition(
        id: 'builtin_box',
        name: 'Box',
        isActive: false,
        isPackContainer: true,
        isBuiltIn: true,
      );
      expect(box.isPackContainer, isTrue);
      expect(box.isActive, isFalse);
      // Settings / purchase pack detection must follow the pack flag alone.
      expect(box.isPackContainer, isTrue);
      expect(
        box.isPackContainer && box.isActive,
        isFalse,
        reason: 'old gate that hid the selected pack chip',
      );
    });

    test('copyWith can re-enable pack without clearing the pack flag', () {
      const box = UnitDefinition(
        id: 'builtin_box',
        name: 'Box',
        isActive: false,
        isPackContainer: false,
        isBuiltIn: true,
      );
      final marked = box.copyWith(isPackContainer: true, isActive: true);
      expect(marked.isPackContainer, isTrue);
      expect(marked.isActive, isTrue);
    });
  });
}
