import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';

class FlowNumbersState extends Equatable {
  const FlowNumbersState({this.numbers, this.days = 30, this.page = 0, this.failure});

  final FlowNumbers? numbers;
  final int days;
  final int page;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[numbers, days, page, failure];
}

/// The flow screen (specs/017 US1 T025): the period, the page of people inside, and "Stop for this person".
class FlowNumbersCubit extends Cubit<FlowNumbersState> {
  FlowNumbersCubit({
    required this.flowId,
    required this.member,
    required this.watchFlowNumbersUsecase,
    required this.stopFlowRunUsecase,
  }) : super(const FlowNumbersState());

  final String flowId;
  final CurrentMember? member;
  final WatchFlowNumbersUsecase watchFlowNumbersUsecase;
  final StopFlowRunUsecase stopFlowRunUsecase;

  StreamSubscription<Either<Failure, FlowNumbers>>? _sub;

  bool get canStop => FlowRules.canStop(member);

  void start() => _watch(state.days, state.page);

  void _watch(int days, int page) {
    unawaited(_sub?.cancel());
    _sub =
        watchFlowNumbersUsecase(
          params: FlowNumbersParams(flowId: flowId, days: days, page: page),
        ).listen((Either<Failure, FlowNumbers> r) {
          if (!isClosed) {
            r.fold(
              (Failure f) => emit(
                FlowNumbersState(numbers: state.numbers, days: days, page: page, failure: f),
              ),
              (FlowNumbers n) => emit(FlowNumbersState(numbers: n, days: days, page: page)),
            );
          }
        });
  }

  void period(int days) => _watch(days, 0);

  void page(int page) => _watch(state.days, page < 0 ? 0 : page);

  Future<Failure?> stop(String runId, String reason) async => (await stopFlowRunUsecase(
    params: StopRunParams(runId: runId, reason: reason),
  )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
