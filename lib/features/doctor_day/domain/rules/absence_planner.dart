import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';

/// Turns "one decision for all" plus the per-patient changes into one decision per patient
/// (specs/011, first slice). Pure, so the sheet shows exactly what Apply will do.
abstract class AbsencePlanner {
  /// [all] applies to bookings still to come, [allWaiting] to patients already waiting; an entry
  /// of [overrides] (by [AffectedPatient.id]) wins. "Same doctor, later" without a chosen place
  /// takes the next free place in [places] of the booking's branch, each place used once (a period
  /// up to its places left).
  /// A patient left without a place or doctor gets no decision (null) and is shown as such.
  static List<(AffectedPatient, PatientDecision?)> plan({
    required List<AffectedPatient> patients,
    required PatientDecision all,
    required PatientDecision allWaiting,
    required Map<String, PatientDecision> overrides,
    required List<FreePlace> places,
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
      out.add((a, _complete(a, d, left, take)));
    }
    return out;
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
