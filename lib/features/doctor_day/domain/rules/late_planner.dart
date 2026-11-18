import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';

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

abstract class LatePlanner {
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
