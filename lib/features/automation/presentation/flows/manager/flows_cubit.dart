import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/domain/rules/preset_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/preset_usecases.dart';

class FlowsState extends Equatable {
  const FlowsState({this.flows = const <FlowEntity>[], this.loaded = false, this.failure});

  final List<FlowEntity> flows;
  final bool loaded;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[flows, loaded, failure];
}

/// Automation › Flows (specs/017 ui-contract "Flows list"): the clinic's flows, care first, then the higher
/// priority, then by name; archived ones last.
class FlowsCubit extends Cubit<FlowsState> {
  FlowsCubit({
    required this.member,
    required this.watchFlowsUsecase,
    required this.saveFlowSettingsUsecase,
    required this.setFlowStateUsecase,
    required this.duplicateFlowUsecase,
    this.saveFlowAsPresetUsecase,
  }) : super(const FlowsState());

  /// Null where nothing is locked (tests and the gallery).
  final CurrentMember? member;
  final WatchFlowsUsecase watchFlowsUsecase;
  final SaveFlowSettingsUsecase saveFlowSettingsUsecase;
  final SetFlowStateUsecase setFlowStateUsecase;
  final DuplicateFlowUsecase duplicateFlowUsecase;

  /// **Save as preset** (Synapse team only, US7); null where presets are not set up.
  final SaveFlowAsPresetUsecase? saveFlowAsPresetUsecase;

  StreamSubscription<Either<Failure, List<FlowEntity>>>? _sub;

  bool get canManage => FlowRules.canManage(member);

  bool get canSavePreset => saveFlowAsPresetUsecase != null && PresetRules.canUse(member);

  void start() {
    _sub = watchFlowsUsecase(params: const NoParams())
        .listen((Either<Failure, List<FlowEntity>> r) {
          if (isClosed) {
            return;
          }
          r.fold(
            (Failure f) => emit(FlowsState(flows: state.flows, loaded: true, failure: f)),
            (List<FlowEntity> f) => emit(FlowsState(flows: sorted(f), loaded: true)),
          );
        });
  }

  /// Kind (care first), then priority (highest first), then name; archived flows at the end (decision 3).
  static List<FlowEntity> sorted(List<FlowEntity> all) =>
      List<FlowEntity>.of(all)..sort((FlowEntity a, FlowEntity b) {
        final int arch = (a.state == FlowState.archived ? 1 : 0).compareTo(
          b.state == FlowState.archived ? 1 : 0,
        );
        if (arch != 0) {
          return arch;
        }
        final int k = (a.kind == FlowKind.care ? 0 : 1).compareTo(b.kind == FlowKind.care ? 0 : 1);
        if (k != 0) {
          return k;
        }
        final int p = b.priority.compareTo(a.priority);
        return p != 0 ? p : a.nameIn('en').toLowerCase().compareTo(b.nameIn('en').toLowerCase());
      });

  Future<Either<Failure, String>> create(FlowSettingsParams p) =>
      saveFlowSettingsUsecase(params: p);

  Future<Failure?> setState(FlowEntity f, FlowState to) async => (await setFlowStateUsecase(
    params: FlowStateParams(flowId: f.id, state: to),
  )).fold((Failure x) => x, (_) => null);

  Future<Either<Failure, String>> duplicate(FlowEntity f, String copyWord) => duplicateFlowUsecase(
    params: DuplicateFlowParams(flowId: f.id, copyWord: copyWord),
  );

  Future<Either<Failure, int>> saveAsPreset(SavePresetParams p) async =>
      saveFlowAsPresetUsecase?.call(params: p) ?? const Left<Failure, int>(NotAllowedFailure());

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
