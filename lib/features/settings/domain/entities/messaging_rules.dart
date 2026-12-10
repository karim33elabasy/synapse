import 'package:equatable/equatable.dart';

/// The clinic's messaging rules (specs/017 `messaging_settings`, decisions 1 and 2): when automatic messages may
/// go, how many reach one number a week, the test numbers and the emergency stop. The spending cap and the spend
/// lines are written by the server only (the cap by the Synapse team in the admin console).
class MessagingRules extends Equatable {
  const MessagingRules({
    required this.id,
    this.quietFrom = defaultQuietFrom,
    this.quietTo = defaultQuietTo,
    this.weeklyCap = defaultWeekly,
    this.weeklyMarketingCap = defaultWeeklyMarketing,
    this.dailySpendCapUsdMicro = defaultSpendCapUsdMicro,
    this.spendTodayUsdMicro = 0,
    this.spendMonthUsdMicro = 0,
    this.testNumbers = '',
    this.paused = false,
    this.pausedReason,
    this.egpPerUsd,
  });

  /// Decided defaults (spec.md "Decided" 1 and 2): quiet 22:00–09:00, 4 a week of which 2 marketing, USD 5 a day.
  static const int defaultQuietFrom = 22 * 60;
  static const int defaultQuietTo = 9 * 60;
  static const int defaultWeekly = 4;
  static const int defaultWeeklyMarketing = 2;
  static const int defaultSpendCapUsdMicro = 5000000;

  /// The weekly limits' range (the server's check).
  static const int maxWeekly = 50;

  /// "Rate now" a day per clinic: `ai_settings.rate_now_daily`, server-only and set by the Synapse team (research
  /// R22). Shown read-only; the server enforces its own value.
  static const int rateNowDaily = 30;

  /// At most five test numbers, in international form (the server's `_engine_test_numbers`).
  static const int maxTestNumbers = 5;
  static final RegExp _e164 = RegExp(r'^\+[0-9]{8,15}$');

  final String id;

  /// Minutes since midnight, clinic time; equal values mean no quiet hours.
  final int quietFrom;
  final int quietTo;
  final int weeklyCap;
  final int weeklyMarketingCap;
  final int dailySpendCapUsdMicro;

  /// Server-written, for the owner's line only (decision 2).
  final int spendTodayUsdMicro;
  final int spendMonthUsdMicro;

  /// Comma separated, as stored.
  final String testNumbers;
  final bool paused;
  final String? pausedReason;

  /// Pounds per dollar from the clinic's saved ad rates; null when none is saved (a guide is used).
  final double? egpPerUsd;

  /// Used for the pound figure of the cap when no rate is saved.
  static const double guideEgpPerUsd = 50;

  /// The cap in pounds, rounded to 10.
  int get capEgpApprox =>
      ((dailySpendCapUsdMicro / 1000000) * (egpPerUsd ?? guideEgpPerUsd) / 10).round() * 10;

  /// The weekly limits are whole numbers 0–50, marketing no more than the total.
  static bool limitsOk(int? weekly, int? marketing) =>
      weekly != null &&
      marketing != null &&
      weekly >= 0 &&
      weekly <= maxWeekly &&
      marketing >= 0 &&
      marketing <= weekly;

  /// The typed test numbers, cleaned (spaces dropped), or null when one is not a number in international form or
  /// there are more than five.
  static String? cleanTestNumbers(String text) {
    final List<String> parts = <String>[
      for (final String p in text.split(RegExp('[,،]')))
        if (p.trim().isNotEmpty) p.replaceAll(RegExp(r'\s'), ''),
    ];
    if (parts.length > maxTestNumbers || parts.any((String p) => !_e164.hasMatch(p))) {
      return null;
    }
    return parts.join(',');
  }

  /// Dollars with two decimals.
  static String usd(int micro) => (micro / 1000000).toStringAsFixed(2);

  MessagingRules withRate(double rate) => MessagingRules(
    id: id,
    quietFrom: quietFrom,
    quietTo: quietTo,
    weeklyCap: weeklyCap,
    weeklyMarketingCap: weeklyMarketingCap,
    dailySpendCapUsdMicro: dailySpendCapUsdMicro,
    spendTodayUsdMicro: spendTodayUsdMicro,
    spendMonthUsdMicro: spendMonthUsdMicro,
    testNumbers: testNumbers,
    paused: paused,
    pausedReason: pausedReason,
    egpPerUsd: rate,
  );

  MessagingRules copyWith({
    int? quietFrom,
    int? quietTo,
    int? weeklyCap,
    int? weeklyMarketingCap,
    String? testNumbers,
    bool? paused,
    String? Function()? pausedReason,
  }) => MessagingRules(
    id: id,
    quietFrom: quietFrom ?? this.quietFrom,
    quietTo: quietTo ?? this.quietTo,
    weeklyCap: weeklyCap ?? this.weeklyCap,
    weeklyMarketingCap: weeklyMarketingCap ?? this.weeklyMarketingCap,
    dailySpendCapUsdMicro: dailySpendCapUsdMicro,
    spendTodayUsdMicro: spendTodayUsdMicro,
    spendMonthUsdMicro: spendMonthUsdMicro,
    testNumbers: testNumbers ?? this.testNumbers,
    paused: paused ?? this.paused,
    pausedReason: pausedReason == null ? this.pausedReason : pausedReason(),
    egpPerUsd: egpPerUsd,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    quietFrom,
    quietTo,
    weeklyCap,
    weeklyMarketingCap,
    dailySpendCapUsdMicro,
    spendTodayUsdMicro,
    spendMonthUsdMicro,
    testNumbers,
    paused,
    pausedReason,
    egpPerUsd,
  ];
}
