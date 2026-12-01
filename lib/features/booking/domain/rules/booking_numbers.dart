/// A light view of an appointment, with just what the numbering and capacity rules need.
class ApptLite {
  const ApptLite({
    required this.id,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.status,
    this.periodId,
    this.bookingMode = 'fixed_time',
    this.bookingNo,
    this.contactId,
    this.startAt,
    this.endAt,
    this.isExtra = false,
    this.deletedAt,
    this.coveredForDoctorId,
    this.holdCounts,
  });

  final String id;

  /// The doctor seeing the booking; [coveredForDoctorId] the absent doctor a substitute covers for.
  final String doctorId;
  final String? coveredForDoctorId;

  /// The doctor the booking belongs to: periods, numbers and conflicts key on it (specs/011 R5,
  /// the same as the server's `coalesce(covered_for_doctor_id, doctor_id)`).
  String get ownerDoctorId => coveredForDoctorId ?? doctorId;
  final String branchId;
  final String date;
  final String? periodId;
  final String bookingMode;
  final int? bookingNo;
  final String status;
  final String? contactId;
  final DateTime? startAt;
  final DateTime? endAt;
  final bool isExtra;
  final DateTime? deletedAt;

  /// How a website request's hold counts (`capacity` | `online_share` | `outside`); null reads as capacity.
  final String? holdCounts;

  bool get isDeleted => deletedAt != null;

  /// Cancelled and no-show bookings do not take a place in a period; a website request does only when its
  /// hold counts as a real place (specs/024 FR-034a).
  bool get isActive =>
      !isDeleted &&
      status != 'cancelled' &&
      status != 'no_show' &&
      (status != 'requested' || holdCounts == null || holdCounts == 'capacity');
}

/// The next booking number for one (doctor, branch, date, period): 1 + the highest number used.
///
/// Every status counts, deleted rows too, so a number is never reused. Gaps are not filled.
/// When [periodId] is given, only rows of that period are looked at.
int nextBookingNo(Iterable<ApptLite> appts, {String? periodId}) {
  int highest = 0;
  for (final ApptLite a in appts) {
    if (periodId != null && a.periodId != periodId) {
      continue;
    }
    final int? n = a.bookingNo;
    if (n != null && n > highest) {
      highest = n;
    }
  }
  return highest + 1;
}
