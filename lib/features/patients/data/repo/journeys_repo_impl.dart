import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/local_journeys_datasource.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';

class JourneysRepoImpl with RepoExecutor implements JourneysRepo {
  const JourneysRepoImpl({required this.local});

  final LocalJourneysDatasource local;

  @override
  Stream<Either<Failure, List<JourneyEntity>>> watchJourneys({required String contactId}) =>
      executeStream(() => local.watchJourneys(contactId));

  @override
  Future<Either<Failure, JourneySubjects>> subjects() => execute(local.subjects);

  @override
  Future<Either<Failure, Unit>> open({required OpenJourneyParams params}) => execute(() async {
    await local.open(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setStage({required JourneyStageParams params}) => execute(() async {
    await local.setStage(params);
    return unit;
  });
}
