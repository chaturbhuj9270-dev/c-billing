import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';

/// Why the server could not do what was asked.
enum ReminderProblem {
  notStarted,
  noInternet,
  noAccess,
  outsideHours,
  shopDetails,

  /// The request was sent but no answer came back.
  noAnswer,
  other,
}

class ReminderException implements Exception {
  const ReminderException(this.problem);
  final ReminderProblem problem;

  @override
  String toString() => 'ReminderException(${problem.name})';
}

class ReminderSchedule {
  const ReminderSchedule({
    this.enabled = true,
    this.weekly = true,
    this.day = 1,
    this.hour = 10,
    this.minAmount = 0,
    this.language = 'en',
  });

  final bool enabled;
  final bool weekly;

  /// Monday 1 … Sunday 7, or the date 1 … 28.
  final int day;
  final int hour;
  final double minAmount;

  /// en, hi or mr.
  final String language;

  ReminderSchedule copyWith({
    bool? enabled,
    bool? weekly,
    int? day,
    int? hour,
    double? minAmount,
    String? language,
  }) => ReminderSchedule(
    enabled: enabled ?? this.enabled,
    weekly: weekly ?? this.weekly,
    day: day ?? this.day,
    hour: hour ?? this.hour,
    minAmount: minAmount ?? this.minAmount,
    language: language ?? this.language,
  );

  static ReminderSchedule? fromMap(Object? raw) {
    if (raw is! Map) return null;
    return ReminderSchedule(
      enabled: raw['enabled'] == true,
      weekly: raw['frequency'] != 'monthly',
      day: _int(raw['day'], 1),
      hour: _int(raw['hour'], 10),
      minAmount: _double(raw['minAmount']),
      language: '${raw['language'] ?? 'en'}',
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'frequency': weekly ? 'weekly' : 'monthly',
    'day': day,
    'hour': hour,
    'minAmount': minAmount,
    'language': language,
  };
}

class ReminderMessage {
  const ReminderMessage({
    required this.name,
    required this.amount,
    required this.status,
    required this.at,
  });

  final String name;
  final double amount;
  final String status;
  final DateTime at;
}

class ReminderStatus {
  const ReminderStatus({
    required this.ready,
    required this.paused,
    required this.isOwner,
    required this.left,
    required this.schedule,
    required this.agreed,
    required this.history,
    this.lastRunAt,
    this.lastSent = 0,
    this.lastNotSent = 0,
  });

  final bool ready;
  final bool paused;
  final bool isOwner;

  /// Messages this shop can still send this month.
  final int left;
  final ReminderSchedule? schedule;

  /// Customer id to the mobile number the agreement was given for.
  final Map<String, String> agreed;
  final List<ReminderMessage> history;
  final DateTime? lastRunAt;
  final int lastSent;
  final int lastNotSent;

  factory ReminderStatus.fromMap(Map raw) {
    final lastRun = raw['lastRun'] is Map ? raw['lastRun'] as Map : null;
    final skipped = lastRun?['skipped'];
    final left = _int(raw['monthlyLimit'], 0) - _int(raw['monthCount'], 0);
    return ReminderStatus(
      ready: raw['ready'] == true,
      paused: raw['paused'] == true,
      isOwner: raw['isOwner'] == true,
      left: left < 0 ? 0 : left,
      schedule: ReminderSchedule.fromMap(raw['schedule']),
      agreed: _agreed(raw['agreed']),
      history: [
        for (final m in raw['history'] is List ? raw['history'] as List : [])
          if (m is Map)
            ReminderMessage(
              name: '${m['name'] ?? ''}',
              amount: _double(m['amount']),
              status: '${m['status'] ?? ''}',
              at: DateTime.fromMillisecondsSinceEpoch(_int(m['at'], 0)),
            ),
      ],
      lastRunAt: lastRun == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(_int(lastRun['at'], 0)),
      lastSent: _int(lastRun?['sent'], 0),
      lastNotSent:
          _int(lastRun?['failed'], 0) +
          (skipped is Map
              ? skipped.values.fold<int>(0, (sum, n) => sum + _int(n, 0))
              : _int(skipped, 0)),
    );
  }

  ReminderStatus withAgreed(Map<String, String> agreed) => ReminderStatus(
    ready: ready,
    paused: paused,
    isOwner: isOwner,
    left: left,
    schedule: schedule,
    agreed: agreed,
    history: history,
    lastRunAt: lastRunAt,
    lastSent: lastSent,
    lastNotSent: lastNotSent,
  );
}

class ReminderResult {
  const ReminderResult({required this.sent, required this.reasons});

  final int sent;

  /// Customer id to the reason why no reminder went out.
  final Map<String, String> reasons;
}

int _int(Object? value, int fallback) =>
    value is num ? value.toInt() : fallback;
double _double(Object? value) => value is num ? value.toDouble() : 0;
Map<String, String> _agreed(Object? raw) => {
  if (raw is Map)
    for (final e in raw.entries) '${e.key}': '${e.value}',
};

typedef ReminderCall =
    Future<Object?> Function(
      String name,
      Map<String, dynamic> data,
      Duration timeout,
    );

/// Asks the server to send pending-amount reminders on WhatsApp.
///
/// The server reads the ledger and sends; nothing is written on this phone and
/// nothing is queued to go out later.
class WhatsAppReminderService {
  WhatsAppReminderService({ReminderCall? call}) : _call = call ?? _callServer;

  final ReminderCall _call;

  /// Most customers one request may hold.
  static const int maxPerSend = 200;

  static Future<Object?> _callServer(
    String name,
    Map<String, dynamic> data,
    Duration timeout,
  ) async {
    final result = await FirebaseFunctions.instanceFor(region: 'asia-south1')
        .httpsCallable(name, options: HttpsCallableOptions(timeout: timeout))
        .call<Object?>(data);
    return result.data;
  }

  /// India mobile number as 91XXXXXXXXXX, or "" when it is not one.
  /// Same rule as normalizePhone in functions/whatsapp_rules.js.
  static String mobile(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) digits = '91$digits';
    return RegExp(r'^91[6-9]\d{9}$').hasMatch(digits) ? digits : '';
  }

  /// Message language for the language of the app.
  static String languageCode(String appLanguage) => switch (appLanguage) {
    'Hindi' => 'hi',
    'Marathi' => 'mr',
    _ => 'en',
  };

  Future<ReminderStatus> status() async =>
      ReminderStatus.fromMap(await _ask('getReminderStatus', const {}));

  /// Returns the agreements after the change.
  Future<Map<String, String>> save({
    ReminderSchedule? schedule,
    List<String> agree = const [],
    List<String> disagree = const [],
  }) async {
    final answer = await _ask('saveReminderSettings', {
      if (schedule != null) 'schedule': schedule.toMap(),
      if (agree.isNotEmpty) 'agree': agree,
      if (disagree.isNotEmpty) 'disagree': disagree,
    });
    return _agreed(answer['agreed']);
  }

  /// [amounts]: customer id to the amount on the screen. The server leaves out
  /// a customer whose amount is different there.
  Future<ReminderResult> send(
    Map<String, double> amounts, {
    required String language,
  }) async {
    final answer = await _ask('sendPendingReminders', {
      'items': [
        for (final e in amounts.entries) {'id': e.key, 'amount': e.value},
      ],
      'language': language,
    }, timeout: const Duration(minutes: 5));
    return ReminderResult(
      sent: _int(answer['sent'], 0),
      reasons: _agreed(answer['details']),
    );
  }

  Future<Map> _ask(
    String name,
    Map<String, dynamic> data, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final answer = await _call(name, data, timeout);
      if (answer is Map) return answer;
      throw const ReminderException(ReminderProblem.other);
    } on FirebaseFunctionsException catch (e) {
      throw ReminderException(problemOf(e.code, e.message));
    } on TimeoutException {
      throw const ReminderException(ReminderProblem.noAnswer);
    }
  }

  static ReminderProblem problemOf(String code, String? message) =>
      switch (code) {
        // The server part is not published yet.
        'not-found' || 'unimplemented' => ReminderProblem.notStarted,
        'permission-denied' || 'unauthenticated' => ReminderProblem.noAccess,
        'unavailable' => ReminderProblem.noInternet,
        'failed-precondition' => switch (message) {
          'not_ready' => ReminderProblem.notStarted,
          'outside_hours' => ReminderProblem.outsideHours,
          'shop_details' => ReminderProblem.shopDetails,
          _ => ReminderProblem.other,
        },
        'deadline-exceeded' ||
        'cancelled' ||
        'internal' ||
        'unknown' => ReminderProblem.noAnswer,
        _ => ReminderProblem.other,
      };
}
