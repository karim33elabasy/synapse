import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/utils/app_format.dart';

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
    return messageKey.tr();
  }
}
