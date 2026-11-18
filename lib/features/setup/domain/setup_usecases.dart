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

/// Remembers the page of the guide the owner is on, so it opens there next time.
class SetSetupPageUsecase extends MainUsecase<Unit, SetupPage> {
  const SetSetupPageUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetupPage params}) => repo.setPage(params);
}

/// The owner pressed Next on a step that already has its recommended setting.
class ConfirmSetupStepUsecase extends MainUsecase<Unit, SetupStep> {
  const ConfirmSetupStepUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetupStep params}) => repo.confirm(params);
}
