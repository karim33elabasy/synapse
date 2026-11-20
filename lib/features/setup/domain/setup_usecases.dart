import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/clinic_identity.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

class WatchSetupStatusUsecase extends StreamUsecase<SetupStatus, NoParams> {
  const WatchSetupStatusUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Stream<Either<Failure, SetupStatus>> call({required NoParams params}) => repo.watch();
}

/// The practice run's progress (live counts on the practice copy).
class WatchPracticeCountsUsecase extends StreamUsecase<PracticeCounts, NoParams> {
  const WatchPracticeCountsUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Stream<Either<Failure, PracticeCounts>> call({required NoParams params}) =>
      repo.watchPracticeCounts();
}

/// "Skip for now" (true) or reopening the guide later (false). Kept on this PC.
class SetSetupDismissedUsecase extends MainUsecase<Unit, bool> {
  const SetSetupDismissedUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required bool params}) => repo.setDismissed(params);
}

/// Remembers the page of the guide this person is on, so it opens there next time.
class SetSetupPageUsecase extends MainUsecase<Unit, SetupPage> {
  const SetSetupPageUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetupPage params}) => repo.setPage(params);
}

/// "What kind of clinic is this?": picks the recommended answers on later pages.
class SetClinicKindUsecase extends MainUsecase<Unit, ClinicKind> {
  const SetClinicKindUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ClinicKind params}) => repo.setKind(params);
}

/// The owner pressed Next on a page that already has its recommended setting.
class AcceptSetupDefaultUsecase extends MainUsecase<Unit, SetupPage> {
  const AcceptSetupDefaultUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetupPage params}) {
    if (!params.hasDefault) {
      return Future<Either<Failure, Unit>>.value(const Right<Failure, Unit>(unit));
    }
    return repo.accept(params);
  }
}

/// "Start for real" or "Finish without practice": the guide is finished for the whole clinic.
class FinishSetupUsecase extends MainUsecase<Unit, NoParams> {
  const FinishSetupUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) => repo.finish();
}

/// Saves the clinic identity page after checking it.
class SaveClinicIdentityUsecase extends MainUsecase<Unit, ClinicIdentity> {
  const SaveClinicIdentityUsecase({required this.repo});

  final SetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ClinicIdentity params}) => params.validate().fold(
    (ValidationFailure f) => Future<Either<Failure, Unit>>.value(Left<Failure, Unit>(f)),
    (ClinicIdentity ok) => repo.saveIdentity(ok),
  );
}
