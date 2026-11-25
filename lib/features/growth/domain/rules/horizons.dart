import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// What a Growth figure needs from history (specs/019 research R6).
enum GrowthFigure {
  /// "Synapse earned you" and the flows page: runs entered within 200 days, minus the 120-day window.
  earned,

  /// Recall not booked: runs active, or ended in the last 90 days (017's `is_recent`), are on the PC.
  recall,

  /// Ad spend and return on ad spend: the PC keeps 13 months of spend.
  spend,

  /// Reply times and AI concerns: the PC keeps 30 days of conversations and messages.
  messages,

  /// Leads, bookings, arrivals, revenue, the funnel's steps: all history is on the PC.
  other,
}

/// Where a figure of a period comes from, in this order (R6).
enum FigureSource {
  /// Worked out on this PC (offline).
  pc,

  /// The server's prepared months (`growth_months`), for whole closed months.
  months,

  /// An online `growth_report` / `growth_earned` call.
  online,

  /// Offline and none of the above: a dash with "this period needs the internet".
  needsInternet,
}

abstract final class GrowthHorizons {
  /// How many days back from today the PC holds what [figure] needs; null = no limit.
  static int? daysBack(GrowthFigure figure) => switch (figure) {
    GrowthFigure.earned => 200 - 120,
    GrowthFigure.recall => 90,
    GrowthFigure.spend => 395,
    GrowthFigure.messages => 30,
    GrowthFigure.other => null,
  };

  /// The source of [figure] for [period] seen from clinic day [today]. [hasMonths] says whether the figure is one
  /// the server prepares monthly (earned parts and counts).
  static FigureSource sourceFor(
    GrowthFigure figure,
    GrowthPeriod period,
    DateTime today, {
    required bool online,
    bool hasMonths = true,
  }) {
    final int? back = daysBack(figure);
    final DateTime t = DateTime(today.year, today.month, today.day);
    if (back == null || !period.from.isBefore(DateTime(t.year, t.month, t.day - back))) {
      return FigureSource.pc;
    }
    if (hasMonths && GrowthPeriods.isWholeClosedMonths(period, t)) {
      return FigureSource.months;
    }
    return online ? FigureSource.online : FigureSource.needsInternet;
  }
}
