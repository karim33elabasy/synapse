import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';

class PatientFlowsState extends Equatable {
  const PatientFlowsState({
    this.flows = const PersonFlows(),
    this.loaded = false,
    this.online = false,
  });

  final PersonFlows flows;
  final bool loaded;
  final bool online;

  @override
  List<Object?> get props => <Object?>[flows, loaded, online];
}

/// The profile's "Flows" (specs/017 T026): the person's live runs, those ended in 90 days, entering by hand and
/// stopping (online). [canView] false shows only "In N flows" (`contacts.live_flows`).
class PatientFlowsCubit extends Cubit<PatientFlowsState> {
  PatientFlowsCubit({
    required this.contactId,
    required this.canView,
    required this.canEnter,
    required this.canStop,
    required this.watchPersonFlowsUsecase,
    required this.watchOnlineUsecase,
    required this.activeFlowsUsecase,
    required this.enterFlowUsecase,
    required this.stopFlowRunUsecase,
  }) : super(const PatientFlowsState());

  final String contactId;
  final bool canView;
  final bool canEnter;
  final bool canStop;
  final WatchPersonFlowsUsecase watchPersonFlowsUsecase;
  final WatchOnlineUsecase watchOnlineUsecase;
  final ActiveFlowsUsecase activeFlowsUsecase;
  final EnterFlowUsecase enterFlowUsecase;
  final StopFlowRunUsecase stopFlowRunUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _subs
      ..add(
        watchPersonFlowsUsecase(params: contactId).listen((Either<Failure, PersonFlows> r) {
          if (!isClosed) {
            r.fold(
              (_) =>
                  emit(PatientFlowsState(flows: state.flows, loaded: true, online: state.online)),
              (PersonFlows f) =>
                  emit(PatientFlowsState(flows: f, loaded: true, online: state.online)),
            );
          }
        }),
      )
      ..add(
        watchOnlineUsecase(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool on) {
            if (!isClosed) {
              emit(PatientFlowsState(flows: state.flows, loaded: state.loaded, online: on));
            }
          });
        }),
      );
  }

  Future<List<EditorOption>> activeFlows() async =>
      (await activeFlowsUsecase(params: const NoParams())).getOrElse(() => const <EditorOption>[]);

  /// Returns `entered`, `waiting` or the reason it was skipped; or the failure.
  Future<Either<Failure, String>> enter(String flowId) => enterFlowUsecase(
    params: EnterFlowParams(flowId: flowId, contactId: contactId),
  );

  Future<Failure?> stop(String runId, String reason) async => (await stopFlowRunUsecase(
    params: StopRunParams(runId: runId, reason: reason),
  )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
