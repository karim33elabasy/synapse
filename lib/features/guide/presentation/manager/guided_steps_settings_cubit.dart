import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';

/// The number fields of Settings › Guided steps, with their ranges (specs/013 R10).
enum GuideNumber {
  longWait(5, 240),
  closeWarn(0, 180),
  offlineWarn(1, 48),
  doctorLate(5, 120);

  const GuideNumber(this.min, this.max);

  final int min;
  final int max;
}

class GuidedStepsSettingsState extends Equatable {
  const GuidedStepsSettingsState({
    this.defs,
    this.settings,
    this.draft,
    this.loadFailure,
    this.failure,
    this.invalid = const <GuideNumber>{},
    this.busy = false,
    this.saved = 0,
  });

  final FlowDefs? defs;

  /// What the clinic has now (synced).
  final GuideSettings? settings;

  /// What the page holds, with the owner's changes not saved yet.
  final GuideSettings? draft;
  final Failure? loadFailure;
  final Failure? failure;

  /// Number fields outside their range at the last save.
  final Set<GuideNumber> invalid;
  final bool busy;
  final int saved;

  bool get ready => defs != null && draft != null;

  GuidedStepsSettingsState copyWith({
    FlowDefs? defs,
    GuideSettings? settings,
    GuideSettings? draft,
    Failure? Function()? loadFailure,
    Failure? Function()? failure,
    Set<GuideNumber>? invalid,
    bool? busy,
    int? saved,
  }) => GuidedStepsSettingsState(
    defs: defs ?? this.defs,
    settings: settings ?? this.settings,
    draft: draft ?? this.draft,
    loadFailure: loadFailure != null ? loadFailure() : this.loadFailure,
    failure: failure != null ? failure() : this.failure,
    invalid: invalid ?? this.invalid,
    busy: busy ?? this.busy,
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[
    defs,
    settings,
    draft,
    loadFailure,
    failure,
    invalid,
    busy,
    saved,
  ];
}

/// Settings › Guided steps (specs/013 US6): one draft of the clinic's `guide` rules, saved online.
class GuidedStepsSettingsCubit extends Cubit<GuidedStepsSettingsState> {
  GuidedStepsSettingsCubit({
    required this.member,
    required this.loadFlowsUsecase,
    required this.watchGuideSettingsUsecase,
    required this.saveClinicRulesUsecase,
  }) : super(const GuidedStepsSettingsState());

  final CurrentMember? member;
  final LoadFlowsUsecase loadFlowsUsecase;
  final WatchGuideSettingsUsecase watchGuideSettingsUsecase;
  final SaveClinicRulesUsecase saveClinicRulesUsecase;

  StreamSubscription<dynamic>? _sub;

  Future<void> start() async {
    emit(state.copyWith(loadFailure: () => null));
    final Either<Failure, FlowDefs> flows = await loadFlowsUsecase(params: const NoParams());
    if (isClosed) {
      return;
    }
    flows.fold(
      (Failure f) => emit(state.copyWith(loadFailure: () => f)),
      (FlowDefs d) => emit(state.copyWith(defs: d)),
    );
    await _sub?.cancel();
    _sub = watchGuideSettingsUsecase(params: const NoParams())
        .listen((Either<Failure, GuideSettings> r) {
          if (isClosed) {
            return;
          }
          r.fold((Failure f) => emit(state.copyWith(loadFailure: () => f)), (GuideSettings g) {
            // A change from another PC replaces the draft only while nothing was edited here.
            final bool untouched = state.draft == null || state.draft == state.settings;
            emit(state.copyWith(settings: g, draft: untouched ? g : null));
          });
        });
  }

  void setFlow(FlowDef flow, bool on) {
    final GuideSettings? d = state.draft;
    if (d == null || !flow.canTurnOff) {
      return;
    }
    final Set<String> off = <String>{...d.offFlows};
    on ? off.remove(flow.key) : off.add(flow.key);
    emit(state.copyWith(draft: d.copyWith(offFlows: off)));
  }

  void setStep(FlowDef flow, StepDef step, bool on) {
    final GuideSettings? d = state.draft;
    if (d == null || step.required) {
      return;
    }
    final Set<String> off = <String>{...d.offSteps};
    final String key = '${flow.key}.${step.key}';
    on ? off.remove(key) : off.add(key);
    emit(state.copyWith(draft: d.copyWith(offSteps: off)));
  }

  /// Reads a number field: null for an empty optional field, or when [raw] is out of range.
  static int? parse(String raw, GuideNumber n) {
    final int? v = int.tryParse(raw.trim());
    return v == null || v < n.min || v > n.max ? null : v;
  }

  /// Checks the number fields, then saves the draft on the server (needs the internet).
  Future<void> save({required Map<GuideNumber, String> numbers, required int? closeAt}) async {
    final GuideSettings? d = state.draft;
    if (d == null) {
      return;
    }
    final Set<GuideNumber> invalid = <GuideNumber>{};
    int? read(GuideNumber n, {bool optional = false}) {
      final String raw = (numbers[n] ?? '').trim();
      if (raw.isEmpty && optional) {
        return null;
      }
      final int? v = parse(raw, n);
      if (v == null) {
        invalid.add(n);
      }
      return v;
    }

    final int? longWait = read(GuideNumber.longWait, optional: true);
    final int? closeWarn = read(GuideNumber.closeWarn);
    final int? offline = read(GuideNumber.offlineWarn);
    final int? late = read(GuideNumber.doctorLate);
    if (invalid.isNotEmpty) {
      emit(state.copyWith(invalid: invalid, failure: () => null));
      return;
    }
    final Set<String> required = state.defs?.requiredSteps ?? const <String>{};
    final GuideSettings next = GuideSettings(
      offFlows: d.offFlows,
      offSteps: d.offSteps.where((String s) => !required.contains(s)).toSet(),
      longWaitMin: longWait,
      closeWarnMin: closeWarn!,
      closeAt: closeAt,
      offlineWarnH: offline!,
      doctorLateMin: late!,
    );
    emit(
      state.copyWith(draft: next, invalid: const <GuideNumber>{}, busy: true, failure: () => null),
    );
    final Either<Failure, Unit> r = await saveClinicRulesUsecase(
      params: SaveClinicRulesParams(
        patch: <String, dynamic>{'guide': next.toJson()},
        member: member,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
      // The draft now matches what was saved, so the synced copy replaces it when it arrives.
      (_) => emit(state.copyWith(busy: false, settings: next, saved: state.saved + 1)),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
