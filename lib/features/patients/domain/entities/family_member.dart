import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/family_role.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

/// A patient of the same family, with what they owe (minor units, never negative).
class FamilyMember extends Equatable {
  const FamilyMember({required this.patient, this.role, this.balanceMinor = 0});

  final PatientSummaryEntity patient;
  final FamilyRole? role;
  final int balanceMinor;

  @override
  List<Object?> get props => <Object?>[patient, role, balanceMinor];
}
