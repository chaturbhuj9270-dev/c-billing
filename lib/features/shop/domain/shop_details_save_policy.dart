/// Pure helpers for Shop Details Save.
///
/// Cloud write is the source of truth. Local image-cache / print-column
/// follow-up must not turn a successful `shop_details/main` write into an
/// error toast. Firestore rules grant writes only when
/// `subscriptionExpiresAt` is a Timestamp (or status is active); ISO strings
/// are coerced by getSubscriptionAccess before the next save.
class ShopDetailsSavePolicy {
  ShopDetailsSavePolicy._();

  static const Duration cloudTimeout = Duration(seconds: 20);

  /// Keys written by Save Shop Details. Images stay on their own upload
  /// flows so a text save cannot push the document over Firestore's 1MB cap.
  static const List<String> textFieldKeys = [
    'shopName',
    'ownerName',
    'address',
    'pincode',
    'phone',
    'email',
    'gst',
    'isCompositionDealer',
    'shopType',
    'isPharmacy',
    'drugLicenceNo',
    'bankName',
    'accountNumber',
    'ifscCode',
    'accountHolderName',
    'upiId',
    'termsAndConditions',
    'updatedAt',
  ];

  static const List<String> imageFieldKeys = [
    'shopLogoBase64',
    'signatureBase64',
    'qrCodeBase64',
  ];

  static bool isPermissionDenied({String? code, String? message}) {
    final normalized = (code ?? '').toLowerCase();
    if (normalized == 'permission-denied') return true;
    return (message ?? '').toLowerCase().contains('permission');
  }

  static bool isUnavailable({String? code, String? message}) {
    final normalized = (code ?? '').toLowerCase();
    if (normalized == 'unavailable' ||
        normalized == 'deadline-exceeded' ||
        normalized == 'network-request-failed') {
      return true;
    }
    final text = (message ?? '').toLowerCase();
    return text.contains('unavailable') ||
        text.contains('unable to resolve host') ||
        text.contains('failed host lookup') ||
        text.contains('network');
  }

  /// After Firestore accepts the text/bank write, later local failures are
  /// logged and Save still reports success.
  static bool cloudWriteSucceededMeansSaved({
    required bool cloudWriteCompleted,
  }) =>
      cloudWriteCompleted;
}
