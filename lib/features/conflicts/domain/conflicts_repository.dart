import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';

/// Who booked an appointment, from which PC and when (shown in the conflict sheet).
class BookingOrigin {
  const BookingOrigin({this.createdBy, this.deviceId, this.createdAt});

  final String? createdBy;
  final String? deviceId;
  final DateTime? createdAt;
}

/// One booking of a conflict with its origin.
class ConflictBooking {
  const ConflictBooking({required this.appointment, required this.origin});

  final AppointmentEntity appointment;
  final BookingOrigin origin;
}

/// Open booking conflicts and the fixes reception can apply (slice 010 US6).
/// A period a booking can be moved to, with how full it is that day.
class PeriodTarget {
  const PeriodTarget({
    required this.id,
    required this.startsMin,
    required this.endsMin,
    required this.taken,
    this.label,
    this.max,
  });

  final String id;
  final int startsMin;
  final int endsMin;
  final String? label;
  final int taken;
  final int? max;

  bool get hasRoom => max == null || taken < max!;
}

abstract class ConflictsRepository {
  /// Synced open conflicts of the branch, merged by id with the ones this PC detects locally.
  Stream<List<BookingConflict>> watchOpen(String branchId);

  /// The open conflicts that involve one appointment.
  Stream<List<BookingConflict>> watchForAppointment(String appointmentId);

  /// The bookings of a conflict, with who booked them.
  Future<List<ConflictBooking>> bookings(List<String> appointmentIds);

  /// The next free number of [periodId] on that day (1 + highest used, deleted rows included).
  Future<int> nextNumber(String doctorId, String branchId, String date, String periodId);

  /// Gives the booking the next free number of its period. Returns the new number.
  Future<int> giveNextNumber(String appointmentId);

  /// Moves the booking to [periodId] (same doctor and day) with a new number.
  /// Returns the new number, or null when the period carries no number.
  Future<int?> moveToPeriod(String appointmentId, String periodId);

  /// Keeps the booking as an extra (over the limit) with the reason given.
  Future<void> keepBoth(
    String appointmentId, {
    required String reasonCode,
    String? reasonText,
    String? approvalId,
  });

  /// The doctor's other periods of that weekday in the branch, with how many bookings each holds.
  Future<List<PeriodTarget>> otherPeriods(
    String doctorId,
    String branchId,
    String date,
    String exceptPeriodId,
  );
}
