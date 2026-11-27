import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// One booking pushed later because the doctor comes late.
class LateShift {
  const LateShift({required this.patient, required this.fromMin, required this.toMin});

  final AffectedPatient patient;
  final int fromMin;
  final int toMin;
}

/// What "Coming late" does to the doctor's bookings today (specs/011). Pure, so the sheet shows
/// exactly what Apply will do.
class LatePlan {
  const LatePlan({this.shifts = const <LateShift>[], this.noFit = const <AffectedPatient>[]});

  /// Clock-time bookings that move later by the delay, earliest first.
  final List<LateShift> shifts;

  /// Clock-time bookings that would end after the doctor's last hour: reception decides for them.
  final List<AffectedPatient> noFit;
}

/// How a booking on a shift change was booked (specs/011 US4).
enum ShiftPolicy { fixedTime, period, bookingOrder }

/// One booking of the day a shift change touches: a clock time ([startsMin], [lengthMin]) or a
/// period ([periodStartsMin]–[periodEndsMin]) and its number.
class ShiftBooking {
  const ShiftBooking({
    required this.id,
    required this.policy,
    this.startsMin,
    this.lengthMin = 0,
    this.bookingNo,
    this.periodId,
    this.periodStartsMin,
    this.periodEndsMin,
  });

  final String id;
  final ShiftPolicy policy;
  final int? startsMin;
  final int lengthMin;
  final int? bookingNo;
  final String? periodId;

  /// The booking's period; null: the whole shift.
  final int? periodStartsMin;
  final int? periodEndsMin;
}

/// What a late start or an early end does (specs/011 domain-contract `LatePlanner`).
class ShiftOutcome {
  const ShiftOutcome({
    this.moved = const <String, int>{},
    this.listed = const <String>[],
    this.startsLater = const <String>[],
  });

  /// Fixed-time bookings pushed later: id → new start, in order.
  final Map<String, int> moved;

  /// Bookings that need a decision (past the end, or beyond the cut capacity, last numbers first).
  final List<String> listed;

  /// Period and booking-order bookings whose patient is told "starts at …" (no decision).
  final List<String> startsLater;
}

abstract class LatePlanner {
  /// What a shift change record [shift] (its window is the doctor's scheduled hours that day, see
  /// `doctor_absences.kind = shift`) does to the bookings [rows] of its day and branch: [startMin]
  /// and [endsMin] are the day row's. A booking already pushed later is planned from its time
  /// before the push ([wasStarts], from its call item), so planning again gives the same result.
  static ShiftOutcome forRows({
    required AbsenceEntity shift,
    required List<AffectedRow> rows,
    int? startMin,
    int? endsMin,
    Map<String, (int, int)> periods = const <String, (int, int)>{},
    Map<String, int> wasStarts = const <String, int>{},
    bool pushLater = true,
  }) {
    final int starts = shift.fromMin ?? 0;
    final int ends = shift.toMin ?? 24 * 60;
    return shiftChange(
      shiftStarts: starts,
      shiftEnds: ends,
      startMin: startMin,
      endsMin: endsMin,
      pushLater: pushLater,
      bookings: <ShiftBooking>[
        for (final AffectedRow r in rows)
          if (r.date == shift.fromDate &&
              shift.covers(r.branchId) &&
              (r.status == 'booked' || r.status == 'confirmed') &&
              !r.isWalkIn)
            ShiftBooking(
              id: r.appointmentId,
              policy: r.periodId == null && r.startsMin != null
                  ? ShiftPolicy.fixedTime
                  : ShiftPolicy.period,
              startsMin: wasStarts[r.appointmentId] ?? r.startsMin,
              lengthMin: r.startsMin != null && r.endsMin != null
                  ? (r.endsMin! - r.startsMin!) % (24 * 60)
                  : 0,
              bookingNo: r.bookingNo,
              periodId: r.periodId,
              periodStartsMin: periods[r.periodId]?.$1,
              periodEndsMin: periods[r.periodId] == null
                  ? null
                  : (periods[r.periodId]!.$2 <= periods[r.periodId]!.$1
                        ? 24 * 60
                        : periods[r.periodId]!.$2),
            ),
      ],
    );
  }

  /// A late start ([startMin]) and/or an early end ([endsMin]) of a shift [shiftStarts]–
  /// [shiftEnds] (clock minutes):
  ///
  /// - fixed time, late: every booking from the start moves later by the delay, in order; one that
  ///   would then start at or past the end (or run past it) is listed instead;
  /// - period or booking order, late: unchanged, one `starts_later` call each when its period
  ///   starts before the new start;
  /// - fixed time, leaving early: bookings that start at or after the new end, or run past it,
  ///   are listed;
  /// - period or booking order, leaving early: each period's capacity ([capacity], else its
  ///   highest number) is cut in proportion to the time left; the numbers beyond it are listed,
  ///   last first.
  ///
  /// With [pushLater] false (the shift sheet, specs/011 FR-011: nothing moves by itself) a fixed-time
  /// booking that would have to move is listed for a decision instead of moved.
  static ShiftOutcome shiftChange({
    required int shiftStarts,
    required int shiftEnds,
    required List<ShiftBooking> bookings,
    int? startMin,
    int? endsMin,
    int? capacity,
    bool pushLater = true,
  }) {
    final int end = endsMin != null && endsMin < shiftEnds ? endsMin : shiftEnds;
    final int delay = startMin == null ? 0 : startMin - shiftStarts;
    final Map<String, int> moved = <String, int>{};
    final List<String> listed = <String>[];
    final List<String> later = <String>[];
    final List<ShiftBooking> fixed = <ShiftBooking>[
      for (final ShiftBooking b in bookings)
        if (b.policy == ShiftPolicy.fixedTime && b.startsMin != null) b,
    ]..sort((ShiftBooking a, ShiftBooking b) => a.startsMin!.compareTo(b.startsMin!));
    for (final ShiftBooking b in fixed) {
      final int to = b.startsMin! + (delay > 0 ? delay : 0);
      if (to >= end || to + b.lengthMin > end) {
        listed.add(b.id);
      } else if (to != b.startsMin) {
        if (pushLater) {
          moved[b.id] = to;
        } else {
          listed.add(b.id);
        }
      }
    }
    final Map<String, List<ShiftBooking>> byPeriod = <String, List<ShiftBooking>>{};
    for (final ShiftBooking b in bookings) {
      if (b.policy == ShiftPolicy.fixedTime) {
        continue;
      }
      final int pStart = b.periodStartsMin ?? shiftStarts;
      if (startMin != null && pStart < startMin) {
        later.add(b.id);
      }
      (byPeriod['${b.periodId}|$pStart'] ??= <ShiftBooking>[]).add(b);
    }
    if (endsMin != null) {
      for (final List<ShiftBooking> group in byPeriod.values) {
        final int pStart = group.first.periodStartsMin ?? shiftStarts;
        final int pEnd = group.first.periodEndsMin ?? shiftEnds;
        if (endsMin >= pEnd) {
          continue;
        }
        int top = 0;
        for (final ShiftBooking b in group) {
          top = (b.bookingNo ?? 0) > top ? b.bookingNo! : top;
        }
        final int cap = capacity ?? top;
        final int keep = endsMin <= pStart ? 0 : (cap * (endsMin - pStart)) ~/ (pEnd - pStart);
        final List<ShiftBooking> out =
            <ShiftBooking>[
              for (final ShiftBooking b in group)
                if ((b.bookingNo ?? 1 << 20) > keep) b,
            ]..sort(
              (ShiftBooking a, ShiftBooking b) =>
                  (b.bookingNo ?? 1 << 20).compareTo(a.bookingNo ?? 1 << 20),
            );
        listed.addAll(out.map((ShiftBooking b) => b.id));
      }
    }
    return ShiftOutcome(
      moved: moved,
      listed: listed,
      startsLater: <String>[
        for (final String id in later)
          if (!listed.contains(id)) id,
      ],
    );
  }

  /// Every clock-time booking of [date] (`yyyy-MM-dd`) at [branchId] not arrived yet moves [lateMin]
  /// later; one that would then end after [endMin] (the doctor's end today, or his leaving time)
  /// goes to [LatePlan.noFit]. Turn-number and period bookings and patients already waiting are
  /// not touched.
  static LatePlan plan({
    required List<AffectedPatient> patients,
    required String date,
    required String branchId,
    required int lateMin,
    int? endMin,
  }) {
    if (lateMin <= 0) {
      return const LatePlan();
    }
    final List<LateShift> shifts = <LateShift>[];
    final List<AffectedPatient> noFit = <AffectedPatient>[];
    final List<AffectedPatient> mine = <AffectedPatient>[
      for (final AffectedPatient p in patients)
        if (isShiftable(p, date: date, branchId: branchId)) p,
    ];
    mine.sort(
      (AffectedPatient a, AffectedPatient b) =>
          a.appointment.startsMin!.compareTo(b.appointment.startsMin!),
    );
    for (final AffectedPatient p in mine) {
      final AppointmentEntity a = p.appointment;
      final int from = a.startsMin!;
      final int length = a.endsMin == null ? 0 : (a.endsMin! - from) % (24 * 60);
      final int to = from + lateMin;
      final bool fits = to + length < 24 * 60 && (endMin == null || to + length <= endMin);
      if (fits) {
        shifts.add(LateShift(patient: p, fromMin: from, toMin: to));
      } else {
        noFit.add(p);
      }
    }
    return LatePlan(shifts: shifts, noFit: noFit);
  }

  /// A booking with a clock time, today, at the branch, not arrived yet.
  static bool isShiftable(AffectedPatient p, {required String date, required String branchId}) {
    final AppointmentEntity a = p.appointment;
    return !p.isWaiting &&
        a.date == date &&
        a.branchId == branchId &&
        a.startsMin != null &&
        a.bookingMode == AppointmentBookingMode.fixedTime;
  }
}
