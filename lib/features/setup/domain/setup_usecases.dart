import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

class WatchSetupStatusUsecase extends StreamUsecase<SetupStatus, NoParams> {
  const WatchSetupStatusUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Stream<Either<Failure, SetupStatus>> call({required NoParams params}) => repo.watch();
}

/// "Skip for now" (true) or reopening the guide later (false). Kept on this PC.
class SetSetupDismissedUsecase extends MainUsecase<Unit, bool> {
  const SetSetupDismissedUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required bool params}) => repo.setDismissed(params);
}
