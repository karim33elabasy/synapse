import 'package:equatable/equatable.dart';

/// The clinic's Growth settings (`growth_settings`, synced to every member; specs/019 data model).
class GrowthSettings extends Equatable {
  const GrowthSettings({
    this.startDate,
    this.weekStart = 6,
    this.thresholds = const <String, num>{},
    this.monthsPreparedAt,
  });

  /// "Since the start" counts from this clinic date; null until WhatsApp is connected or a flow is activated.
  final DateTime? startDate;

  /// ISO weekday of the week's first day (6 = Saturday, decision 9).
  final int weekStart;

  /// The clinic's overrides of the platform defaults (console only).
  final Map<String, num> thresholds;

  /// When the server last prepared the closed months ("since the start, prepared on …").
  final DateTime? monthsPreparedAt;

  /// The defaults of FR-031 / FR-036 (decision 11), the same as `platform_settings.growth_thresholds`.
  static const Map<String, num> defaults = <String, num>{
    'ad_no_result_days': 3,
    'ad_cost_multiple': 3,
    'ad_cost_window_days': 14,
    'late_min_conversations': 5,
    'late_share_pct': 20,
    'late_single_hours': 4,
    'noshow_window_days': 14,
    'noshow_min': 5,
    'noshow_points': 10,
    'noshow_base_weeks': 8,
    'noshow_min_weeks': 4,
    'tracking_share_pct': 50,
    'spend_stale_hours': 48,
    'msg_min_sent': 40,
    'msg_stop_pct': 5,
    'msg_read_pct': 60,
    'msg_reply_pct': 5,
    'sugg_race_min_leads': 5,
    'sugg_race_days': 14,
    'sugg_reminder_noshow_pct': 10,
    'sugg_reminder_days': 30,
    'sugg_ready_hours': 48,
    'sugg_recall_min': 5,
    'sugg_recall_days': 14,
    'sugg_plan_days': 30,
    'sugg_service_min': 10,
    'sugg_service_days': 30,
    'sugg_weak_ad_multiple': 2,
    'sugg_weak_ad_days': 14,
    'sugg_debt_days': 30,
    'hide_alert_days': 7,
    'hide_suggestion_days': 14,
    'went_quiet_days': 30,
    'flow_window_days': 120,
    'ad_window_days': 90,
  };

  /// The clinic's value of a threshold, else the default.
  num threshold(String key) => thresholds[key] ?? defaults[key] ?? 0;

  @override
  List<Object?> get props => <Object?>[startDate, weekStart, thresholds, monthsPreparedAt];
}
