import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// App-wide alerts list. State is the list, newest first.
class AlertsCubit extends Cubit<List<AlertEntity>> {
  AlertsCubit({
    required this.watchAlertsUsecase,
    required this.raiseAlertUsecase,
    required this.markAlertsReadUsecase,
  }) : super(const <AlertEntity>[]);

  final WatchAlertsUsecase watchAlertsUsecase;
  final RaiseAlertUsecase raiseAlertUsecase;
  final MarkAlertsReadUsecase markAlertsReadUsecase;

  StreamSubscription<Either<Failure, List<AlertEntity>>>? _subscription;

  int get unread => state.where((AlertEntity a) => !a.isRead).length;

  void watch() {
    _subscription?.cancel();
    _subscription = watchAlertsUsecase(params: const NoParams())
        .listen((Either<Failure, List<AlertEntity>> r) {
          r.fold((Failure _) {}, emit);
        });
  }

  Future<void> raise(AlertEntity alert) => raiseAlertUsecase(params: alert);

  Future<void> markAllRead() => markAlertsReadUsecase(params: const NoParams());

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
