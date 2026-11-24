import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_check_input.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:uuid/uuid.dart';

class FlowEditorState extends Equatable {
  const FlowEditorState({
    this.data,
    this.graph = const FlowGraph(),
    this.dirty = false,
    this.selectedId,
    this.online = false,
    this.busy = false,
    this.failure,
    this.problems = const <FlowProblem>[],
    this.who,
  });

  final FlowEditorData? data;

  /// The steps as edited here (saved ones until something changes).
  final FlowGraph graph;
  final bool dirty;
  final String? selectedId;
  final bool online;

  /// Saving, activating or starting a test.
  final bool busy;

  /// The flow could not be read.
  final Failure? failure;
  final List<FlowProblem> problems;

  /// The coach's "who would enter" (`flow_preview`), fetched when online; null until then.
  final EntryPreview? who;

  bool get blocked => FlowChecks.blocks(problems);

  FlowEditorState copyWith({
    FlowEditorData? data,
    FlowGraph? graph,
    bool? dirty,
    String? Function()? selectedId,
    bool? online,
    bool? busy,
    Failure? Function()? failure,
    List<FlowProblem>? problems,
    EntryPreview? Function()? who,
  }) => FlowEditorState(
    data: data ?? this.data,
    graph: graph ?? this.graph,
    dirty: dirty ?? this.dirty,
    selectedId: selectedId == null ? this.selectedId : selectedId(),
    online: online ?? this.online,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
    problems: problems ?? this.problems,
    who: who == null ? this.who : who(),
  );

  @override
  List<Object?> get props => <Object?>[
    data,
    graph,
    dirty,
    selectedId,
    online,
    busy,
    failure,
    problems,
    who,
  ];
}

/// The flow editor (specs/017 US1): edits the steps here, saves them as the draft (offline), and the header's
/// actions (activate, pause, emergency stop, test on my number, move people to the new version).
class FlowEditorCubit extends Cubit<FlowEditorState> {
  FlowEditorCubit({required this.flowId, required this.member, required this.uc})
    : super(const FlowEditorState());

  final String flowId;
  final CurrentMember? member;
  final FlowEditorUsecases uc;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  static const Uuid _uuid = Uuid();

  bool get canManage => FlowRules.canManage(member);

  void start() {
    _subs
      ..add(
        uc.watch(params: flowId).listen((Either<Failure, FlowEditorData> r) {
          if (isClosed) {
            return;
          }
          r.fold((Failure f) => emit(state.copyWith(failure: () => f)), (FlowEditorData d) {
            final bool keep = state.dirty && state.data?.flow.editVersionId == d.flow.editVersionId;
            final FlowGraph g = keep ? state.graph : d.graph;
            emit(
              state.copyWith(
                data: d,
                graph: g,
                dirty: keep,
                failure: () => null,
                problems: _check(d, g),
              ),
            );
          });
        }),
      )
      ..add(
        uc.online(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool on) {
            if (!isClosed) {
              emit(state.copyWith(online: on));
              if (on && state.who == null) {
                unawaited(_preview());
              }
            }
          });
        }),
      );
  }

  /// Who would enter (online): inside now, entered by rules in 30 days, their WhatsApp states.
  Future<void> _preview() async {
    final MainUsecase<EntryPreview, String>? p = uc.preview;
    if (p == null) {
      return;
    }
    final Either<Failure, EntryPreview> r = await p(params: flowId);
    r.fold((_) {}, (EntryPreview w) {
      if (!isClosed) {
        emit(state.copyWith(who: () => w));
      }
    });
  }

  static List<FlowProblem> _check(FlowEditorData d, FlowGraph g) => g.isEmpty
      ? const <FlowProblem>[FlowProblem(FlowCheckCode.malformed)]
      : FlowChecks.check(FlowCheckInputs.of(d, g));

  void _edit(FlowGraph g, {String? Function()? select}) {
    final FlowEditorData? d = state.data;
    if (d == null || !canManage) {
      return;
    }
    emit(state.copyWith(graph: g, dirty: true, selectedId: select, problems: _check(d, g)));
  }

  void select(String? id) => emit(state.copyWith(selectedId: () => id));

  /// Adds a step of [kind] at [p]; returns the new step.
  StepDraft add(String kind, AddPosition p) {
    final String id = _uuid.v4();
    final StepDraft s = StepDraft(
      id: id,
      key: 's${id.replaceAll('-', '').substring(0, 10)}',
      kind: kind,
      fields: StepDraft.defaultsFor(kind),
    );
    _edit(state.graph.add(s, p), select: () => id);
    return s;
  }

  void replace(StepDraft s) => _edit(state.graph.replace(s));

  void remove(String id) => _edit(state.graph.remove(id), select: () => null);

  void moveUp(String id) => _edit(state.graph.moveUp(id));

  void moveDown(String id) => _edit(state.graph.moveDown(id));

  /// Drops the unsaved changes.
  void discard() {
    final FlowEditorData? d = state.data;
    if (d != null) {
      emit(state.copyWith(graph: d.graph, dirty: false, problems: _check(d, d.graph)));
    }
  }

  Future<T?> _run<T>(
    Future<Either<Failure, T>> Function() action,
    void Function(Failure f) onError,
  ) async {
    emit(state.copyWith(busy: true));
    final Either<Failure, T> r = await action();
    if (!isClosed) {
      emit(state.copyWith(busy: false));
    }
    return r.fold((Failure f) {
      onError(f);
      return null;
    }, (T v) => v);
  }

  /// Saves the steps as the draft; returns the failure, or null.
  Future<Failure?> save() async {
    if (!state.dirty) {
      return null;
    }
    Failure? err;
    final String? id = await _run(
      () => uc.saveSteps(
        params: SaveStepsParams(flowId: flowId, graph: state.graph),
      ),
      (Failure f) => err = f,
    );
    if (id != null && !isClosed) {
      emit(state.copyWith(dirty: false));
    }
    return err;
  }

  /// Saves what changed, checks the flow here (the server checks again), and sets it active.
  Future<Failure?> activate({int? priority}) async {
    if (state.blocked) {
      return const NotAllowedFailure();
    }
    final Failure? saved = await save();
    if (saved != null) {
      return saved;
    }
    return _state(FlowState.active, priority: priority);
  }

  Future<Failure?> pause() => _state(FlowState.paused);

  Future<Failure?> _state(FlowState to, {int? priority}) async {
    Failure? err;
    await _run(
      () => uc.setState(
        params: FlowStateParams(flowId: flowId, state: to, priority: priority),
      ),
      (Failure f) => err = f,
    );
    return err;
  }

  Future<Failure?> emergencyStop(String reason) async {
    Failure? err;
    await _run(
      () => uc.emergencyStop(
        params: EmergencyStopParams(
          flowId: flowId,
          reason: reason,
          inside: state.data?.flow.insideNow ?? 0,
        ),
      ),
      (Failure f) => err = f,
    );
    return err;
  }

  Future<Either<Failure, String>> saveSettings(FlowSettingsParams p) => uc.saveSettings(params: p);

  /// Saves first, then tests the draft (or live) version on the clinic's test number; returns the run's id.
  Future<Either<Failure, String>> test(String contactId) async {
    final Failure? saved = await save();
    if (saved != null) {
      return Left<Failure, String>(saved);
    }
    final String? version = state.data?.flow.editVersionId;
    if (version == null) {
      return const Left<Failure, String>(NotFoundFailure());
    }
    emit(state.copyWith(busy: true));
    final Either<Failure, String> r = await uc.test(
      params: TestFlowParams(flowId: flowId, versionId: version, contactId: contactId),
    );
    if (!isClosed) {
      emit(state.copyWith(busy: false));
    }
    return r;
  }

  Future<Either<Failure, int>> migrate(MigrateRunsParams p) => uc.migrate(params: p);

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
