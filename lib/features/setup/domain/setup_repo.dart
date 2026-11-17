import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

abstract class SetupRepo {
  Stream<Either<Failure, SetupStatus>> watch();

  Future<Either<Failure, Unit>> setDismissed(bool dismissed);

  /// Remembers the page of the guide the owner is on (this PC).
  Future<Either<Failure, Unit>> setPage(SetupPage page);

  /// Marks a step with a recommended setting as accepted by the owner (this PC).
  Future<Either<Failure, Unit>> confirm(SetupStep step);
}
