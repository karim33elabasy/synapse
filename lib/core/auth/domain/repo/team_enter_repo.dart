import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/failure/failure.dart';

/// The quiet "Synapse team" entry (specs/016 US7). Online only.
abstract class TeamEnterRepo {
  /// The clinics the admin may enter.
  Future<Either<Failure, List<TeamClinic>>> listClinics({required TeamCredentials credentials});

  /// Enters the clinic as its hidden "Synapse team" member. The session is held in memory only:
  /// nothing is saved on this PC, and it is gone when the app closes.
  Future<Either<Failure, CurrentMember>> enter({required TeamEnterParams params});
}
