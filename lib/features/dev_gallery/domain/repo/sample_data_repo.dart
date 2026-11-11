import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';

/// Test data for checking speed. Development tools only; never in a clinic build.
abstract class SampleDataRepo {
  /// Inserts [count] generated patients in batches. Their numbers start with `SMP-`.
  Future<Either<Failure, int>> loadSamplePatients({required int count});

  /// Removes only the sample patients. Returns how many were removed.
  Future<Either<Failure, int>> clearSamplePatients();
}
