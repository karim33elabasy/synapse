import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';
import 'package:synapse/features/catalog/domain/params/catalog_setup_params.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/rules/preset_merge.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_setup_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';

class SpecialtySetupState extends Equatable {
  const SpecialtySetupState({
    this.preset,
    this.existing,
    this.busy,
    this.failure,
    this.change,
    this.changeSeq = 0,
    this.lastTicked,
  });

  final PresetCatalog? preset;
  final PresetExisting? existing;

  /// The specialty key or department id being written (its tile waits).
  final String? busy;
  final Failure? failure;

  /// What the last tick or untick did; [changeSeq] grows with each one, so the message shows once.
  final SpecialtyChange? change;
  final int changeSeq;

  /// The preset key of the last ticked specialty, or the id of the last typed one: its review
  /// group opens.
  final String? lastTicked;

  bool isLastTicked(ExistingDepartment d) =>
      lastTicked != null && (d.id == lastTicked || d.presetKey == lastTicked);

  bool get loaded => preset != null && existing != null;

  /// The department of a preset specialty, or null.
  ExistingDepartment? departmentOf(PresetSpecialty s) =>
      existing == null ? null : PresetMerge.departmentFor(s, existing!.departments);

  List<ExistingItem> itemsOf(String departmentId, PresetItemKind kind) => <ExistingItem>[
    for (final ExistingItem i in existing?.items ?? const <ExistingItem>[])
      if (i.departmentId == departmentId && i.kind == kind) i,
  ];

  /// A department counts as ticked while it works and has a working item (or none at all).
  bool isTicked(ExistingDepartment d) {
    if (!d.isActive) {
      return false;
    }
    final Iterable<ExistingItem> mine = (existing?.items ?? const <ExistingItem>[]).where(
      (ExistingItem i) => i.departmentId == d.id,
    );
    return mine.isEmpty || mine.any((ExistingItem i) => i.isActive);
  }

  /// The ticked departments, in the clinic's order: these are reviewed under the tiles.
  List<ExistingDepartment> get ticked => <ExistingDepartment>[
    for (final ExistingDepartment d in existing?.departments ?? const <ExistingDepartment>[])
      if (isTicked(d)) d,
  ];

  /// Departments the clinic named itself (no preset specialty maps to them), on or off.
  List<ExistingDepartment> get ownDepartments {
    final Set<String> mapped = <String>{
      for (final PresetSpecialty s in preset?.specialties ?? const <PresetSpecialty>[])
        if (!s.typedName) ?departmentOf(s)?.id,
    };
    return <ExistingDepartment>[
      for (final ExistingDepartment d in existing?.departments ?? const <ExistingDepartment>[])
        if (!mapped.contains(d.id)) d,
    ];
  }

  SpecialtySetupState copyWith({
    PresetCatalog? preset,
    PresetExisting? existing,
    String? busy,
    bool clearBusy = false,
    Failure? failure,
    bool clearFailure = false,
    SpecialtyChange? change,
    String? lastTicked,
  }) => SpecialtySetupState(
    preset: preset ?? this.preset,
    existing: existing ?? this.existing,
    busy: clearBusy ? null : (busy ?? this.busy),
    failure: clearFailure ? null : (failure ?? this.failure),
    change: change ?? this.change,
    changeSeq: change == null ? changeSeq : changeSeq + 1,
    lastTicked: lastTicked ?? this.lastTicked,
  );

  @override
  List<Object?> get props => <Object?>[
    preset,
    existing,
    busy,
    failure,
    change,
    changeSeq,
    lastTicked,
  ];
}

/// "Which specialties does your clinic have?" (specs/012 T037): ticking writes at once (offline),
/// unticking turns off and keeps what was used, and the review edits the items in place.
class SpecialtySetupCubit extends Cubit<SpecialtySetupState> {
  SpecialtySetupCubit({
    required this.loadPresetUsecase,
    required this.watchSetupUsecase,
    required this.tickUsecase,
    required this.untickUsecase,
    required this.turnOnUsecase,
    required this.renameUsecase,
    required this.setActiveUsecase,
    required this.addDiagnosisUsecase,
    required this.saveDepartmentUsecase,
    required this.member,
  }) : super(const SpecialtySetupState());

  final LoadPresetUsecase loadPresetUsecase;
  final WatchCatalogSetupUsecase watchSetupUsecase;
  final TickSpecialtyUsecase tickUsecase;
  final UntickSpecialtyUsecase untickUsecase;
  final TurnOnDepartmentUsecase turnOnUsecase;
  final RenameCatalogItemUsecase renameUsecase;
  final SetCatalogItemActiveUsecase setActiveUsecase;
  final AddDiagnosisUsecase addDiagnosisUsecase;
  final SaveDepartmentUsecase saveDepartmentUsecase;
  final CurrentMember? member;

  StreamSubscription<Either<Failure, PresetExisting>>? _sub;

  Future<void> load() async {
    final Either<Failure, PresetCatalog> r = await loadPresetUsecase(params: const NoParams());
    r.fold(
      (Failure f) => _emit(state.copyWith(failure: f)),
      (PresetCatalog p) => _emit(state.copyWith(preset: p, clearFailure: true)),
    );
    await _sub?.cancel();
    _sub = watchSetupUsecase(params: const NoParams()).listen((Either<Failure, PresetExisting> e) {
      e.fold(
        (Failure f) => _emit(state.copyWith(failure: f)),
        (PresetExisting x) => _emit(state.copyWith(existing: x)),
      );
    });
  }

  Future<void> tick(String specialtyKey) async {
    final PresetCatalog? preset = state.preset;
    if (preset == null || state.busy != null) {
      return;
    }
    _emit(state.copyWith(busy: specialtyKey, clearFailure: true));
    final Either<Failure, SpecialtyChange> r = await tickUsecase(
      params: TickSpecialtyParams(preset: preset, specialtyKey: specialtyKey, member: member),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(clearBusy: true, failure: f)),
      (SpecialtyChange c) =>
          _emit(state.copyWith(clearBusy: true, change: c, lastTicked: specialtyKey)),
    );
  }

  Future<void> untick(String departmentId) async {
    final PresetCatalog? preset = state.preset;
    if (preset == null || state.busy != null) {
      return;
    }
    _emit(state.copyWith(busy: departmentId, clearFailure: true));
    final Either<Failure, SpecialtyChange> r = await untickUsecase(
      params: UntickSpecialtyParams(preset: preset, departmentId: departmentId, member: member),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(clearBusy: true, failure: f)),
      (SpecialtyChange c) => _emit(state.copyWith(clearBusy: true, change: c)),
    );
  }

  /// Ticks again a department the clinic named itself.
  Future<void> turnOn(String departmentId) async {
    if (state.busy != null) {
      return;
    }
    _emit(state.copyWith(busy: departmentId, clearFailure: true));
    final Either<Failure, SpecialtyChange> r = await turnOnUsecase(
      params: (id: departmentId, member: member),
    );
    r.fold(
      (Failure f) => _emit(state.copyWith(clearBusy: true, failure: f)),
      (SpecialtyChange c) =>
          _emit(state.copyWith(clearBusy: true, change: c, lastTicked: departmentId)),
    );
  }

  /// "Other": a specialty with the typed name. Returns the failure, or null when saved.
  Future<Failure?> addOther(String name, String languageCode, int colorIndex) async {
    final Either<Failure, String> r = await saveDepartmentUsecase(
      params: SaveDepartmentParams(
        name: name.trim(),
        nameI18n: <String, String>{languageCode: name.trim()},
        colorIndex: colorIndex,
        member: member,
      ),
    );
    return r.fold((Failure f) => f, (String id) {
      _emit(state.copyWith(lastTicked: id));
      return null;
    });
  }

  Future<Failure?> setItemActive(ExistingItem item, bool active) => _result(
    setActiveUsecase(
      params: SetActiveParams(id: item.id, active: active, member: member),
    ),
  );

  Future<Failure?> rename(ExistingItem item, String languageCode, String name) => _result(
    renameUsecase(
      params: RenameItemParams(
        id: item.id,
        kind: item.kind,
        languageCode: languageCode,
        name: name,
        member: member,
      ),
    ),
  );

  Future<Failure?> addDiagnosis(String departmentId, String languageCode, String name) => _result(
    addDiagnosisUsecase(
      params: AddDiagnosisParams(
        departmentId: departmentId,
        languageCode: languageCode,
        name: name,
        member: member,
      ),
    ),
  );

  Future<Failure?> _result<T>(Future<Either<Failure, T>> call) async =>
      (await call).fold((Failure f) => f, (_) => null);

  void _emit(SpecialtySetupState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
