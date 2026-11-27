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

/// Why the doctor is not available (the day row and the absence record share the codes).
enum DayAbsenceReason {
  sick('sick'),
  travel('travel'),
  conference('conference'),
  personal('personal'),
  emergency('emergency'),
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
    this.absenceId,
    this.fromMin,
    this.toMin,
    this.startMin,
    this.endsMin,
    this.arrivedAt,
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

  /// The absence record that wrote this row (specs/011 US1); null for rows written before it.
  final String? absenceId;

  /// Part of a day of an [DayStatusKind.absent] row, in clinic minutes; both null: the whole day.
  final int? fromMin;
  final int? toMin;

  /// Late: the shift starts at this minute. Leaving early: it ends at [endsMin]. Beside [kind].
  final int? startMin;
  final int? endsMin;

  /// Reception marked the doctor arrived (the attendance card, phase 2); null: not yet.
  final DateTime? arrivedAt;

  /// Absent for only part of the day.
  bool get hasWindow => isAbsent && fromMin != null && toMin != null;

  /// Absent at clinic minute [m]: always for a whole-day absence, inside the window otherwise.
  /// A null [m] (time unknown) counts as absent.
  bool absentAt(int? m) {
    if (!isAbsent) {
      return false;
    }
    if (!hasWindow || m == null) {
      return true;
    }
    return m >= fromMin! && m < toMin!;
  }

  /// Absent during any part of [from]–[to] (clinic minutes, [to] exclusive).
  bool absentDuring(int from, int to) {
    if (!isAbsent) {
      return false;
    }
    if (!hasWindow) {
      return true;
    }
    return from < toMin! && to > fromMin!;
  }

  /// The end of the doctor's day: [endsMin], or the old "leaves at" time.
  int? get dayEndMin => endsMin ?? (kind == DayStatusKind.leavesAt ? leavesAtMin : null);

  bool get isAvailable => kind == DayStatusKind.available;
  bool get isAbsent => kind == DayStatusKind.absent;

  /// Coming late: minutes late (rows written before specs/011) or a later start ([startMin]).
  bool get isLate => ((lateMin ?? 0) > 0 || startMin != null) && !isAbsent;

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
    String? absenceId,
    int? fromMin,
    int? toMin,
    int? startMin,
    int? endsMin,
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
    absenceId: absenceId ?? this.absenceId,
    fromMin: fromMin ?? this.fromMin,
    toMin: toMin ?? this.toMin,
    startMin: startMin ?? this.startMin,
    endsMin: endsMin ?? this.endsMin,
    arrivedAt: arrivedAt,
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
    absenceId,
    fromMin,
    toMin,
    startMin,
    endsMin,
    arrivedAt,
  ];
}
