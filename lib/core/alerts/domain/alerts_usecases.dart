import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/domain/alerts_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchAlertsUsecase extends StreamUsecase<List<AlertEntity>, NoParams> {
  const WatchAlertsUsecase({required this.repo});

  final AlertsRepo repo;

  @override
  Stream<Either<Failure, List<AlertEntity>>> call({required NoParams params}) => repo.watchAlerts();
}

class RaiseAlertUsecase extends MainUsecase<void, AlertEntity> {
  const RaiseAlertUsecase({required this.repo});

  final AlertsRepo repo;

  @override
  Future<Either<Failure, void>> call({required AlertEntity params}) =>
      repo.raiseAlert(alert: params);
}

class MarkAlertsReadUsecase extends MainUsecase<void, NoParams> {
  const MarkAlertsReadUsecase({required this.repo});

  final AlertsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.markAllRead();
}
