import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// Creates a service (id null) or changes one. The price is only set when a service is created.
class SaveServiceParams extends Equatable {
  const SaveServiceParams({
    required this.departmentId,
    required this.serviceType,
    required this.name,
    required this.nameI18n,
    required this.durationMin,
    this.id,
    this.code,
    this.price,
    this.confirmedDuplicate = false,
    this.member,
    this.costKind,
    this.costValue = 0,
    this.slots,
    this.shownOnline,
  });

  final String? id;
  final String departmentId;

  /// Shown on the clinic's website (specs/024); null leaves it as is.
  final bool? shownOnline;

  /// Slots in a row one booking takes (1–4); null: worked out from the length.
  final int? slots;
  final ServiceType serviceType;

  /// The lab or material cost (`none`, `fixed`, `percent`; specs/015 T022); null leaves it as is.
  final String? costKind;
  final int costValue;
  final String name;
  final Map<String, String> nameI18n;
  final String? code;
  final int durationMin;
  final Money? price;

  /// The person saw the "same name" warning and chose to save anyway.
  final bool confirmedDuplicate;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[
    id,
    departmentId,
    serviceType,
    name,
    nameI18n,
    code,
    durationMin,
    slots,
    price,
    confirmedDuplicate,
    costKind,
    costValue,
    shownOnline,
  ];
}

class SaveDepartmentParams extends Equatable {
  const SaveDepartmentParams({
    required this.name,
    required this.nameI18n,
    required this.colorIndex,
    this.id,
    this.member,
  });

  final String? id;
  final String name;
  final Map<String, String> nameI18n;
  final int colorIndex;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, name, nameI18n, colorIndex];
}

class SetActiveParams extends Equatable {
  const SetActiveParams({required this.id, required this.active, this.member});

  final String id;
  final bool active;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, active];
}
