import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// The words of an absence reason.
String absenceReasonLabel(DayAbsenceReason r) => switch (r) {
  DayAbsenceReason.sick => DoctorsStrings.dayReasonSick.tr(),
  DayAbsenceReason.travel => DoctorsStrings.dayReasonTravel.tr(),
  DayAbsenceReason.conference => DoctorsStrings.dayReasonConference.tr(),
  DayAbsenceReason.personal => DoctorsStrings.dayReasonPersonal.tr(),
  DayAbsenceReason.emergency => DoctorsStrings.dayReasonEmergency.tr(),
  DayAbsenceReason.other => DoctorsStrings.dayReasonOther.tr(),
};

/// "Away · Sick", with the hours of a part-of-a-day absence ("Away · Sick · 6:00 pm–10:00 pm").
String awayLabel(DayAbsenceReason? reason, {int? fromMin, int? toMin}) {
  final String why = reason == null ? '' : absenceReasonLabel(reason);
  final String hours = fromMin != null && toMin != null
      ? ' · ${clockText(fromMin)}–${clockText(toMin)}'
      : '';
  return DoctorsStrings.absAway.tr(args: <String>['$why$hours']);
}

/// The sentence of an absence problem.
String absenceProblemText(AbsenceProblem p) => switch (p) {
  AbsenceProblem.inPast => DoctorsStrings.absProbInPast.tr(),
  AbsenceProblem.toBeforeFrom => DoctorsStrings.absProbToBeforeFrom.tr(),
  AbsenceProblem.tooLong => DoctorsStrings.absProbTooLong.tr(),
  AbsenceProblem.windowOnRange => DoctorsStrings.absProbWindowOnRange.tr(),
  AbsenceProblem.windowOrder => DoctorsStrings.absProbWindowOrder.tr(),
  AbsenceProblem.reasonNoteMissing => DoctorsStrings.absProbReasonNote.tr(),
  AbsenceProblem.substituteIsSelf => DoctorsStrings.absProbSubstituteSelf.tr(),
};

/// The state chip of an absence.
(String, AppTone) absenceStateLook(AbsenceState s) => switch (s) {
  AbsenceState.decisionsNeeded => (DoctorsStrings.absStateNeeds.tr(), AppTone.warning),
  AbsenceState.allDecided => (DoctorsStrings.absStateAllDecided.tr(), AppTone.success),
  AbsenceState.ended => (DoctorsStrings.absStateEnded.tr(), AppTone.neutral),
};

/// "Tuesday 25 Nov", "Tuesday 25 Nov to Friday 28 Nov" or "Tuesday 25 Nov, 6:00 pm to 10:00 pm".
String absenceDatesText(AbsenceEntity a, String languageCode) {
  final DateTime? from = DateTime.tryParse(a.fromDate);
  final DateTime? to = DateTime.tryParse(a.toDate);
  if (from == null || to == null) {
    return '';
  }
  final String first = AppFormat.weekdayDate(from, languageCode);
  if (a.hasWindow) {
    return DoctorsStrings.absWindow.tr(
      args: <String>[first, clockText(a.fromMin!), clockText(a.toMin!)],
    );
  }
  if (a.isOneDay) {
    return first;
  }
  return DoctorsStrings.absRange.tr(args: <String>[first, AppFormat.weekdayDate(to, languageCode)]);
}

/// The words kept on every booking a choice changes ("Doctor absent – sick").
String absenceWritten(AbsenceEntity a) {
  final String note = (a.reasonText ?? '').trim();
  final String out = DoctorsStrings.dayWritten.tr(
    args: <String>[note.isEmpty ? absenceReasonLabel(a.reason) : note],
  );
  return out.length > 200 ? out.substring(0, 200) : out;
}
