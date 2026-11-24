import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';

/// The report "Services and diagnoses with no next step", worked out on this PC from synced data (offline).
abstract class NextStepsRepo {
  /// The lines for the last [days] days, highest "no next step" first; again whenever the data changes.
  Stream<Either<Failure, List<NextStepRow>>> watch({required int days});
}
