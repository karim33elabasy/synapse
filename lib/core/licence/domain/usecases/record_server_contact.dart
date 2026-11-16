import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// The PC has just heard from the server at [serverNow]: the clock is re-anchored and the
/// offline counters start again (research R6).
class RecordServerContact extends MainUsecase<Unit, DateTime> {
  const RecordServerContact({required this.clock, required this.repo});

  final TrustedClock clock;
  final LicenceRepository repo;

  @override
  Future<Either<Failure, Unit>> call({required DateTime params}) async {
    try {
      await clock.recordContact(params);
    } on Object catch (e, s) {
      return Left<Failure, Unit>(
        StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$s'),
      );
    }
    return repo.writeOfflineOverDay(null);
  }
}
