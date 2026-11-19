import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// "Dr Mona (for Dr Hany)" when a substitute covers a booking in place (specs/011 R5), else the
/// doctor's name alone. For text that is not a widget (a PDF, a search line).
String coveredForText(String doctorName, String? coveredForName) {
  final String other = (coveredForName ?? '').trim();
  return other.isEmpty
      ? doctorName
      : DoctorsStrings.coveredFor.tr(args: <String>[doctorName, other]);
}

/// The doctor of a booking as words, with the doctor a substitute covers for; null when the query
/// did not join the doctor's name.
String? appointmentDoctorText(AppointmentEntity a) =>
    a.doctorName == null ? null : coveredForText(a.doctorName!, a.coveredForName);

/// The doctor of a booking or ticket, with the doctor a substitute covers for: one shared label
/// for every screen that shows who sees the patient (calendar, queue, desk, room, visit, timeline).
class CoveredForLabel extends StatelessWidget {
  const CoveredForLabel({
    required this.doctorName,
    this.coveredForName,
    this.style,
    this.maxLines = 1,
    super.key,
  });

  final String doctorName;

  /// The absent doctor; null when the booking is seen by its own doctor.
  final String? coveredForName;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Text(
    coveredForText(doctorName, coveredForName),
    style: style,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
  );
}
