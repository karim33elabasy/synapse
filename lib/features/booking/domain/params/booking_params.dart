import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

class BookParams {
  const BookParams({
    required this.member,
    required this.contactId,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.startsMin,
    required this.minutes,
    required this.settings,
    this.itemId,
    this.kind = AppointmentKind.newVisit,
    this.source = AppointmentSource.desk,
    this.notes,
    this.sameDayConfirmed = false,
  });

  final CurrentMember? member;
  final String contactId;
  final String doctorId;
  final String branchId;
  final String? itemId;

  /// The clinic day (midnight).
  final DateTime date;
  final int startsMin;
  final int minutes;

  /// The doctor's booking settings in force (the doctor's row over the clinic defaults).
  final BookingSettings settings;
  final AppointmentKind kind;
  final AppointmentSource source;
  final String? notes;

  /// The receptionist confirmed a second booking of the patient with the doctor that day.
  final bool sameDayConfirmed;
}

class RescheduleParams {
  const RescheduleParams({
    required this.member,
    required this.appointment,
    required this.date,
    required this.startsMin,
    required this.settings,
    this.doctorId,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final String? doctorId;
  final DateTime date;
  final int startsMin;
  final BookingSettings settings;
}

class CancelParams {
  const CancelParams({
    required this.member,
    required this.appointment,
    required this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final String? reasonCode;
  final String? reasonText;
}

enum ConfirmOutcome { confirmed, noAnswer, cancelled }

class ConfirmCallParams {
  const ConfirmCallParams({
    required this.member,
    required this.appointment,
    required this.outcome,
    this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final ConfirmOutcome outcome;
  final String? reasonCode;
  final String? reasonText;
}

class SaveBookingSettingsParams {
  const SaveBookingSettingsParams({
    required this.member,
    required this.doctorId,
    required this.settings,
  });

  final CurrentMember? member;
  final String doctorId;

  /// Null resets the doctor to the clinic defaults.
  final BookingSettings? settings;
}
