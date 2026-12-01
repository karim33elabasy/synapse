import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

class SaveDoctorParams extends Equatable {
  const SaveDoctorParams({
    required this.name,
    required this.departmentId,
    required this.offersAllOfSpecialty,
    this.id,
    this.title,
    this.phoneInput,
    this.notes,
    this.gender,
    this.spokenName,
    this.shownOnline,
    this.branchIds,
    this.confirmedDuplicate = false,
    this.member,
  });

  final String? id;
  final String name;
  final String? title;
  final String departmentId;

  /// What the person typed; checked and stored in E.164 form.
  final String? phoneInput;
  final String? notes;
  final PatientGender? gender;

  /// Empty: the voice says the written name.
  final String? spokenName;

  /// Shown on the clinic's website (specs/024); null leaves it as is.
  final bool? shownOnline;
  final List<String>? branchIds;
  final bool offersAllOfSpecialty;
  final bool confirmedDuplicate;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    title,
    departmentId,
    phoneInput,
    notes,
    branchIds,
    offersAllOfSpecialty,
    shownOnline,
    confirmedDuplicate,
  ];
}

class SetDoctorActiveParams extends Equatable {
  const SetDoctorActiveParams({required this.id, required this.active, this.member});

  final String id;
  final bool active;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, active];
}

/// A doctor's own follow-up rule; [policy] null = like the specialty (specs/visit-flow §3.3).
class SetDoctorFollowUpParams extends Equatable {
  const SetDoctorFollowUpParams({required this.id, required this.policy, this.member});

  final String id;
  final Map<String, Object?>? policy;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, policy];
}

class SetServiceRuleParams extends Equatable {
  const SetServiceRuleParams({
    required this.doctorId,
    required this.itemId,
    required this.rule,
    this.member,
  });

  final String doctorId;
  final String itemId;

  /// Null removes the exception.
  final String? rule;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[doctorId, itemId, rule];
}

class SaveDatedScheduleParams extends Equatable {
  const SaveDatedScheduleParams({
    required this.doctorId,
    required this.from,
    required this.to,
    required this.others,
    this.id,
    this.label,
    this.member,
  });

  final String? id;
  final String doctorId;
  final DateTime from;
  final DateTime to;
  final String? label;

  /// The doctor's other dated schedules, to refuse an overlap.
  final List<ScheduleEntity> others;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, doctorId, from, to, label];
}

/// One period to save. [existing] are the non-deleted periods of the same schedule; [today] decides
/// whether the schedule is in use. An empty `period.id` adds a new period.
class SavePeriodParams extends Equatable {
  const SavePeriodParams({
    required this.period,
    required this.schedule,
    required this.existing,
    required this.today,
    this.doctorBranchIds,
    this.reason,
    this.member,
  });

  final PeriodEntity period;
  final ScheduleEntity schedule;
  final List<PeriodEntity> existing;
  final DateTime today;

  /// The branches the doctor works in; null means every branch.
  final List<String>? doctorBranchIds;
  final String? reason;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[period, schedule, today, reason];
}

class EndPeriodParams extends Equatable {
  const EndPeriodParams({
    required this.period,
    required this.schedule,
    required this.today,
    this.reason,
    this.member,
  });

  final PeriodEntity period;
  final ScheduleEntity schedule;
  final DateTime today;
  final String? reason;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[period, schedule, today, reason];
}

class CopyPeriodParams extends Equatable {
  const CopyPeriodParams({
    required this.source,
    required this.weekdays,
    required this.schedule,
    required this.existing,
    required this.today,
    this.doctorBranchIds,
    this.reason,
    this.member,
  });

  final PeriodEntity source;

  /// ISO weekdays to copy to (the source's own day is skipped).
  final List<int> weekdays;
  final ScheduleEntity schedule;
  final List<PeriodEntity> existing;
  final DateTime today;
  final List<String>? doctorBranchIds;
  final String? reason;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[source, weekdays, schedule, today, reason];
}
