import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/rules/dashboard_rules.dart';

/// An appointment as the no-show check reads it: its clinic date and whether it was a no-show (cancelled ones are
/// left out by the query).
class DueAppointmentFact {
  const DueAppointmentFact({required this.date, required this.noShow});

  final DateTime date;
  final bool noShow;
}

/// The alerts on this PC (specs/019 R19, FR-028 to FR-031). The server writes every alert once a night
/// (`growth_checks`); the PC only works out the two conditions that need nothing but its own rows — late messages
/// and rising no-shows — and shows them as "checked on this PC" until the server's row arrives. It never writes an
/// alert. The definitions are line by line the server's (`_growth_check_late`, the no-show part of `growth_checks`).
abstract final class GrowthAlertRules {
  static int _n(Map<String, num> t, String k, int d) => (t[k] ?? d).toInt();

  /// GrowthAlertKind from its code.
  static GrowthAlertKind? kindOf(Object? code) => switch (code) {
    'ad_no_result' => GrowthAlertKind.adNoResult,
    'late_messages' => GrowthAlertKind.lateMessages,
    'noshow_rising' => GrowthAlertKind.noshowRising,
    'tracking' => GrowthAlertKind.tracking,
    'wa_quality' => GrowthAlertKind.waQuality,
    'weekly_ready' => GrowthAlertKind.weeklyReady,
    _ => null,
  };

  /// Late messages of [day] (yesterday): of the conversations whose first question of the day fell in it, at least
  /// `late_min_conversations` with `late_share_pct` % or more answered after the reply limit (or not yet, once past
  /// it), or one that waited more than `late_single_hours` after a question asked between 09:00 and 21:00 clinic time
  /// ([minuteOfDay] gives the clinic's minute of the day of an instant).
  static GrowthAlert? lateMessages(
    List<ReplyFact> replies,
    DateTime day,
    DateTime now,
    Map<String, num> t, {
    required int Function(DateTime utc) minuteOfDay,
  }) {
    if (replies.isEmpty) {
      return null;
    }
    int late = 0;
    int longest = 0;
    bool single = false;
    int lim = 0;
    for (final ReplyFact r in replies) {
      final int wait = (r.repliedAt ?? now).difference(r.askedAt).inMinutes;
      if (wait > r.limitMinutes) {
        late++;
      }
      longest = wait > longest ? wait : longest;
      lim = r.limitMinutes > lim ? r.limitMinutes : lim;
      final int m = minuteOfDay(r.askedAt);
      if (m >= 9 * 60 && m < 21 * 60 && wait > _n(t, 'late_single_hours', 4) * 60) {
        single = true;
      }
    }
    final int n = replies.length;
    final bool share =
        n >= _n(t, 'late_min_conversations', 5) && late * 100 >= n * _n(t, 'late_share_pct', 20);
    if (!share && !single) {
      return null;
    }
    return GrowthAlert(
      id: 'pc:late_messages',
      kind: GrowthAlertKind.lateMessages,
      moneyAds: false,
      subjectKey: 'clinic',
      openedDay: day,
      checkedHere: true,
      numbers: <String, Object?>{
        'conversations': n,
        'late': late,
        'share_pct': (late * 100 / n).round(),
        'limit_minutes': lim,
        'longest_minutes': longest,
        'single': single,
      },
    );
  }

  /// Rising no-shows as of [asOf]: over the `noshow_window_days` up to it at least `noshow_min` no-shows and a rate
  /// at least `noshow_points` above the `noshow_base_weeks` before; silent with under `noshow_min_weeks` weeks of
  /// appointments before the window (US5-5).
  static GrowthAlert? noShows(List<DueAppointmentFact> appts, DateTime asOf, Map<String, num> t) {
    if (appts.isEmpty) {
      return null;
    }
    final DateTime day = DateTime(asOf.year, asOf.month, asOf.day);
    final int window = _n(t, 'noshow_window_days', 14);
    final DateTime wFrom = DateTime(day.year, day.month, day.day - (window - 1));
    final DateTime bTo = DateTime(wFrom.year, wFrom.month, wFrom.day - 1);
    final DateTime bFrom = DateTime(
      bTo.year,
      bTo.month,
      bTo.day - 7 * _n(t, 'noshow_base_weeks', 8) + 1,
    );
    final DateTime first = appts
        .map((DueAppointmentFact a) => a.date)
        .reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b);
    if (first.isAfter(
      DateTime(wFrom.year, wFrom.month, wFrom.day - 7 * _n(t, 'noshow_min_weeks', 4)),
    )) {
      return null;
    }
    int dueW = 0;
    int nsW = 0;
    int dueB = 0;
    int nsB = 0;
    for (final DueAppointmentFact a in appts) {
      if (a.date.isAfter(day) || a.date.isBefore(bFrom)) {
        continue;
      }
      if (!a.date.isBefore(wFrom)) {
        dueW++;
        nsW += a.noShow ? 1 : 0;
      } else {
        dueB++;
        nsB += a.noShow ? 1 : 0;
      }
    }
    if (nsW < _n(t, 'noshow_min', 5) ||
        dueW == 0 ||
        dueB == 0 ||
        100 * nsW * dueB - 100 * nsB * dueW < _n(t, 'noshow_points', 10) * dueW * dueB) {
      return null;
    }
    return GrowthAlert(
      id: 'pc:noshow_rising',
      kind: GrowthAlertKind.noshowRising,
      moneyAds: false,
      subjectKey: 'clinic',
      openedDay: day,
      checkedHere: true,
      numbers: <String, Object?>{
        'no_shows': nsW,
        'due': dueW,
        'rate_pct': (nsW * 100 / dueW).round(),
        'base_rate_pct': (nsB * 100 / dueB).round(),
        'days': window,
      },
    );
  }

  /// The alerts to show now: the server's open, unhidden rows of the member's audience, then the PC's own of a kind
  /// the server has no row for since [day] (its row, open or closed, wins).
  static List<GrowthAlert> shown(
    List<GrowthAlert> server,
    List<GrowthAlert> here,
    DateTime now,
    DateTime day, {
    required bool money,
    required bool growth,
  }) {
    bool audience(GrowthAlert a) => a.moneyAds ? money : growth;
    return <GrowthAlert>[
      for (final GrowthAlert a in server)
        if (audience(a) && a.isShown(now)) a,
      for (final GrowthAlert a in here)
        if (growth &&
            !server.any((GrowthAlert s) => s.kind == a.kind && !s.openedDay.isBefore(day)) &&
            !server.any((GrowthAlert s) => s.kind == a.kind && s.closedAt == null))
          a,
    ];
  }
}
