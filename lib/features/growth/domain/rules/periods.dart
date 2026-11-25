import 'package:synapse/features/growth/domain/entities/growth_period.dart';

/// Clinic days, weeks and the period presets of the Growth screens (specs/019 research R7).
///
/// A clinic day starts at the clinic's day-change hour (as the cash day and 017's spend days): before that hour the
/// local time still belongs to the day before. Weeks start on the clinic's `week_start` ISO weekday (6 = Saturday
/// by default), so a week is Saturday 00:00 to Friday 24:00 in the clinic's days.
abstract final class GrowthPeriods {
  /// The clinic day of [localNow] (the clinic's local wall time) with its day-change hour (0–6).
  static DateTime clinicDay(DateTime localNow, {int dayChangeHour = 0}) {
    final DateTime d = DateTime(localNow.year, localNow.month, localNow.day);
    return localNow.hour < dayChangeHour ? DateTime(d.year, d.month, d.day - 1) : d;
  }

  /// The first day of the week holding [day], for a week starting on ISO weekday [weekStart] (1 = Monday … 7 = Sunday).
  static DateTime weekStartOf(DateTime day, {int weekStart = 6}) {
    final DateTime d = DateTime(day.year, day.month, day.day);
    final int back = (d.weekday - weekStart) % 7;
    return DateTime(d.year, d.month, d.day - back);
  }

  /// The last day of [day]'s month (31-day, 30-day and February months alike).
  static DateTime monthEnd(DateTime day) => DateTime(day.year, day.month + 1, 0);

  /// The period of a preset seen from clinic day [today]. "This week" and "this month" end today.
  static GrowthPeriod preset(GrowthPreset p, DateTime today, {int weekStart = 6}) {
    final DateTime t = DateTime(today.year, today.month, today.day);
    switch (p) {
      case GrowthPreset.today:
        return GrowthPeriod(from: t, to: t, preset: p);
      case GrowthPreset.thisWeek:
        return GrowthPeriod(
          from: weekStartOf(t, weekStart: weekStart),
          to: t,
          preset: p,
        );
      case GrowthPreset.lastWeek:
        final DateTime start = weekStartOf(t, weekStart: weekStart);
        return GrowthPeriod(
          from: DateTime(start.year, start.month, start.day - 7),
          to: DateTime(start.year, start.month, start.day - 1),
          preset: p,
        );
      case GrowthPreset.thisMonth:
        return GrowthPeriod(from: DateTime(t.year, t.month), to: t, preset: p);
      case GrowthPreset.lastMonth:
      case GrowthPreset.custom:
        final DateTime first = DateTime(t.year, t.month - 1);
        return GrowthPeriod(from: first, to: monthEnd(first), preset: p);
    }
  }

  /// Whether [period] is made of whole months that ended before [today]'s month (the server's prepared months
  /// cover it).
  static bool isWholeClosedMonths(GrowthPeriod period, DateTime today) =>
      period.from.day == 1 &&
      period.to == monthEnd(period.to) &&
      period.to.isBefore(DateTime(today.year, today.month));

  /// The first days of the months from [from]'s month to [to]'s month, in order.
  static List<DateTime> monthsBetween(DateTime from, DateTime to) => <DateTime>[
    for (
      DateTime m = DateTime(from.year, from.month);
      !m.isAfter(DateTime(to.year, to.month));
      m = DateTime(m.year, m.month + 1)
    )
      m,
  ];
}
