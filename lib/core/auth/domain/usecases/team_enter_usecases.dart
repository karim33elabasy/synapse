import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/auth/domain/repo/team_enter_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class ListTeamClinicsUsecase extends MainUsecase<List<TeamClinic>, TeamCredentials> {
  const ListTeamClinicsUsecase({required this.repo});

  final TeamEnterRepo repo;

  @override
  Future<Either<Failure, List<TeamClinic>>> call({required TeamCredentials params}) =>
      repo.listClinics(credentials: params);
}

class EnterClinicAsTeamUsecase extends MainUsecase<CurrentMember, TeamEnterParams> {
  const EnterClinicAsTeamUsecase({required this.repo});

  final TeamEnterRepo repo;

  @override
  Future<Either<Failure, CurrentMember>> call({required TeamEnterParams params}) =>
      repo.enter(params: params);
}
