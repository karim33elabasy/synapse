import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';

class SaveDoctorParams extends Equatable {
  const SaveDoctorParams({
    required this.name,
    required this.departmentId,
    required this.offersAllOfSpecialty,
    this.id,
    this.title,
    this.phoneInput,
    this.notes,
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
