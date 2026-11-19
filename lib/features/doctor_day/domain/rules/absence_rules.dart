import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Why an absence cannot be saved (specs/011 domain-contract `AbsenceRules.validate`).
enum AbsenceProblem {
  /// It starts before the clinic's today (server: `absence_in_past`).
  inPast,

  /// The last day is before the first (`absence_dates`).
  toBeforeFrom,

  /// More than [AbsenceRules.maxDays] days (`absence_too_long`).
  tooLong,

  /// A part of a day over several days (`absence_window`).
  windowOnRange,

  /// The part of a day does not end after it starts, or is outside the day (`absence_window`).
  windowOrder,

  /// The reason is "Other" and no note was written.
  reasonNoteMissing,

  /// The default substitute is the absent doctor.
  substituteIsSelf,
}

/// The absence rules, the same as `merge_row` on `doctor_absences` (`_doctor_absence_guard`).
abstract final class AbsenceRules {
  /// The longest absence in one record; longer belongs in the schedule.
  static const int maxDays = 90;

  /// The longest note.
  static const int maxNote = 200;

  /// Every problem of [d], in the order above; empty when it can be saved. [clinicToday] is the
  /// clinic's date now.
  static List<AbsenceProblem> validate(AbsenceDraft d, DateTime clinicToday) {
    final DateTime today = DateTime(clinicToday.year, clinicToday.month, clinicToday.day);
    final DateTime from = DateTime(d.from.year, d.from.month, d.from.day);
    final DateTime to = DateTime(d.to.year, d.to.month, d.to.day);
    final int days =
        DateTime.utc(
          to.year,
          to.month,
          to.day,
        ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
        1;
    return <AbsenceProblem>[
      if (from.isBefore(today)) AbsenceProblem.inPast,
      if (to.isBefore(from)) AbsenceProblem.toBeforeFrom,
      if (days > maxDays) AbsenceProblem.tooLong,
      if (d.hasWindow && days > 1) AbsenceProblem.windowOnRange,
      if (d.hasWindow && !_windowOk(d.fromMin, d.toMin)) AbsenceProblem.windowOrder,
      if (d.reason == DayAbsenceReason.other && d.reasonText.trim().isEmpty)
        AbsenceProblem.reasonNoteMissing,
      if (d.defaultSubstituteId != null && d.defaultSubstituteId == d.doctorId)
        AbsenceProblem.substituteIsSelf,
    ];
  }

  static bool _windowOk(int? from, int? to) =>
      from != null && to != null && from >= 0 && from < to && to <= 24 * 60;

  /// What "Change dates" may do to a recorded absence [a] (specs/011 US6, the same as
  /// `_doctor_absence_guard` on an update): the first day moves only later and only while it is
  /// still ahead, the last day never before today, the dates in order and at most [maxDays] days,
  /// and a part of a day stays on one day.
  static List<AbsenceProblem> validateChange(
    AbsenceEntity a,
    DateTime from,
    DateTime to,
    DateTime clinicToday,
  ) {
    final DateTime today = DateTime(clinicToday.year, clinicToday.month, clinicToday.day);
    final DateTime f = DateTime(from.year, from.month, from.day);
    final DateTime t = DateTime(to.year, to.month, to.day);
    final DateTime oldFrom = DateTime.parse(a.fromDate);
    final bool fromMoved = f != DateTime(oldFrom.year, oldFrom.month, oldFrom.day);
    final int days =
        DateTime.utc(
          t.year,
          t.month,
          t.day,
        ).difference(DateTime.utc(f.year, f.month, f.day)).inDays +
        1;
    return <AbsenceProblem>[
      if ((fromMoved && (f.isBefore(oldFrom) || oldFrom.isBefore(today))) || t.isBefore(today))
        AbsenceProblem.inPast,
      if (t.isBefore(f)) AbsenceProblem.toBeforeFrom,
      if (days > maxDays) AbsenceProblem.tooLong,
      if (a.hasWindow && days > 1) AbsenceProblem.windowOnRange,
    ];
  }
}
