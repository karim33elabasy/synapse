import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';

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
  /// A patient left without a place or doctor gets no decision (null) and is shown as such.
  static List<(AffectedPatient, PatientDecision?)> plan({
    required List<AffectedPatient> patients,
    required PatientDecision all,
    required PatientDecision allWaiting,
    required Map<String, PatientDecision> overrides,
    required List<FreePlace> places,
    Map<String, List<String>>? dayDoctors,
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
      out.add((a, _complete(a, _sameDay(a, d, dayDoctors), left, take)));
    }
    return out;
  }

  /// The day and branch a booking is moved within by "Another doctor": `yyyy-MM-dd|branchId`.
  static String dayKey(AffectedPatient a) => '${a.appointment.date}|${a.appointment.branchId}';

  static PatientDecision _sameDay(
    AffectedPatient a,
    PatientDecision d,
    Map<String, List<String>>? dayDoctors,
  ) {
    if (d.kind != DecisionKind.otherDoctor || dayDoctors == null) {
      return d;
    }
    final List<String>? free = dayDoctors[dayKey(a)];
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
}
