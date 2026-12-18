/// Pure helpers for typed payment / advance fields.
///
/// Caps the entered amount at [maxAmount] (pending, due, bill total, etc.).
/// Does **not** compute pending or write ledgers — UI + existing writers only.
class PaymentAmountLiveClampResult {
  /// Parsed raw number (0 if blank / unparsable).
  final double parsed;

  /// Value after ceiling clamp into `[0, maxAmount]`.
  final double clamped;

  /// True when typed value was above [maxAmount] (before clamp).
  final bool exceeded;

  /// When [exceeded], text to put back into the field (2 dp, no ₹).
  final String? cappedDisplayText;

  const PaymentAmountLiveClampResult({
    required this.parsed,
    required this.clamped,
    required this.exceeded,
    this.cappedDisplayText,
  });
}

/// Shared payment amount input policy (billing Adjustments pattern).
abstract final class PaymentAmountInput {
  /// Same tolerance as supplier / receive-payment split helpers.
  static const double epsilon = 0.009;

  /// Parse typed amount; strips commas. Empty / invalid → null.
  static double? tryParse(String raw) {
    final t = raw.replaceAll(',', '').trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  /// Whether [requested] is above [maxAmount] (beyond [epsilon]).
  static bool exceeds({
    required double requested,
    required double maxAmount,
  }) {
    final max = maxAmount < 0 ? 0.0 : maxAmount;
    return requested > max + epsilon;
  }

  /// Clamp into `[0, maxAmount]` for display / state (negatives → 0).
  static double clampToMax({
    required double requested,
    required double maxAmount,
  }) {
    final max = maxAmount < 0 ? 0.0 : maxAmount;
    if (requested < 0) return 0;
    if (requested > max + epsilon) return max;
    return requested;
  }

  /// Submit / commit clamp: blank / tiny → 0; else [clampToMax].
  static double clampPaymentAmount({
    required double requested,
    required double maxAmount,
  }) {
    if (requested <= epsilon) return 0;
    return clampToMax(requested: requested, maxAmount: maxAmount);
  }

  /// Live-typing clamp matching billing Adjustments:
  /// if over max, rewrite field to max (2 dp) and flag [exceeded].
  static PaymentAmountLiveClampResult liveClamp({
    required String rawText,
    required double maxAmount,
  }) {
    final parsed = tryParse(rawText) ?? 0.0;
    final exceeded = exceeds(requested: parsed, maxAmount: maxAmount);
    final clamped = clampToMax(requested: parsed, maxAmount: maxAmount);
    return PaymentAmountLiveClampResult(
      parsed: parsed,
      clamped: clamped,
      exceeded: exceeded,
      cappedDisplayText: exceeded ? clamped.toStringAsFixed(2) : null,
    );
  }
}
