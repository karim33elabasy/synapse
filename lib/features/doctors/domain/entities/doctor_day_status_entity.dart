import 'package:equatable/equatable.dart';

/// What reception said about one doctor for one day (specs/011, first slice).
enum DayStatusKind {
  /// No override: the doctor works as scheduled ("Back today" writes this).
  available('available'),

  /// No more bookings or walk-ins today; the patients already booked are still seen.
  closed('closed'),

  /// At most [DoctorDayStatus.maxBookings] patients today (bookings and walk-ins together).
  limited('limited'),

  /// Leaves at [DoctorDayStatus.leavesAtMin]: no booking after that time.
  leavesAt('leaves_at'),

  /// Not available today (left for an emergency, sick, other).
  absent('absent');

  const DayStatusKind(this.value);
  final String value;

  static DayStatusKind fromValue(Object? v) => DayStatusKind.values.firstWhere(
    (DayStatusKind k) => k.value == v,
    orElse: () => DayStatusKind.available,
  );
}

/// Why the doctor is not available.
enum DayAbsenceReason {
  emergency('emergency'),
  sick('sick'),
  other('other');

  const DayAbsenceReason(this.value);
  final String value;

  static DayAbsenceReason? fromValue(Object? v) {
    for (final DayAbsenceReason r in DayAbsenceReason.values) {
      if (r.value == v) {
        return r;
      }
    }
    return null;
  }
}

/// One doctor's override for one day at one branch. [date] is `yyyy-MM-dd`.
class DoctorDayStatus extends Equatable {
  const DoctorDayStatus({
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.kind,
    this.id = '',
    this.maxBookings,
    this.leavesAtMin,
    this.reason,
    this.reasonText,
    this.lateMin,
  });

  factory DoctorDayStatus.fake({DayStatusKind kind = DayStatusKind.closed}) => DoctorDayStatus(
    id: 'dds-1',
    doctorId: 'doc-1',
    branchId: 'br-1',
    date: '2026-11-18',
    kind: kind,
    maxBookings: kind == DayStatusKind.limited ? 20 : null,
    leavesAtMin: kind == DayStatusKind.leavesAt ? 15 * 60 : null,
    reason: kind == DayStatusKind.absent ? DayAbsenceReason.emergency : null,
  );

  final String id;
  final String doctorId;
  final String branchId;
  final String date;
  final DayStatusKind kind;
  final int? maxBookings;

  /// Minutes since the clinic's midnight.
  final int? leavesAtMin;
  final DayAbsenceReason? reason;
  final String? reasonText;

  /// "Coming late": minutes late today (1–600), beside [kind]; null when on time.
  final int? lateMin;

  bool get isAvailable => kind == DayStatusKind.available;
  bool get isAbsent => kind == DayStatusKind.absent;
  bool get isLate => (lateMin ?? 0) > 0 && !isAbsent;

  /// Something to show: an override, or the doctor coming late.
  bool get hasNews => !isAvailable || isLate;

  DoctorDayStatus copyWith({
    DayStatusKind? kind,
    int? maxBookings,
    int? leavesAtMin,
    DayAbsenceReason? reason,
    String? reasonText,
    int? lateMin,
    bool clearLate = false,
  }) => DoctorDayStatus(
    id: id,
    doctorId: doctorId,
    branchId: branchId,
    date: date,
    kind: kind ?? this.kind,
    maxBookings: maxBookings ?? this.maxBookings,
    leavesAtMin: leavesAtMin ?? this.leavesAtMin,
    reason: reason ?? this.reason,
    reasonText: reasonText ?? this.reasonText,
    lateMin: clearLate ? null : (lateMin ?? this.lateMin),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    branchId,
    date,
    kind,
    maxBookings,
    leavesAtMin,
    reason,
    reasonText,
    lateMin,
  ];
}
