import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/time_input.dart';

/// The words of a failure for the screen. Most are their translation key; a few carry values
/// ("Dr Hany is away on Tuesday 25 Nov. Next working day: Thursday 27 Nov").
extension FailureText on Failure {
  String text(String languageCode) {
    final Failure f = this;
    if (f is DoctorAwayFailure && f.date != null) {
      final String day = AppFormat.weekdayDate(f.date!, languageCode);
      final DateTime? next = f.nextWorkingDate;
      return next == null
          ? BookingStrings.errDoctorAway.tr(args: <String>[f.doctorName, day])
          : BookingStrings.errDoctorAwayNext.tr(
              args: <String>[f.doctorName, day, AppFormat.weekdayDate(next, languageCode)],
            );
    }
    if (f is WalkInLateFailure) {
      return messageKey.tr(
        args: <String>[
          TimeInput.clock(f.lastMin, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr()),
        ],
      );
    }
    return messageKey.trMessage();
  }
}

/// The words of a message key. Keys whose text shows an example phone number get the clinic
/// country's example (review A item 1); every other key is its plain translation.
extension MessageKeyText on String {
  static const Set<String> _phoneExample = <String>{
    PatientsStrings.vPhoneInvalid,
    DoctorsStrings.validationPhone,
    PatientsStrings.phoneHint,
  };

  String trMessage() =>
      _phoneExample.contains(this) ? this.tr(args: <String>[PhoneUtil.example()]) : this.tr();
}
