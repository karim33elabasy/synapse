import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/domain/alerts_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Alerts kept in memory for this session. Later slices feed this from synced rows.
class AlertsRepoImpl implements AlertsRepo {
  AlertsRepoImpl({required this.service});

  final AlertsService service;
  final List<AlertEntity> _alerts = <AlertEntity>[];
  final StreamController<void> _changed = StreamController<void>.broadcast(sync: true);

  List<AlertEntity> get _newestFirst => List<AlertEntity>.of(_alerts.reversed);

  @override
  Stream<Either<Failure, List<AlertEntity>>> watchAlerts() async* {
    yield Right<Failure, List<AlertEntity>>(_newestFirst);
    await for (final _ in _changed.stream) {
      yield Right<Failure, List<AlertEntity>>(_newestFirst);
    }
  }

  @override
  Future<Either<Failure, void>> raiseAlert({required AlertEntity alert}) async {
    _alerts.add(alert);
    _changed.add(null);
    try {
      await service.show(
        id: alert.id.hashCode & 0x7fffffff,
        title: trCounted(alert.titleKey, alert.titleArgs),
        body: alert.bodyKey == null ? null : trCounted(alert.bodyKey!, alert.bodyArgs),
        route: alert.route,
      );
    } catch (e) {
      // The toast is an extra; the alert is already in the list.
      AppLogger.warn('notification failed: ${e.runtimeType}');
    }
    return const Right<Failure, void>(null);
  }

  @override
  Future<Either<Failure, void>> markAllRead() async {
    for (int i = 0; i < _alerts.length; i++) {
      _alerts[i] = _alerts[i].copyWith(isRead: true);
    }
    _changed.add(null);
    return const Right<Failure, void>(null);
  }
}
