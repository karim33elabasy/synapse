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
  });

  final String id;
  final String doctorId;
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

  bool get isDeleted => deletedAt != null;

  /// Cancelled and no-show bookings do not take a place in a period.
  bool get isActive => !isDeleted && status != 'cancelled' && status != 'no_show';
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
