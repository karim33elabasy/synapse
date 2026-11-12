import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';

class ChooseSpecialtiesState extends Equatable {
  const ChooseSpecialtiesState({
    this.preset,
    this.selected = const <String>{},
    this.chosen = const <String, Set<String>>{},
    this.addedPresetKeys = const <String>{},
    this.busy = false,
    this.failure,
    this.addedCount,
  });

  final PresetCatalog? preset;

  /// Specialty keys ticked in step 1.
  final Set<String> selected;

  /// Specialty key → preset service keys ticked in step 2.
  final Map<String, Set<String>> chosen;

  /// Preset keys of services the clinic already has (shown greyed, never added twice).
  final Set<String> addedPresetKeys;
  final bool busy;
  final Failure? failure;

  /// Set after a successful add: how many services were added.
  final int? addedCount;

  int get chosenCount => chosen.values.fold<int>(0, (int n, Set<String> s) => n + s.length);

  ChooseSpecialtiesState copyWith({
    PresetCatalog? preset,
    Set<String>? selected,
    Map<String, Set<String>>? chosen,
    Set<String>? addedPresetKeys,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
    int? addedCount,
  }) {
    return ChooseSpecialtiesState(
      preset: preset ?? this.preset,
      selected: selected ?? this.selected,
      chosen: chosen ?? this.chosen,
      addedPresetKeys: addedPresetKeys ?? this.addedPresetKeys,
      busy: busy ?? this.busy,
      failure: clearFailure ? null : (failure ?? this.failure),
      addedCount: addedCount ?? this.addedCount,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    preset,
    selected,
    chosen,
    addedPresetKeys,
    busy,
    failure,
    addedCount,
  ];
}

/// Choosing specialties and their services from the preset (specs/003 US1).
class ChooseSpecialtiesCubit extends Cubit<ChooseSpecialtiesState> {
  ChooseSpecialtiesCubit({
    required this.loadPresetUsecase,
    required this.watchServicesUsecase,
    required this.applyPresetUsecase,
    required this.member,
  }) : super(const ChooseSpecialtiesState());

  final LoadPresetUsecase loadPresetUsecase;
  final WatchServicesUsecase watchServicesUsecase;
  final ApplyPresetUsecase applyPresetUsecase;
  final CurrentMember? member;

  StreamSubscription<Either<Failure, List<ServiceEntity>>>? _existing;

  Future<void> load() async {
    final Either<Failure, PresetCatalog> r = await loadPresetUsecase(params: const NoParams());
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(failure: f)),
      (PresetCatalog p) => _emitIfOpen(state.copyWith(preset: p, clearFailure: true)),
    );
    await _existing?.cancel();
    _existing = watchServicesUsecase(params: const WatchServicesParams(includeInactive: true))
        .listen((Either<Failure, List<ServiceEntity>> list) {
          list.fold((_) {}, (List<ServiceEntity> services) {
            _emitIfOpen(
              state.copyWith(
                addedPresetKeys: <String>{
                  for (final ServiceEntity s in services)
                    if (s.presetKey != null) s.presetKey!,
                },
              ),
            );
          });
        });
  }

  /// Ticking a specialty ticks its services that are not added yet; unticking clears them.
  void toggleSpecialty(String specialtyKey) {
    final PresetSpecialty? spec = _specialty(specialtyKey);
    if (spec == null) {
      return;
    }
    final Set<String> selected = Set<String>.of(state.selected);
    final Map<String, Set<String>> chosen = Map<String, Set<String>>.of(state.chosen);
    if (selected.remove(specialtyKey)) {
      chosen.remove(specialtyKey);
    } else {
      selected.add(specialtyKey);
      chosen[specialtyKey] = <String>{
        for (final PresetService s in spec.services)
          if (!state.addedPresetKeys.contains(s.key)) s.key,
      };
    }
    _emitIfOpen(state.copyWith(selected: selected, chosen: chosen, clearFailure: true));
  }

  void toggleService(String specialtyKey, String serviceKey) {
    if (state.addedPresetKeys.contains(serviceKey)) {
      return;
    }
    final Map<String, Set<String>> chosen = Map<String, Set<String>>.of(state.chosen);
    final Set<String> services = Set<String>.of(chosen[specialtyKey] ?? <String>{});
    if (!services.remove(serviceKey)) {
      services.add(serviceKey);
    }
    chosen[specialtyKey] = services;
    _emitIfOpen(state.copyWith(chosen: chosen));
  }

  Future<void> apply(String languageCode) async {
    final PresetCatalog? preset = state.preset;
    if (preset == null || state.busy) {
      return;
    }
    _emitIfOpen(state.copyWith(busy: true, clearFailure: true));
    final int count = state.chosenCount;
    final Either<Failure, Unit> r = await applyPresetUsecase(
      params: ApplyPresetParams(
        specialties: preset.specialties
            .where((PresetSpecialty s) => state.selected.contains(s.key))
            .toList(),
        chosenServiceKeys: state.chosen,
        languageCode: languageCode,
        member: member,
      ),
    );
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(busy: false, failure: f)),
      (_) => _emitIfOpen(state.copyWith(busy: false, addedCount: count)),
    );
  }

  PresetSpecialty? _specialty(String key) {
    for (final PresetSpecialty s in state.preset?.specialties ?? const <PresetSpecialty>[]) {
      if (s.key == key) {
        return s;
      }
    }
    return null;
  }

  void _emitIfOpen(ChooseSpecialtiesState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    await _existing?.cancel();
    return super.close();
  }
}
