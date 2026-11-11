import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class AlertsRepo {
  /// Live list, newest first.
  Stream<Either<Failure, List<AlertEntity>>> watchAlerts();

  /// Adds to the in-app list and raises an operating-system notification where supported.
  /// The alert is always added, even when the notification fails.
  Future<Either<Failure, void>> raiseAlert({required AlertEntity alert});

  Future<Either<Failure, void>> markAllRead();
}
