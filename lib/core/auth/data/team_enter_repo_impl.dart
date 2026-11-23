import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/data/team_enter_remote.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/auth/domain/failures/team_failures.dart';
import 'package:synapse/core/auth/domain/repo/team_enter_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';

/// The "Synapse team" entry. Nothing it does is written on this PC: no `member_sessions` row, no
/// saved session, no quick sign-in (specs/016 US7).
class TeamEnterRepoImpl with RepoExecutor implements TeamEnterRepo {
  const TeamEnterRepoImpl({required this.remote, required this.registration});

  final TeamEnterRemote remote;

  /// This PC's registration, when it has one: only the clinic whose data is on this PC can be
  /// entered from it.
  final DeviceRegistrationEntity? Function() registration;

  @override
  Future<Either<Failure, List<TeamClinic>>> listClinics({required TeamCredentials credentials}) {
    return execute<List<TeamClinic>>(() async {
      final List<TeamClinic> clinics = await remote.listClinics(credentials);
      final String? mine = registration()?.orgId;
      // This PC's clinic first: it is the one that can be entered here.
      return <TeamClinic>[
        ...clinics.where((TeamClinic c) => c.id == mine),
        ...clinics.where((TeamClinic c) => c.id != mine),
      ];
    });
  }

  @override
  Future<Either<Failure, CurrentMember>> enter({required TeamEnterParams params}) {
    return execute<CurrentMember>(() async {
      final DeviceRegistrationEntity? reg = registration();
      if (reg != null && reg.orgId != params.clinicId) {
        throw TeamOtherClinicFailure(pcClinicName: reg.orgName);
      }
      return remote.enter(params.credentials, params.clinicId);
    });
  }
}
