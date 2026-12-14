/// Pure rules for the server MFA loginVerified stamp (no Firebase).
abstract final class LoginVerifiedPolicy {
  /// How long a successful verifyLoginOtp stamp remains valid for session claim.
  static const Duration validity = Duration(minutes: 15);

  /// Whether [verifiedAt] counts as a recent successful OTP for [now].
  static bool isRecent(DateTime? verifiedAt, {DateTime? now}) {
    if (verifiedAt == null) return false;
    final ref = now ?? DateTime.now();
    final age = ref.difference(verifiedAt);
    if (age.isNegative) {
      // Clock skew: treat slightly-future stamps as fresh.
      return age.abs() <= const Duration(minutes: 2);
    }
    return age <= validity;
  }
}
