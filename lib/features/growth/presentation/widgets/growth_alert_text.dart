import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// The words and the place of each Growth alert (ui-contract "Alerts", FR-031): the sentence with its numbers, the
/// action's label and the route it opens. Used by the dashboard's strip and by the bell (GrowthAlertsBridge).
abstract final class GrowthAlertText {
  static String _s(GrowthAlert a, String k) => '${a.numbers[k] ?? ''}';

  static int _i(GrowthAlert a, String k) {
    final Object? v = a.numbers[k];
    return v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
  }

  static String _quality(Object? q) => switch (q) {
    'high' => GrowthStrings.qualityHigh,
    'medium' => GrowthStrings.qualityMedium,
    'low' => GrowthStrings.qualityLow,
    _ => GrowthStrings.qualityUnknown,
  }.tr();

  /// The sentence's key and its arguments (the bell stores them and translates when shown).
  static (String, List<String>) sentenceKey(GrowthAlert a, String currency) {
    final String label = a.subjectLabel ?? a.subjectKey;
    return switch (a.kind) {
      GrowthAlertKind.adNoResult when a.reason == 'cost_no_booking' => (
        GrowthStrings.alertAdCost,
        <String>[
          label,
          GrowthFormat.money(_i(a, 'spend_minor'), (a.numbers['currency'] as String?) ?? currency),
          _s(a, 'multiple'),
        ],
      ),
      GrowthAlertKind.adNoResult => (GrowthStrings.alertAdNoResult, <String>[label, _s(a, 'days')]),
      GrowthAlertKind.lateMessages
          when _i(a, 'late') * 100 >= _i(a, 'conversations') * 20 && _i(a, 'conversations') >= 5 =>
        (GrowthStrings.alertLate, <String>[_s(a, 'late'), _s(a, 'conversations')]),
      GrowthAlertKind.lateMessages => (
        GrowthStrings.alertLateOne,
        <String>['${_i(a, 'longest_minutes') ~/ 60}'],
      ),
      GrowthAlertKind.noshowRising => (
        GrowthStrings.alertNoShow,
        <String>['${_s(a, 'rate_pct')}%', _s(a, 'days'), '${_s(a, 'base_rate_pct')}%'],
      ),
      GrowthAlertKind.tracking => switch (a.reason) {
        'ad_ids_missing' => (GrowthStrings.alertTrackingIds, <String>['${_s(a, 'rate_pct')}%']),
        'spend_stale' => (GrowthStrings.alertTrackingStale, <String>[_s(a, 'hours')]),
        'ads_broken' => (GrowthStrings.alertTrackingAds, const <String>[]),
        _ => (GrowthStrings.alertTrackingWa, const <String>[]),
      },
      GrowthAlertKind.waQuality => switch (a.reason) {
        'dropped' => (
          GrowthStrings.alertQualityDrop,
          <String>[_quality(a.numbers['before']), _quality(a.numbers['quality'])],
        ),
        'limit_down' => (GrowthStrings.alertLimitDown, <String>[_s(a, 'limit_tier')]),
        _ => (GrowthStrings.alertQuality, <String>[_quality(a.numbers['quality'] ?? a.reason)]),
      },
      GrowthAlertKind.weeklyReady => (GrowthStrings.alertWeekly, const <String>[]),
    };
  }

  static String sentence(GrowthAlert a, String currency) {
    final (String key, List<String> args) = sentenceKey(a, currency);
    return trCounted(key, args);
  }

  static String action(GrowthAlert a) => switch (a.kind) {
    GrowthAlertKind.adNoResult => GrowthStrings.alertAdAction,
    GrowthAlertKind.lateMessages => GrowthStrings.alertLateAction,
    GrowthAlertKind.noshowRising => GrowthStrings.alertNoShowAction,
    GrowthAlertKind.tracking => GrowthStrings.alertTrackingAction,
    GrowthAlertKind.waQuality => GrowthStrings.alertQualityAction,
    GrowthAlertKind.weeklyReady => GrowthStrings.alertWeeklyAction,
  }.tr();

  /// Where the action goes: the ad in From ad to cash, the Inbox, the reminder flows, Settings › Ads or Messages,
  /// the messages sorted by stops, the week's report.
  static String route(GrowthAlert a) => switch (a.kind) {
    GrowthAlertKind.adNoResult => Uri(
      path: AppRoutes.adToCash,
      queryParameters: <String, String>{'ad': a.subjectKey},
    ).toString(),
    GrowthAlertKind.lateMessages => AppRoutes.inbox,
    GrowthAlertKind.noshowRising => AppRoutes.automationFlows,
    GrowthAlertKind.tracking => a.moneyAds ? AppRoutes.adsSettings : AppRoutes.messagesSettings,
    GrowthAlertKind.waQuality => Uri(
      path: AppRoutes.growthFlows,
      queryParameters: <String, String>{'sort': 'stops'},
    ).toString(),
    GrowthAlertKind.weeklyReady =>
      DateTime.tryParse(a.subjectKey) == null
          ? AppRoutes.growthWeekly
          : AppRoutes.growthWeek(a.subjectKey),
  };
}
