import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// The small «من الموقع» mark of a booking that came from the clinic's website (specs/024 US9), with «مستعجل»
/// after it when the website booked an urgent visit (kind `urgent`, US10); null for every other source. A request that still waits names itself already (`BookingStrings.statusRequested`),
/// so it gets no second mark unless [evenIfRequest].
String? websiteMark(AppointmentEntity a, {bool evenIfRequest = false}) {
  if (a.source != AppointmentSource.website || (a.status.isRequest && !evenIfRequest)) {
    return null;
  }
  final String site = BookingStrings.sourceWebsite.tr();
  return a.kind == AppointmentKind.urgent ? '$site · ${BookingStrings.kindUrgent.tr()}' : site;
}
