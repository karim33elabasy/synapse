import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

abstract class SetupRepo {
  Stream<Either<Failure, SetupStatus>> watch();

  Future<Either<Failure, Unit>> setDismissed(bool dismissed);
}
