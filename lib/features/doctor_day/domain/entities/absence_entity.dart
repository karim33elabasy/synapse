import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Where an absence stands (specs/011 data-model "Derived state").
enum AbsenceState {
  /// At least one affected booking has no decision yet.
  decisionsNeeded,

  /// Every affected booking has a decision (or none is affected).
  allDecided,

  /// Ended by reception.
  ended,
}

/// One doctor absence (`doctor_absences`): the doctor, the branches, the dates, an optional part of
/// a day, the reason and an optional default substitute. Its day rows (`doctor_day_status`) stay the
/// booking guard. Dates are `yyyy-MM-dd`; minutes are after the clinic's midnight.
class AbsenceEntity extends Equatable {
  const AbsenceEntity({
    required this.id,
    required this.doctorId,
    required this.fromDate,
    required this.toDate,
    required this.reason,
    this.branchIds,
    this.fromMin,
    this.toMin,
    this.periodId,
    this.reasonText,
    this.defaultSubstituteId,
    this.isEnded = false,
    this.isShift = false,
    this.endedAt,
    this.endedReason,
    this.createdAt,
  });

  factory AbsenceEntity.fake({String id = 'abs-1', List<String>? branchIds}) => AbsenceEntity(
    id: id,
    doctorId: 'doc-1',
    fromDate: '2026-11-25',
    toDate: '2026-11-25',
    reason: DayAbsenceReason.sick,
    branchIds: branchIds ?? const <String>['br-1'],
  );

  final String id;
  final String doctorId;

  /// Null: all of the doctor's branches.
  final List<String>? branchIds;
  final String fromDate;
  final String toDate;
  final int? fromMin;
  final int? toMin;

  /// The doctor's period the window was chosen from (for its name).
  final String? periodId;
  final DayAbsenceReason reason;
  final String? reasonText;
  final String? defaultSubstituteId;
  final bool isEnded;

  /// A late start or an early end of one day (specs/011 US4), not an absence: its bookings are the
  /// ones the shift change lists, and it has no "away" day rows.
  final bool isShift;
  final DateTime? endedAt;
  final String? endedReason;

  /// When it was recorded (UTC); null until read back.
  final DateTime? createdAt;

  bool get allBranches => branchIds == null;
  bool get hasWindow => fromMin != null && toMin != null;
  bool get isOneDay => fromDate == toDate;

  /// The number of days, both ends included.
  int get days {
    final DateTime? a = DateTime.tryParse(fromDate);
    final DateTime? b = DateTime.tryParse(toDate);
    if (a == null || b == null) {
      return 1;
    }
    return DateTime.utc(
          b.year,
          b.month,
          b.day,
        ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
        1;
  }

  /// Whether [branchId] is one of the absence's branches; [doctorBranches] stands for "all".
  bool covers(String branchId, {List<String> doctorBranches = const <String>[]}) =>
      branchIds?.contains(branchId) ??
      (doctorBranches.isEmpty || doctorBranches.contains(branchId));

  /// The derived state, from how many affected bookings there are and how many have a decision.
  AbsenceState stateOf({required int affected, int decided = 0}) {
    if (isEnded) {
      return AbsenceState.ended;
    }
    return decided >= affected ? AbsenceState.allDecided : AbsenceState.decisionsNeeded;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    branchIds,
    fromDate,
    toDate,
    fromMin,
    toMin,
    periodId,
    reason,
    reasonText,
    defaultSubstituteId,
    isEnded,
    isShift,
    endedAt,
    endedReason,
    createdAt,
  ];
}

/// What the absence form saves (before it has an id).
class AbsenceDraft extends Equatable {
  const AbsenceDraft({
    required this.doctorId,
    required this.from,
    required this.to,
    required this.reason,
    this.branchIds,
    this.dayBranchIds = const <String>[],
    this.fromMin,
    this.toMin,
    this.periodId,
    this.reasonText = '',
    this.defaultSubstituteId,
  });

  final String doctorId;

  /// Null: all of the doctor's branches (stored as such on the absence).
  final List<String>? branchIds;

  /// The branches that get a day row: [branchIds], or every branch of the doctor.
  final List<String> dayBranchIds;
  final DateTime from;
  final DateTime to;
  final int? fromMin;
  final int? toMin;
  final String? periodId;
  final DayAbsenceReason reason;
  final String reasonText;
  final String? defaultSubstituteId;

  bool get hasWindow => fromMin != null || toMin != null;

  /// Each day of the absence, `from` to `to` included.
  List<DateTime> get daysList => <DateTime>[
    for (
      DateTime d = DateTime(from.year, from.month, from.day);
      !d.isAfter(DateTime(to.year, to.month, to.day));
      d = DateTime(d.year, d.month, d.day + 1)
    )
      d,
  ];

  AbsenceDraft copyWith({
    List<String>? branchIds,
    bool allBranches = false,
    List<String>? dayBranchIds,
    DateTime? from,
    DateTime? to,
    int? fromMin,
    int? toMin,
    bool clearWindow = false,
    String? periodId,
    DayAbsenceReason? reason,
    String? reasonText,
    String? defaultSubstituteId,
    bool clearSubstitute = false,
  }) => AbsenceDraft(
    doctorId: doctorId,
    branchIds: allBranches ? null : (branchIds ?? this.branchIds),
    dayBranchIds: dayBranchIds ?? this.dayBranchIds,
    from: from ?? this.from,
    to: to ?? this.to,
    fromMin: clearWindow ? null : (fromMin ?? this.fromMin),
    toMin: clearWindow ? null : (toMin ?? this.toMin),
    periodId: clearWindow ? null : (periodId ?? this.periodId),
    reason: reason ?? this.reason,
    reasonText: reasonText ?? this.reasonText,
    defaultSubstituteId: clearSubstitute ? null : (defaultSubstituteId ?? this.defaultSubstituteId),
  );

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    branchIds,
    dayBranchIds,
    from,
    to,
    fromMin,
    toMin,
    periodId,
    reason,
    reasonText,
    defaultSubstituteId,
  ];
}
