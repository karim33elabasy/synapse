import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';

class JoinFamilyParams extends Equatable {
  const JoinFamilyParams({required this.patientId, required this.relativeId, this.role});
  final String patientId;
  final String relativeId;
  final String? role;
  @override
  List<Object?> get props => <Object?>[patientId, relativeId, role];
}

class JoinFamilyUsecase extends MainUsecase<Unit, JoinFamilyParams> {
  const JoinFamilyUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, Unit>> call({required JoinFamilyParams params}) => repo.joinFamily(
    patientId: params.patientId,
    relativeId: params.relativeId,
    role: params.role,
  );
}

class LeaveFamilyUsecase extends MainUsecase<Unit, String> {
  const LeaveFamilyUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      repo.leaveFamily(patientId: params);
}

class SetGuardianParams extends Equatable {
  const SetGuardianParams({
    required this.patientId,
    this.guardianContactId,
    this.name,
    this.phoneE164,
    this.relation,
  });
  final String patientId;
  final String? guardianContactId;
  final String? name;
  final String? phoneE164;
  final String? relation;
  @override
  List<Object?> get props => <Object?>[patientId, guardianContactId, name, phoneE164, relation];
}

class SetGuardianUsecase extends MainUsecase<Unit, SetGuardianParams> {
  const SetGuardianUsecase({required this.repo});
  final ProfileRepo repo;
  @override
  Future<Either<Failure, Unit>> call({required SetGuardianParams params}) => repo.setGuardian(
    patientId: params.patientId,
    guardianContactId: params.guardianContactId,
    name: params.name,
    phoneE164: params.phoneE164,
    relation: params.relation,
  );
}
