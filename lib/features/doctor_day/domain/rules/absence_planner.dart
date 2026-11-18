import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';

/// Turns "one decision for all" plus the per-patient changes into one decision per patient
/// (specs/011, first slice). Pure, so the sheet shows exactly what Apply will do.
abstract class AbsencePlanner {
  /// [all] applies to bookings still to come, [allWaiting] to patients already waiting; an entry
  /// of [overrides] (by [AffectedPatient.id]) wins. "Same doctor, later" without a chosen place
  /// takes the next free place in [places] of the booking's branch, each place used once (a period
  /// up to its places left).
  /// "Another doctor" uses [dayDoctors] when given: the doctors free on the booking's own day at
  /// its own branch, best first, by [dayKey]. The doctor chosen is kept when he is one of them, else
  /// the first of them is taken; a day not loaded yet (or with nobody free) gets no decision.
  /// [takes] leaves out, per patient, a doctor whose day does not take him (the day's override).
  /// A patient left without a place or doctor gets no decision (null) and is shown as such.
  static List<(AffectedPatient, PatientDecision?)> plan({
    required List<AffectedPatient> patients,
    required PatientDecision all,
    required PatientDecision allWaiting,
    required Map<String, PatientDecision> overrides,
    required List<FreePlace> places,
    Map<String, List<String>>? dayDoctors,
    bool Function(AffectedPatient patient, String doctorId)? takes,
  }) {
    final Map<FreePlace, int?> left = <FreePlace, int?>{
      for (final FreePlace p in places) p: p.isPeriod ? p.left : 1,
    };
    void take(FreePlace p) {
      final int? n = left[p];
      if (n != null) {
        left[p] = n - 1;
      }
    }

    // Places chosen by hand are taken first, so the automatic ones go around them.
    for (final AffectedPatient a in patients) {
      final FreePlace? chosen = overrides[a.id]?.place;
      if (chosen != null && left.containsKey(chosen)) {
        take(chosen);
      }
    }
    final List<(AffectedPatient, PatientDecision?)> out = <(AffectedPatient, PatientDecision?)>[];
    for (final AffectedPatient a in patients) {
      final PatientDecision d = overrides[a.id] ?? (a.isWaiting ? allWaiting : all);
      out.add((a, _complete(a, _sameDay(a, d, dayDoctors, takes), left, take)));
    }
    return out;
  }

  /// The day and branch a booking is moved within by "Another doctor": `yyyy-MM-dd|branchId`.
  static String dayKey(AffectedPatient a) => '${a.appointment.date}|${a.appointment.branchId}';

  static PatientDecision _sameDay(
    AffectedPatient a,
    PatientDecision d,
    Map<String, List<String>>? dayDoctors,
    bool Function(AffectedPatient patient, String doctorId)? takes,
  ) {
    if (d.kind != DecisionKind.otherDoctor || dayDoctors == null) {
      return d;
    }
    // Only the doctors whose day still takes this patient (not absent, closed, full, or gone by
    // the patient's time).
    final List<String>? free = dayDoctors[dayKey(a)]
        ?.where((String id) => takes == null || takes(a, id))
        .toList();
    if (free == null || free.isEmpty) {
      return const PatientDecision(kind: DecisionKind.otherDoctor);
    }
    return free.contains(d.doctorId)
        ? d
        : PatientDecision(kind: DecisionKind.otherDoctor, doctorId: free.first);
  }

  static PatientDecision? _complete(
    AffectedPatient a,
    PatientDecision d,
    Map<FreePlace, int?> left,
    void Function(FreePlace) take,
  ) {
    switch (d.kind) {
      case DecisionKind.cancel:
        return a.isWaiting ? null : d;
      case DecisionKind.sendHome:
        return a.isWaiting ? d : null;
      case DecisionKind.otherDoctor:
        return d.doctorId == null ? null : d;
      case DecisionKind.sameDoctorLater:
        if (a.isWaiting) {
          return null;
        }
        if (d.place != null) {
          return d;
        }
        for (final MapEntry<FreePlace, int?> e in left.entries) {
          if (!e.key.fits(a.appointment.branchId)) {
            continue;
          }
          if (e.value == null || e.value! > 0) {
            take(e.key);
            return PatientDecision(kind: DecisionKind.sameDoctorLater, place: e.key);
          }
        }
        return null;
    }
  }

  /// Whether [doctorId]'s day (its override in [board]) still takes [a] moved to him: not absent or
  /// closed, not full, and not gone before the patient's time (the same rules as a new booking,
  /// urgent visits passing unless the doctor is absent). [nowMin] is the clinic minute when the
  /// patient's day is today: a waiting patient is seen now, a booking not before now.
  static bool takes(AffectedPatient a, String doctorId, DayBoard board, {int? nowMin}) {
    final AppointmentEntity appt = a.appointment;
    int? start = a.isWaiting ? null : appt.startsMin;
    int? end = a.isWaiting ? null : appt.endsMin;
    if (start != null && nowMin != null && start < nowMin) {
      end = end == null ? null : end + (nowMin - start);
      start = nowMin;
    }
    return DayStatusRules.refuseNew(
          board.statusOf(doctorId),
          liveCount: board.loadOf(doctorId).booked,
          startsMin: start,
          endsMin: end,
          nowMin: nowMin,
          urgent: appt.kind == AppointmentKind.urgent || (a.ticket?.urgent ?? false),
        ) ==
        null;
  }
}
