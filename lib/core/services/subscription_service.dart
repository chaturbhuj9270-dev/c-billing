import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/services/startup_answer.dart';

/// Pricing from backend (`app_config/subscription`).
///
/// - [amount] original / list price
/// - [offerAmount] discounted price when [offerEnabled] is true
/// - Charge / primary display uses [payableAmount]
class SubscriptionPricing {
  final double amount;
  final double offerAmount;
  final bool offerEnabled;
  final String currency;
  final int durationDays;

  const SubscriptionPricing({
    required this.amount,
    required this.offerAmount,
    required this.offerEnabled,
    required this.currency,
    required this.durationDays,
  });

  /// Offline / pre-fetch defaults (must match Cloud Function defaults).
  static const SubscriptionPricing defaults = SubscriptionPricing(
    amount: 9999,
    offerAmount: 7999,
    offerEnabled: true,
    currency: 'INR',
    durationDays: 365,
  );

  static final NumberFormat _inr = NumberFormat.decimalPattern('en_IN');

  /// Amount the user actually pays.
  double get payableAmount =>
      offerEnabled && offerAmount > 0 ? offerAmount : amount;

  /// Show struck-through original + offer price.
  bool get showOffer => offerEnabled && offerAmount > 0;

  String get amountDisplay => _inr.format(amount.round());
  String get offerAmountDisplay => _inr.format(offerAmount.round());
  String get payableAmountDisplay => _inr.format(payableAmount.round());
  String get priceLabel => '₹$payableAmountDisplay';
  String get originalPriceLabel => '₹$amountDisplay';
  String get monthlyDisplay =>
      _inr.format((payableAmount / 12).round().clamp(1, payableAmount.round()));

  static bool _parseBool(dynamic value, {required bool fallback}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (const ['true', '1', 'yes', 'y'].contains(normalized)) return true;
      if (const ['false', '0', 'no', 'n'].contains(normalized)) return false;
    }
    return fallback;
  }

  factory SubscriptionPricing.fromMap(Map<String, dynamic> data) {
    final durationDays = (data['durationDays'] as num?)?.toInt();
    final currency = data['currency'] as String?;
    final hasOfferAmount = data['offerAmount'] != null;
    final hasLegacyRegular = data['regularAmount'] != null;

    late final double amount;
    late final double offerAmount;
    late final bool offerEnabled;

    if (hasOfferAmount) {
      // New schema: amount = original, offerAmount = offer.
      final parsedAmount = (data['amount'] as num?)?.toDouble();
      final parsedOffer = (data['offerAmount'] as num?)?.toDouble();
      amount = (parsedAmount != null && parsedAmount > 0)
          ? parsedAmount
          : SubscriptionPricing.defaults.amount;
      offerAmount = (parsedOffer != null && parsedOffer > 0)
          ? parsedOffer
          : SubscriptionPricing.defaults.offerAmount;
      offerEnabled = _parseBool(
        data['offerEnabled'],
        fallback: SubscriptionPricing.defaults.offerEnabled,
      );
    } else if (hasLegacyRegular) {
      // Legacy: amount was charge, regularAmount was list price.
      final parsedCharge = (data['amount'] as num?)?.toDouble();
      final parsedList = (data['regularAmount'] as num?)?.toDouble();
      amount = (parsedList != null && parsedList > 0)
          ? parsedList
          : SubscriptionPricing.defaults.amount;
      offerAmount = (parsedCharge != null && parsedCharge > 0)
          ? parsedCharge
          : SubscriptionPricing.defaults.offerAmount;
      offerEnabled = _parseBool(data['offerEnabled'], fallback: true);
    } else {
      final parsedAmount = (data['amount'] as num?)?.toDouble();
      amount = (parsedAmount != null && parsedAmount > 0)
          ? parsedAmount
          : SubscriptionPricing.defaults.amount;
      offerAmount = amount;
      offerEnabled = _parseBool(data['offerEnabled'], fallback: false);
    }

    return SubscriptionPricing(
      amount: amount,
      offerAmount: offerAmount,
      offerEnabled: offerEnabled,
      currency: (currency != null && currency.trim().isNotEmpty)
          ? currency.trim().toUpperCase()
          : SubscriptionPricing.defaults.currency,
      durationDays: (durationDays != null && durationDays > 0)
          ? durationDays
          : SubscriptionPricing.defaults.durationDays,
    );
  }
}

/// Access fields read from a `users/{uid}` document.
typedef AccessDoc = ({DateTime? expiry, bool hardDeny, bool exists});

// Service to manage user subscription status.
//
// **Source of truth = Cloud Function `getSubscriptionAccess`** (server clock).
// Paid: `subscriptionExpiresAt` written only by Functions on payment verify.
// Trial timestamps no longer grant app access.
// Local cache stores the last server-issued paid expiresAt for offline use only —
// the app never invents a year end date itself while online.
class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();
  factory SubscriptionService() => _instance;
  SubscriptionService._internal();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  static const String _functionsRegion = 'asia-south1';

  FirebaseFunctions get _functions =>
      FirebaseFunctions.instanceFor(region: _functionsRegion);

  // Subscription price in INR
  static const double subscriptionPrice = 7999.0;

  // Display price (with thousands separator)
  static const String subscriptionPriceDisplay = '7,999';

  // Paid subscription validity duration
  static const Duration subscriptionDuration = Duration(days: 365);

  // Kept for public API / older callers. Trial no longer grants access.
  static const Duration freeTrialDuration = Duration(days: 30);
  static const Duration trialDuration = freeTrialDuration;

  static const String statusTrial = 'trial';
  static const String statusActive = 'active';
  static const String statusInactive = 'inactive';

  SubscriptionPricing _pricing = SubscriptionPricing.defaults;
  bool _pricingLoaded = false;

  /// In-memory cache for getSubscriptionAccess — splash/login/rechecks share one
  /// Cloud Function invoke within [accessCacheTtl] instead of re-hitting every time.
  /// 45m keeps invoke volume tiny for always-on shops (force: true still bypasses).
  static const Duration accessCacheTtl = Duration(minutes: 45);
  Map<String, dynamic>? _cachedAccess;
  DateTime? _cachedAccessAt;
  String? _cachedAccessUid;

  /// Latest known pricing (defaults until [fetchPricing] succeeds).
  SubscriptionPricing get pricing => _pricing;

  static const String _prefsExpiryKeyPrefix = 'sub_access_expiry_';
  static const String _prefsSourceKeyPrefix = 'sub_access_source_';

  // Get current user ID (auth uid for trial ownership; tenant for shop data)
  String? get _userId => TenantContext.dataOwnerIdOrNull;

  String? get _authUid => FirebaseAuth.instance.currentUser?.uid;

  /// Prefer auth uid for caching trial — employees share dataOwner but trial
  /// is on the shop owner's user doc; cache key still uses owner when known.
  String? get _cacheUid => _userId ?? _authUid;

  /// Loads offer price from Cloud Function (seeds/migrates Firestore), then
  /// Firestore, then local defaults. Safe to call repeatedly; caches until
  /// [force] is true.
  Future<SubscriptionPricing> fetchPricing({bool force = false}) async {
    if (_pricingLoaded && !force) return _pricing;

    // Prefer callable so server can seed / migrate app_config/subscription
    // (e.g. 4999 → 7999). Direct Firestore reads alone never bump stale docs.
    try {
      final callable = _functions.httpsCallable('getSubscriptionPricing');
      final result = await callable.call().timeout(const Duration(seconds: 12));
      final data = Map<String, dynamic>.from(result.data as Map);
      _pricing = _pricingOrDefaultIfLegacy(
        SubscriptionPricing.fromMap(data),
      );
      _pricingLoaded = true;
      debugPrint(
        '[SubscriptionService] Pricing from Cloud Function: '
        '${_pricing.priceLabel}',
      );
      return _pricing;
    } catch (e) {
      debugPrint('[SubscriptionService] Cloud Function pricing failed: $e');
    }

    try {
      final doc = await _firestore
          .collection('app_config')
          .doc('subscription')
          .get()
          .timeout(const Duration(seconds: 8));

      if (doc.exists && doc.data() != null) {
        _pricing = _pricingOrDefaultIfLegacy(
          SubscriptionPricing.fromMap(doc.data()!),
        );
        _pricingLoaded = true;
        debugPrint(
          '[SubscriptionService] Pricing from Firestore: '
          'payable=${_pricing.priceLabel} original=${_pricing.originalPriceLabel} '
          'offerEnabled=${_pricing.offerEnabled}',
        );
        return _pricing;
      }
    } catch (e) {
      debugPrint('[SubscriptionService] Firestore pricing read failed: $e');
    }

    debugPrint('[SubscriptionService] Pricing fetch failed, using defaults');
    _pricing = SubscriptionPricing.defaults;
    return _pricing;
  }

  /// Remote `app_config` may still have an old offer (₹3999 / ₹4999) until
  /// Functions migrate it — prefer current local defaults so the paywall matches.
  static SubscriptionPricing _pricingOrDefaultIfLegacy(
    SubscriptionPricing remote,
  ) {
    const staleOffers = {3999, 4999};
    final remoteOffer = remote.offerAmount.round();
    if (staleOffers.contains(remoteOffer) &&
        !staleOffers.contains(SubscriptionPricing.defaults.offerAmount.round())) {
      return SubscriptionPricing.defaults;
    }
    return remote;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  bool _isActiveExpiry(DateTime? expiry) {
    if (expiry == null) return false;
    return DateTime.now().isBefore(expiry);
  }

  Future<void> _cacheAccessExpiry(DateTime expiry, {required String source}) async {
    final uid = _cacheUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefsExpiryKeyPrefix$uid', expiry.toIso8601String());
      await prefs.setString('$_prefsSourceKeyPrefix$uid', source);
    } catch (e) {
      debugPrint('[SubscriptionService] Cache write failed: $e');
    }
  }

  Future<DateTime?> _cachedAccessExpiry() async {
    final uid = _cacheUid;
    if (uid == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final source = prefs.getString('$_prefsSourceKeyPrefix$uid');
      if (source == 'trial') return null;
      final raw = prefs.getString('$_prefsExpiryKeyPrefix$uid');
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    } catch (e) {
      debugPrint('[SubscriptionService] Cache read failed: $e');
      return null;
    }
  }

  /// Fast offline check used by splash timeouts — never hits the network.
  Future<bool> hasOfflineEntitlement() =>
      _allowFromLocalFallbacks(reason: 'offline-only');

  // Last access expiry confirmed from Firestore by the ledger-line builds.
  static const String _lastExpiryKeyPrefix = 'subscription_last_expiry_';

  /// True when this device last confirmed a paid window that has not
  /// yet ended. Used only when the server cannot be reached at all, so a
  /// slow or offline start does not lock out a paying customer.
  Future<bool> isWithinLastKnownWindow([String? userId]) async {
    final doc = await _accessFromUserDoc(cacheOnly: true);
    if (doc != null && doc.exists) {
      // Cached owner doc is authoritative: leftover trial prefs must not
      // resurrect access after trial windows stopped granting entry.
      return _allowFromUserDoc(doc);
    }
    if (await hasOfflineEntitlement()) return true;
    final uid = userId ?? _cacheUid;
    if (uid == null) return false;
    return lastKnownWindowOpen(uid);
  }

  /// Static so it can run without building the service (no Firebase needed).
  /// Trial-sourced caches never unlock the app.
  static Future<bool> lastKnownWindowOpen(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final source = prefs.getString('$_prefsSourceKeyPrefix$userId');
      if (source == 'trial') return false;
      final millis = prefs.getInt('$_lastExpiryKeyPrefix$userId');
      if (millis != null &&
          DateTime.now().isBefore(
            DateTime.fromMillisecondsSinceEpoch(millis),
          )) {
        return true;
      }
      final raw = prefs.getString('$_prefsExpiryKeyPrefix$userId');
      final cached = raw == null ? null : DateTime.tryParse(raw);
      return cached != null && DateTime.now().isBefore(cached);
    } catch (_) {
      return false;
    }
  }

  /// Access expiry from a `users/{uid}` document. Must match
  /// `resolveSubscriptionAccess` in functions/index.js: paid windows only.
  /// `subscriptionDate` counts as a paid year only when status is `active`
  /// (older trial builds also wrote it as the trial start).
  /// Status `inactive` (any casing) is a hard deny — returns null even if
  /// leftover `subscriptionExpiresAt` / trial fields remain.
  /// Trial timestamps never grant access.
  static DateTime? accessExpiryFromUserData(
    Map<String, dynamic> data, {
    DateTime? authCreatedAt,
    DateTime? now,
  }) {
    final status = data['subscriptionStatus']?.toString().toLowerCase();
    if (status == statusInactive) return null;

    final subDate = _parseDate(data['subscriptionDate']);
    final trialStartedAt = _parseDate(data['trialStartedAt']);
    final createdAt = _parseDate(data['createdAt']);

    final paidExpires = _parseDate(data['subscriptionExpiresAt']);
    if (paidExpires != null) return paidExpires;

    if (status == statusActive) {
      final start = subDate ?? trialStartedAt ?? createdAt ?? now ?? DateTime.now();
      return start.add(subscriptionDuration);
    }

    return null;
  }

  /// True when the user doc explicitly revokes access (admin Inactive).
  static bool isInactiveUserData(Map<String, dynamic> data) {
    final status = data['subscriptionStatus']?.toString().toLowerCase();
    return status == statusInactive;
  }

  /// Drop in-memory + SharedPreferences entitlement so offline cannot
  /// resurrect access after a definitive server/doc deny.
  Future<void> clearAccessCache() async {
    _cachedAccess = null;
    _cachedAccessAt = null;
    _cachedAccessUid = null;
    final uid = _cacheUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefsExpiryKeyPrefix$uid');
      await prefs.remove('$_prefsSourceKeyPrefix$uid');
      await prefs.remove('$_lastExpiryKeyPrefix$uid');
    } catch (e) {
      debugPrint('[SubscriptionService] Cache clear failed: $e');
    }
  }

  /// Reads the data owner's user document (server first, then the Firestore
  /// offline cache) and caches the resulting expiry. Returns null when the
  /// document cannot be read at all, so callers fall back to local caches.
  ///
  /// [hardDeny] is true when the doc exists and status is Inactive — callers
  /// must not fall through to leftover trial caches.
  Future<({DateTime? expiry, bool hardDeny, bool exists})?> _accessFromUserDoc({
    bool cacheOnly = false,
  }) async {
    final uid = _userId ?? _authUid;
    if (uid == null) return null;
    final ref = _firestore.collection('users').doc(uid);

    DocumentSnapshot<Map<String, dynamic>>? snap;
    if (!cacheOnly) {
      try {
        snap = await ref
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 6));
      } catch (e) {
        debugPrint('[SubscriptionService] User doc server read failed: $e');
      }
    }
    if (snap == null) {
      try {
        snap = await ref
            .get(const GetOptions(source: Source.cache))
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        return null;
      }
    }

    if (!snap.exists) {
      // No profile yet: unpaid until a paid subscription is activated.
      return (expiry: null, hardDeny: false, exists: false);
    }
    final data = snap.data();
    if (data == null) {
      return (expiry: null, hardDeny: false, exists: true);
    }
    if (isInactiveUserData(data)) {
      debugPrint('[SubscriptionService] User doc status inactive — hard deny');
      return (expiry: null, hardDeny: true, exists: true);
    }
    final expiry = accessExpiryFromUserData(
      data,
      authCreatedAt: FirebaseAuth.instance.currentUser?.metadata.creationTime,
    );
    debugPrint('[SubscriptionService] User doc access expiry: $expiry');
    return (expiry: expiry, hardDeny: false, exists: true);
  }

  Future<bool> _allowFromUserDoc(
    ({DateTime? expiry, bool hardDeny, bool exists})? doc,
  ) async {
    if (doc == null || doc.hardDeny) return false;
    final expiry = doc.expiry;
    if (!_isActiveExpiry(expiry)) return false;
    await _cacheAccessExpiry(expiry!, source: 'user-doc');
    return true;
  }

  /// Splash / session restore gate: when offline says yes, still ask the
  /// server with a short budget so admin Inactive revoke wins. Timeout or
  /// unreachable network keeps offline entitlement (fail-open for valid users).
  ///
  /// [pending] is an answer already requested with [fetchAccessFromApi].
  /// [warmBudget] is the wait for a device with a confirmed paid window: the
  /// user document read from the server is enough to open, because it follows
  /// the same rules as the function. The full check always finishes, and
  /// [onLateDeny] runs when it denies access after the app was opened.
  Future<bool> isSubscriptionValidQuick({
    Duration networkBudget = const Duration(seconds: 5),
    Duration? warmBudget,
    Future<Map<String, dynamic>?>? pending,
    void Function()? onLateDeny,
  }) async {
    Future<Map<String, dynamic>?> ask() =>
        pending ?? fetchAccessFromApi(force: true);

    if (await hasOfflineEntitlement()) {
      final doc = _accessFromUserDoc();
      return warmAccessAnswer(
        full: _decideAccess(ask, userDoc: doc),
        documentAllows: doc.then(
          (d) => d != null && !d.hardDeny && _isActiveExpiry(d.expiry),
        ),
        budget: warmBudget ?? networkBudget,
        lastKnown: isWithinLastKnownWindow,
        onLateDeny: onLateDeny,
      );
    }

    try {
      return await _decideAccess(ask).timeout(
        networkBudget,
        onTimeout: () {
          debugPrint(
            '[SubscriptionService] Quick check timed out after '
            '${networkBudget.inSeconds}s — using last known window',
          );
          return isWithinLastKnownWindow();
        },
      );
    } catch (e) {
      debugPrint('[SubscriptionService] Quick check failed: $e');
      return isWithinLastKnownWindow();
    }
  }

  Future<bool> _allowFromLocalFallbacks({String reason = ''}) async {
    final cached = await _cachedAccessExpiry();
    if (_isActiveExpiry(cached)) {
      debugPrint(
        '[SubscriptionService] Allowing via local cache (expires: $cached) [$reason]',
      );
      return true;
    }

    debugPrint(
      '[SubscriptionService] No local paid access [$reason] (cached: $cached)',
    );
    return false;
  }

  /// Ask Cloud Functions for access using **server time + server-written expiry**.
  ///
  /// Cached in memory for [accessCacheTtl] so splash → login → dashboard does
  /// not invoke the callable (and its Firestore reads) three times in a row.
  Future<Map<String, dynamic>?> fetchAccessFromApi({bool force = false}) async {
    final now = DateTime.now();
    final uid = _authUid;
    if (!force &&
        _cachedAccess != null &&
        _cachedAccessAt != null &&
        uid != null &&
        _cachedAccessUid == uid &&
        now.difference(_cachedAccessAt!) < accessCacheTtl) {
      return Map<String, dynamic>.from(_cachedAccess!);
    }
    try {
      final callable = _functions.httpsCallable('getSubscriptionAccess');
      final result = await callable.call().timeout(const Duration(seconds: 8));
      final raw = result.data;
      if (raw is! Map) return null;
      final mapped = Map<String, dynamic>.from(raw);
      _cachedAccess = mapped;
      _cachedAccessAt = now;
      _cachedAccessUid = uid;
      return Map<String, dynamic>.from(mapped);
    } catch (e) {
      debugPrint('[SubscriptionService] getSubscriptionAccess failed: $e');
      return null;
    }
  }

  // Check if user's paid subscription is valid.
  // Online: trust API only. Offline: last server-issued paid expiresAt (never invent).
  // [force] bypasses the in-memory API cache (splash revoke recheck).
  Future<bool> isSubscriptionValid({bool force = false}) =>
      _decideAccess(() => fetchAccessFromApi(force: force));

  /// Same decision and fallbacks as [isSubscriptionValid], using an answer that
  /// was already requested with [fetchAccessFromApi] (sign-in asks early).
  ///
  /// The user document follows the same rules as the function, so when it shows
  /// a paid window first, that opens the app. The function still has the last
  /// word: [onLateDeny] runs when it denies after the app was opened.
  /// [userDoc] is the owner's document from [readAccessDoc], if already asked.
  Future<bool> isValidFromPendingAccess(
    Future<Map<String, dynamic>?> pending, {
    Future<AccessDoc?>? userDoc,
    void Function()? onLateDeny,
  }) {
    final doc = userDoc ?? _accessFromUserDoc();
    return warmAccessAnswer(
      full: _decideAccess(() => pending, userDoc: doc),
      documentAllows: doc.then(
        (d) => d != null && !d.hardDeny && _isActiveExpiry(d.expiry),
      ),
      budget: const Duration(seconds: 14),
      lastKnown: isWithinLastKnownWindow,
      onLateDeny: onLateDeny,
    );
  }

  /// Access fields of the signed-in user's document.
  Future<AccessDoc?> readAccessDoc() => _accessFromUserDoc();

  Future<bool> _decideAccess(
    Future<Map<String, dynamic>?> Function() askApi, {
    Future<({DateTime? expiry, bool hardDeny, bool exists})?>? userDoc,
  }) async {
    try {
      if (FirebaseAuth.instance.currentUser == null && _userId == null) {
        debugPrint(
          '[SubscriptionService] No user logged in - subscription required',
        );
        return false;
      }

      // Read the user doc alongside the API so a missing or slow function
      // does not add its own delay before the fallback answer.
      final docFuture = userDoc ?? _accessFromUserDoc();
      final api = await askApi();
      if (api != null) {
        unawaited(docFuture.then((_) {}, onError: (Object _, StackTrace _) {}));
        final allowed = api['allowed'] == true;
        final expiresRaw = api['expiresAt']?.toString();
        final expiresAt =
            expiresRaw != null ? DateTime.tryParse(expiresRaw) : null;
        final source = api['source']?.toString() ?? 'api';
        if (allowed) {
          if (expiresAt != null) {
            await _cacheAccessExpiry(expiresAt, source: source);
          }
        } else {
          // Definitive deny (Inactive / expired) — drop offline entitlement.
          await clearAccessCache();
        }
        debugPrint(
          '[SubscriptionService] API access allowed=$allowed '
          '(expires: $expiresAt, status: ${api['status']}, '
          'serverNow: ${api['serverNow']})',
        );
        return allowed;
      }

      final doc = await docFuture;
      // Explicit Inactive on the user doc — do not use leftover trial caches.
      if (doc?.hardDeny == true) {
        await clearAccessCache();
        return false;
      }

      // API down or not deployed — decide from the user document.
      if (await _allowFromUserDoc(doc)) return true;

      // Offline / API down — use last server-issued expiry only.
      if (await _allowFromLocalFallbacks(reason: 'api-unavailable')) {
        return true;
      }
      return isWithinLastKnownWindow();
    } catch (e) {
      debugPrint('[SubscriptionService] Error checking subscription: $e');
      if (await _allowFromLocalFallbacks(reason: 'unexpected-error')) {
        return true;
      }
      return isWithinLastKnownWindow();
    }
  }

  // Get access expiry date — prefers server API `expiresAt`.
  Future<DateTime?> getExpiryDate() async {
    try {
      final api = await fetchAccessFromApi();
      if (api != null) {
        final expiresRaw = api['expiresAt']?.toString();
        final expiresAt =
            expiresRaw != null ? DateTime.tryParse(expiresRaw) : null;
        if (expiresAt != null) {
          await _cacheAccessExpiry(
            expiresAt,
            source: api['source']?.toString() ?? 'api',
          );
          return expiresAt;
        }
      }
      final doc = await _accessFromUserDoc();
      if (doc?.expiry != null) return doc!.expiry;
      return await _cachedAccessExpiry();
    } catch (e) {
      debugPrint('[SubscriptionService] Error getting expiry date: $e');
      return await _cachedAccessExpiry();
    }
  }

  // Get remaining days in the paid subscription
  Future<int> getRemainingDays() async {
    final expiryDate = await getExpiryDate();
    if (expiryDate == null) return 0;

    final now = DateTime.now();
    if (now.isAfter(expiryDate)) return 0;
    return expiryDate.difference(now).inDays;
  }

  Future<bool> isOnFreeTrial() async {
    // Free trial is no longer offered.
    return false;
  }

  // Wait until Firestore reflects an active subscription (after Play verify).
  Future<bool> waitUntilActive({
    Duration timeout = const Duration(seconds: 20),
    Duration pollInterval = const Duration(seconds: 1),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (await isSubscriptionValid(force: true)) return true;
      await Future.delayed(pollInterval);
    }
    return await isSubscriptionValid(force: true);
  }

  // New users start unpaid (inactive) and must subscribe before app access.
  static Future<void> setInitialSubscription(String userId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'subscriptionDate': null,
        'subscriptionStatus': statusInactive,
      }, SetOptions(merge: true));

      debugPrint(
        '[SubscriptionService] Unpaid profile recorded for user: $userId',
      );
    } catch (e) {
      debugPrint('[SubscriptionService] Error setting initial unpaid profile: $e');
    }
  }

  /// Creates the owner `users/{uid}` unpaid profile when missing so first-time
  /// shop_details / settings writes have a users/{uid} document.
  ///
  /// No-op when the doc already exists (does not rewrite subscription fields).
  /// Does not grant trial or paid access.
  static Future<bool> ensureOwnerProfileForWrites(String userId) async {
    if (userId.isEmpty) return false;
    final ref = FirebaseFirestore.instance.collection('users').doc(userId);
    try {
      DocumentSnapshot<Map<String, dynamic>> snap;
      try {
        snap = await ref.get(const GetOptions(source: Source.server));
      } catch (_) {
        snap = await ref.get();
      }
      if (snap.exists) return true;

      // Create only. A merge of inactive fields onto an existing paid
      // profile is denied by subscriptionFieldsUnchanged and used to
      // surface as a shop-details permission error on first login.
      try {
        await ref.set({
          'subscriptionDate': null,
          'subscriptionStatus': statusInactive,
          'employeeLoginLimit': 1,
        });
      } catch (e) {
        debugPrint(
          '[SubscriptionService] Unpaid profile create skipped: $e',
        );
      }
      try {
        final again = await ref.get(const GetOptions(source: Source.server));
        return again.exists;
      } catch (_) {
        final again = await ref.get();
        return again.exists;
      }
    } catch (e) {
      debugPrint(
        '[SubscriptionService] ensureOwnerProfileForWrites failed: $e',
      );
      return false;
    }
  }

  /// Same repair splash runs after a restart: fresh ID token, tenant reload,
  /// and a forced `getSubscriptionAccess` so paid expiry is a Timestamp
  /// before the first shop_details write.
  static Future<String> prepareOwnerWrites() async {
    await AccessControlService.instance.ensureReadyForCurrentUser();
    final ownerId = TenantContext.dataOwnerId;
    try {
      await SubscriptionService().fetchAccessFromApi(force: true);
    } catch (e) {
      debugPrint('[SubscriptionService] Access repair before write failed: $e');
    }
    await ensureOwnerProfileForWrites(ownerId);
    return ownerId;
  }

  /// Kept for existing signup callers. Does not cache trial access.
  static Future<void> cacheTrialStartLocally(String userId, {DateTime? start}) async {
    // Free trial removed — unpaid users must see the subscription screen.
  }

  /// After paid activation, refresh local cache so offline stays unlocked.
  Future<void> cachePaidSubscriptionLocally(DateTime subscriptionDate) async {
    await _cacheAccessExpiry(
      subscriptionDate.add(subscriptionDuration),
      source: 'paid',
    );
  }

  /// Prefer caching the exact `expiresAt` returned by the payment verify API.
  Future<void> cacheServerExpiresAt(String? isoExpiresAt, {String source = 'paid'}) async {
    if (isoExpiresAt == null || isoExpiresAt.isEmpty) return;
    final parsed = DateTime.tryParse(isoExpiresAt);
    if (parsed == null) return;
    await _cacheAccessExpiry(parsed, source: source);
  }

  // Get subscription status details (API-first).
  Future<Map<String, dynamic>> getSubscriptionStatus() async {
    try {
      if (FirebaseAuth.instance.currentUser == null && _userId == null) {
        return {'isActive': false, 'message': 'Not logged in'};
      }

      final api = await fetchAccessFromApi();
      if (api != null) {
        final allowed = api['allowed'] == true;
        final expiresAt = api['expiresAt'] != null
            ? DateTime.tryParse(api['expiresAt'].toString())
            : null;
        final source = api['source']?.toString();
        if (expiresAt != null) {
          await _cacheAccessExpiry(expiresAt, source: source ?? 'api');
        }
        return {
          'isActive': allowed,
          'isTrial': false,
          'message': !allowed
              ? 'Subscription required'
              : 'Subscription active',
          'expiryDate': expiresAt,
          'remainingDays': api['remainingDays'] ?? 0,
          'serverNow': api['serverNow'],
          'source': source,
        };
      }

      final expiry = await _cachedAccessExpiry();
      final active = _isActiveExpiry(expiry);
      return {
        'isActive': active,
        'isTrial': false,
        'message': active
            ? 'Subscription active (offline)'
            : 'Unable to verify subscription',
        'expiryDate': expiry,
        'remainingDays': active && expiry != null
            ? expiry.difference(DateTime.now()).inDays
            : 0,
      };
    } catch (e) {
      debugPrint('[SubscriptionService] Error getting subscription status: $e');
      return {'isActive': false, 'message': 'Error checking subscription'};
    }
  }
}
