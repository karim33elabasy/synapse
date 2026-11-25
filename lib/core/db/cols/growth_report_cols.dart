/// Columns of the Growth reports (specs/019). Never write a column name as a literal elsewhere.
library;

/// One row per clinic (every member): the start date of "since the start", the first day of the week and the
/// clinic's threshold overrides. Written only by the server and the console.
abstract class GrowthSettingsCols {
  static const String startDate = 'start_date';
  static const String weekStart = 'week_start';
  static const String thresholds = 'thresholds';
  static const String lastDailyAt = 'last_daily_at';
  static const String lastDailyDay = 'last_daily_day';
  static const String monthsPreparedAt = 'months_prepared_at';
}

/// Closed months prepared by the server: `earned` parts (reports.money_ads) and `counts` (reports.growth).
abstract class GrowthMonthsCols {
  static const String month = 'month';
  static const String kind = 'kind';
  static const String part = 'part';
  static const String amountMinor = 'amount_minor';
  static const String people = 'people';
  static const String details = 'details';
  static const String stillCounting = 'still_counting';
  static const String preparedAt = 'prepared_at';
}

/// The five alerts and the weekly notice, by audience (`money_ads` or `growth`). A PC writes only
/// `hidden_until` / `hidden_by` (merge_row).
abstract class GrowthAlertsCols {
  static const String kind = 'kind';
  static const String audience = 'audience';
  static const String subjectKey = 'subject_key';
  static const String subjectLabel = 'subject_label';
  static const String reason = 'reason';
  static const String numbers = 'numbers';
  static const String openedAt = 'opened_at';
  static const String openedDay = 'opened_day';
  static const String lastSeenDay = 'last_seen_day';
  static const String closedAt = 'closed_at';
  static const String hiddenUntil = 'hidden_until';
  static const String hiddenBy = 'hidden_by';
}

/// "Done" / "Not now" on a suggestion (insert only, written offline through merge_row; the server sets `until`).
abstract class GrowthSuggestionMarksCols {
  static const String ruleKey = 'rule_key';
  static const String subjectKey = 'subject_key';
  static const String mark = 'mark';
  static const String until = 'until';
}

/// A frozen weekly report (reports.money_ads; the last 52 weeks on a PC).
abstract class GrowthWeeklyReportsCols {
  static const String weekStart = 'week_start';
  static const String weekEnd = 'week_end';
  static const String state = 'state';
  static const String figures = 'figures';
  static const String alerts = 'alerts';
  static const String suggestions = 'suggestions';
  static const String preparedAt = 'prepared_at';
  static const String lateEntries = 'late_entries';
}
