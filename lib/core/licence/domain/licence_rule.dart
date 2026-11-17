import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';

/// The licence, worked out from the rows and the clinic day. The exact twin of
/// `public._licence_compute` (supabase/migrations/20261119100000_licence_state.sql); both must
/// pass every case in `specs/008-licence-states/contracts/licence-cases.json`.
abstract class LicenceRule {
  /// Days of grace after a trial or active period ends.
  static const int graceDays = 7;

  /// A device time older than this is not trusted (the clock may have been set back).
  static const Duration trustWindow = Duration(days: 14);

  /// [today] is a clinic date (date-only, `DateTime.utc(y, m, d)`). [createdDay] gives the clinic
  /// date of a row's `created_at`.
  static LicenceResult evaluate(
    List<LicencePeriod> rows,
    DateTime today, {
    required DateTime Function(LicencePeriod) createdDay,
  }) {
    final LicencePeriod? winner = _winner(rows, today, createdDay);
    final LicenceState state;
    DateTime? endsOn;
    DateTime? graceUntil;
    int? daysLeft;
    if (winner == null) {
      state = LicenceState.active;
    } else {
      endsOn = winner.endsOn;
      final LicenceState status = LicenceState.fromValue(winner.status);
      switch (status) {
        case LicenceState.suspended:
          state = LicenceState.suspended;
        case LicenceState.expired:
          state = LicenceState.expired;
        case LicenceState.grace:
          if (!today.isAfter(winner.endsOn)) {
            state = LicenceState.grace;
            graceUntil = winner.endsOn;
          } else {
            state = LicenceState.expired;
          }
        case LicenceState.trial:
        case LicenceState.active:
          final DateTime graceEnd = _addDays(winner.endsOn, graceDays);
          if (!today.isAfter(winner.endsOn)) {
            state = status;
            daysLeft = _daysBetween(today, winner.endsOn);
          } else if (!today.isAfter(graceEnd)) {
            state = LicenceState.grace;
            graceUntil = graceEnd;
          } else {
            state = LicenceState.expired;
          }
      }
      if (state == LicenceState.grace) {
        daysLeft = _daysBetween(today, graceUntil!);
      }
    }

    final LicencePeriod? next = _winner(rows, _addDays(today, 1), createdDay);
    LicenceState? pending;
    if (next != null && (winner == null || next.id != winner.id)) {
      final LicenceState nextStatus = LicenceState.fromValue(next.status);
      if (nextStatus == LicenceState.suspended || nextStatus == LicenceState.expired) {
        pending = nextStatus;
      }
    }

    return LicenceResult(
      state: state,
      endsOn: endsOn,
      graceUntil: graceUntil,
      daysLeft: daysLeft,
      canWrite:
          state == LicenceState.trial ||
          state == LicenceState.active ||
          state == LicenceState.grace,
      canPrint: state != LicenceState.suspended,
      canExport: true,
      pendingStatus: pending,
      hasRow: winner != null,
    );
  }

  /// The effective row on [day]: the latest `created_at` (higher id on a tie) among the rows that
  /// have started. A suspended or expired row counts only from the day after it was recorded.
  static LicencePeriod? _winner(
    List<LicencePeriod> rows,
    DateTime day,
    DateTime Function(LicencePeriod) createdDay,
  ) {
    LicencePeriod? best;
    for (final LicencePeriod r in rows) {
      if (r.startsOn.isAfter(day)) {
        continue;
      }
      final bool hand =
          r.status == LicenceState.suspended.value || r.status == LicenceState.expired.value;
      if (hand && !createdDay(r).isBefore(day)) {
        continue;
      }
      if (best == null || _later(r, best)) {
        best = r;
      }
    }
    return best;
  }

  static bool _later(LicencePeriod a, LicencePeriod b) {
    final int c = a.createdAt.compareTo(b.createdAt);
    // Postgres orders uuids by their bytes, which is the order of the lowercase hex text.
    return c != 0 ? c > 0 : a.id.toLowerCase().compareTo(b.id.toLowerCase()) > 0;
  }

  /// The instant a server write is judged at (twin of `_licence_judged_at`): the device time when
  /// it is recent and not in the future, otherwise the arrival time.
  static DateTime judgedAt(DateTime? deviceTs, DateTime serverNow) {
    if (deviceTs == null || deviceTs.isBefore(serverNow.subtract(trustWindow))) {
      return serverNow;
    }
    return deviceTs.isAfter(serverNow) ? serverNow : deviceTs;
  }

  static DateTime _addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}
