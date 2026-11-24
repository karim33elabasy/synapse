import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/usecases/next_steps_usecases.dart';

class NextStepsState extends Equatable {
  const NextStepsState({
    this.days = NextStepsPeriod.initial,
    this.rows = const <NextStepRow>[],
    this.loaded = false,
    this.failure,
  });

  final int days;
  final List<NextStepRow> rows;
  final bool loaded;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[days, rows, loaded, failure];
}

/// Automation › Next steps (specs/017 US5, FR-037): the report for the chosen period, live from this PC's data.
class NextStepsCubit extends Cubit<NextStepsState> {
  NextStepsCubit({required this.canManage, required this.watchNextStepsUsecase})
    : super(const NextStepsState());

  /// **Link to a flow** opens the rule editor, which only `automation.manage` saves.
  final bool canManage;
  final WatchNextStepsUsecase watchNextStepsUsecase;

  StreamSubscription<Either<Failure, List<NextStepRow>>>? _sub;

  void start() => period(state.days);

  void period(int days) {
    unawaited(_sub?.cancel());
    emit(NextStepsState(days: days));
    _sub = watchNextStepsUsecase(params: days).listen((Either<Failure, List<NextStepRow>> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => NextStepsState(days: days, rows: state.rows, loaded: true, failure: f),
            (List<NextStepRow> x) => NextStepsState(days: days, rows: x, loaded: true),
          ),
        );
      }
    });
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
