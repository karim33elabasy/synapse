import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';

/// What a journey can be about: the clinic's specialties and services.
class JourneySubjects {
  const JourneySubjects({
    this.departments = const <FilterOption>[],
    this.items = const <FilterOption>[],
  });

  final List<FilterOption> departments;
  final List<FilterOption> items;
}

/// Journeys (`opportunities`, specs/016 US2): written on this PC and sent through `merge_row`.
abstract class JourneysRepo {
  /// The person's journeys: open ones first, newest first.
  Stream<Either<Failure, List<JourneyEntity>>> watchJourneys({required String contactId});

  Future<Either<Failure, JourneySubjects>> subjects();

  Future<Either<Failure, Unit>> open({required OpenJourneyParams params});

  Future<Either<Failure, Unit>> setStage({required JourneyStageParams params});
}
