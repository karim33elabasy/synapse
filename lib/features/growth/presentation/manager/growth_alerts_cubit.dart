import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';

class GrowthAlertsState extends Equatable {
  const GrowthAlertsState({this.alerts = const <GrowthAlert>[], this.failure});

  final List<GrowthAlert> alerts;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[alerts, failure];
}

/// The Growth alerts on the dashboard (specs/019 T034), again whenever they change; hiding one for 7 days and its
/// undo.
class GrowthAlertsCubit extends Cubit<GrowthAlertsState> {
  GrowthAlertsCubit({required this.watch, required this.hideAlert})
    : super(const GrowthAlertsState());

  final WatchGrowthAlertsUsecase watch;
  final HideGrowthAlertUsecase hideAlert;
  StreamSubscription<Either<Failure, List<GrowthAlert>>>? _sub;

  void start() {
    _sub ??= watch().listen((Either<Failure, List<GrowthAlert>> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => GrowthAlertsState(failure: f),
            (List<GrowthAlert> a) => GrowthAlertsState(alerts: a),
          ),
        );
      }
    });
  }

  /// Hides [a] for 7 days (or shows it again); true when written.
  Future<bool> hide(GrowthAlert a, {bool hide = true}) async =>
      (await hideAlert(a, hide: hide)).isRight();

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
