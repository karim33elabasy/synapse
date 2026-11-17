/// The five ways bookings can disagree with each other.
enum ConflictKind {
  timeClash('time_clash'),
  sameNumber('same_number'),
  overLimit('over_limit'),
  patientTwice('patient_twice'),
  periodGone('period_gone');

  const ConflictKind(this.wire);

  /// The value stored in `booking_conflicts.kind`.
  final String wire;

  static ConflictKind? fromWire(String? v) {
    for (final k in ConflictKind.values) {
      if (k.wire == v) return k;
    }
    return null;
  }
}

/// One conflict found among a doctor's bookings on one day.
class BookingConflict {
  const BookingConflict({
    required this.id,
    required this.kind,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.appointmentIds,
    this.periodId,
    this.detail = const <String, Object?>{},
  });

  final String id;
  final ConflictKind kind;
  final String doctorId;
  final String branchId;
  final String date;
  final String? periodId;

  /// Sorted, at least one.
  final List<String> appointmentIds;
  final Map<String, Object?> detail;
}
