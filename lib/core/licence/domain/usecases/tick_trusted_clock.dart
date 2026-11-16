import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Saves the highest time seen and the running counter. Runs every minute and when the app
/// closes, so a PC switched off still remembers how long it has been running.
class TickTrustedClock extends MainUsecase<Unit, NoParams> {
  const TickTrustedClock({required this.clock});

  final TrustedClock clock;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async {
    try {
      await clock.persist();
      return const Right<Failure, Unit>(unit);
    } on Object catch (e, s) {
      return Left<Failure, Unit>(
        StorageFailure(errorMessage: e.runtimeType.toString(), errorTrace: '$s'),
      );
    }
  }
}
