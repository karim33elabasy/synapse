import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// "Away · Sick" for the calendar and the doctor's week (specs/011 US1), with the hours of a part
/// of a day when [withHours].
String awayText(DoctorDayStatus s, {bool withHours = false}) {
  final DayAbsenceReason? r = s.reason;
  final String why = r == null
      ? ''
      : switch (r) {
          DayAbsenceReason.sick => DoctorsStrings.dayReasonSick,
          DayAbsenceReason.travel => DoctorsStrings.dayReasonTravel,
          DayAbsenceReason.conference => DoctorsStrings.dayReasonConference,
          DayAbsenceReason.personal => DoctorsStrings.dayReasonPersonal,
          DayAbsenceReason.emergency => DoctorsStrings.dayReasonEmergency,
          DayAbsenceReason.other => DoctorsStrings.dayReasonOther,
        }.tr();
  final String hours = withHours && s.hasWindow
      ? ' · ${clockText(s.fromMin!)}–${clockText(s.toMin!)}'
      : '';
  return BookingStrings.awayBlock.tr(args: <String>['$why$hours']);
}
