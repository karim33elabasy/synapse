import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/domain/entities/ads_manager.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';

class AdsManagerState extends Equatable {
  const AdsManagerState({
    this.overview,
    this.overviewFailure,
    this.choices,
    this.choicesLoading = false,
    this.choicesFailure,
    this.picked = const <String>{},
    this.structure,
    this.structureLoading = false,
    this.structureFailure,
    this.busy = false,
  });

  /// Null until the first answer (the screen then shows what it holds offline and a "needs the internet" line).
  final AdsOverview? overview;
  final Failure? overviewFailure;

  /// The accounts the owner can choose from; null until asked.
  final AdAccountChoices? choices;
  final bool choicesLoading;
  final Failure? choicesFailure;

  /// The ticked accounts (Meta ids).
  final Set<String> picked;
  final AdStructure? structure;
  final bool structureLoading;
  final Failure? structureFailure;

  /// A save or a change is on its way.
  final bool busy;

  AdsManagerState copyWith({
    AdsOverview? Function()? overview,
    Failure? Function()? overviewFailure,
    AdAccountChoices? Function()? choices,
    bool? choicesLoading,
    Failure? Function()? choicesFailure,
    Set<String>? picked,
    AdStructure? Function()? structure,
    bool? structureLoading,
    Failure? Function()? structureFailure,
    bool? busy,
  }) => AdsManagerState(
    overview: overview == null ? this.overview : overview(),
    overviewFailure: overviewFailure == null ? this.overviewFailure : overviewFailure(),
    choices: choices == null ? this.choices : choices(),
    choicesLoading: choicesLoading ?? this.choicesLoading,
    choicesFailure: choicesFailure == null ? this.choicesFailure : choicesFailure(),
    picked: picked ?? this.picked,
    structure: structure == null ? this.structure : structure(),
    structureLoading: structureLoading ?? this.structureLoading,
    structureFailure: structureFailure == null ? this.structureFailure : structureFailure(),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => <Object?>[
    overview,
    overviewFailure,
    choices,
    choicesLoading,
    choicesFailure,
    picked,
    structure,
    structureLoading,
    structureFailure,
    busy,
  ];
}

/// The owner's online ad actions (specs/029): choosing the ad accounts, and pausing, resuming or re-budgeting a
/// campaign or ad set. Every method answers the failure (null when done) so the screen can say it in words.
class AdsManagerCubit extends Cubit<AdsManagerState> {
  AdsManagerCubit({required this.repo}) : super(const AdsManagerState());

  final AdsManagerRepo repo;

  void _emit(AdsManagerState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> loadOverview() async {
    final Either<Failure, AdsOverview> r = await repo.overview();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(overviewFailure: () => f),
        (AdsOverview o) => state.copyWith(overview: () => o, overviewFailure: () => null),
      ),
    );
  }

  /// Asks Meta which ad accounts the clinic's sign-in can use; the connected ones start ticked.
  Future<void> loadChoices() async {
    if (state.choicesLoading) {
      return;
    }
    _emit(state.copyWith(choicesLoading: true, choicesFailure: () => null));
    final Either<Failure, AdAccountChoices> r = await repo.accounts();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(choicesLoading: false, choicesFailure: () => f),
        (AdAccountChoices c) => state.copyWith(
          choicesLoading: false,
          choices: () => c,
          picked: <String>{
            for (final AvailableAdAccount a in c.accounts)
              if (a.connected) a.metaAccountId,
          },
        ),
      ),
    );
  }

  void closeChoices() => _emit(
    state.copyWith(choices: () => null, choicesFailure: () => null, picked: const <String>{}),
  );

  void togglePick(String metaAccountId) {
    final Set<String> next = <String>{...state.picked};
    if (!next.remove(metaAccountId)) {
      next.add(metaAccountId);
    }
    _emit(state.copyWith(picked: next));
  }

  /// Saves the ticked accounts as the clinic's connected accounts.
  Future<Failure?> savePicked() async {
    if (state.busy || state.picked.isEmpty) {
      return null;
    }
    _emit(state.copyWith(busy: true));
    final Either<Failure, Unit> r = await repo.connect(state.picked.toList()..sort());
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => f, (_) {
      closeChoices();
      unawaited(loadOverview());
      return null;
    });
  }

  Future<Failure?> disconnect(String metaAccountId) async {
    _emit(state.copyWith(busy: true));
    final Either<Failure, Unit> r = await repo.disconnect(metaAccountId);
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => f, (_) => null);
  }

  Future<void> loadStructure() async {
    if (state.structureLoading) {
      return;
    }
    _emit(state.copyWith(structureLoading: true, structureFailure: () => null));
    final Either<Failure, AdStructure> r = await repo.structure();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(structureLoading: false, structureFailure: () => f),
        (AdStructure s) => state.copyWith(structureLoading: false, structure: () => s),
      ),
    );
  }

  void _patch(AdNode node) {
    final AdStructure? s = state.structure;
    if (s == null) {
      return;
    }
    _emit(
      state.copyWith(
        structure: () => AdStructure(
          sample: s.sample,
          canManage: s.canManage,
          nodes: <AdNode>[
            for (final AdNode n in s.nodes)
              if (n.level == node.level && n.metaId == node.metaId) node else n,
          ],
        ),
      ),
    );
  }

  /// Pauses or resumes [node]. Answers (failure, whether it was only a sample).
  Future<(Failure?, bool)> setStatus(AdNode node, {required bool on}) async {
    _emit(state.copyWith(busy: true));
    final Either<Failure, AdChangeResult> r = await repo.setStatus(
      level: node.level,
      metaId: node.metaId,
      on: on,
    );
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => (f, false), (AdChangeResult c) {
      final String s = on ? 'ACTIVE' : 'PAUSED';
      _patch(node.copyWith(status: s, effectiveStatus: s));
      unawaited(loadOverview());
      return (null, c.sample);
    });
  }

  Future<(Failure?, bool)> setDailyBudget(AdNode node, int minor) async {
    _emit(state.copyWith(busy: true));
    final Either<Failure, AdChangeResult> r = await repo.setDailyBudget(
      level: node.level,
      metaId: node.metaId,
      dailyBudgetMinor: minor,
    );
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => (f, false), (AdChangeResult c) {
      _patch(node.copyWith(dailyBudgetMinor: minor));
      unawaited(loadOverview());
      return (null, c.sample);
    });
  }

  Future<Failure?> syncNow() async {
    _emit(state.copyWith(busy: true));
    final Either<Failure, Unit> r = await repo.syncNow();
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => f, (_) => null);
  }

  /// Answers (failure, people added).
  Future<(Failure?, int)> syncLeads() async {
    _emit(state.copyWith(busy: true));
    final Either<Failure, int> r = await repo.syncLeads();
    _emit(state.copyWith(busy: false));
    unawaited(loadOverview());
    return r.fold((Failure f) => (f, 0), (int n) => (null, n));
  }
}
