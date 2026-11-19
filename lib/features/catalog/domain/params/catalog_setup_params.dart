import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';

/// Tick one preset specialty: its department, services and diagnoses, once.
class TickSpecialtyParams extends Equatable {
  const TickSpecialtyParams({required this.preset, required this.specialtyKey, this.member});

  final PresetCatalog preset;
  final String specialtyKey;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[preset, specialtyKey];
}

/// Untick one department (a preset specialty or one the clinic named itself).
class UntickSpecialtyParams extends Equatable {
  const UntickSpecialtyParams({required this.preset, required this.departmentId, this.member});

  final PresetCatalog preset;
  final String departmentId;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[preset, departmentId];
}

/// Rename a service or diagnosis in one language.
class RenameItemParams extends Equatable {
  const RenameItemParams({
    required this.id,
    required this.kind,
    required this.languageCode,
    required this.name,
    this.member,
  });

  final String id;
  final PresetItemKind kind;
  final String languageCode;
  final String name;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[id, kind, languageCode, name];
}

/// Add a diagnosis to a department, named in one language.
class AddDiagnosisParams extends Equatable {
  const AddDiagnosisParams({
    required this.departmentId,
    required this.languageCode,
    required this.name,
    this.member,
  });

  final String departmentId;
  final String languageCode;
  final String name;
  final CurrentMember? member;

  @override
  List<Object?> get props => <Object?>[departmentId, languageCode, name];
}
