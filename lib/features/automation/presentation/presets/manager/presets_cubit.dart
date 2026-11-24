import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/usecases/preset_usecases.dart';

class PresetsState extends Equatable {
  const PresetsState({this.presets = const <Preset>[], this.loaded = false, this.failure});

  final List<Preset> presets;
  final bool loaded;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[presets, loaded, failure];
}

/// Automation › Presets (specs/017 US7, Synapse team only): the library, read online, and applying a preset here.
class PresetsCubit extends Cubit<PresetsState> {
  PresetsCubit({
    required this.listUsecase,
    required this.previewUsecase,
    required this.applyUsecase,
  }) : super(const PresetsState());

  final ListFlowPresetsUsecase listUsecase;
  final PreviewFlowPresetUsecase previewUsecase;
  final ApplyFlowPresetUsecase applyUsecase;

  Future<void> load() async {
    emit(const PresetsState());
    final Either<Failure, List<Preset>> r = await listUsecase(params: const NoParams());
    if (!isClosed) {
      emit(
        r.fold(
          (Failure f) => PresetsState(loaded: true, failure: f),
          (List<Preset> p) => PresetsState(presets: p, loaded: true),
        ),
      );
    }
  }

  Future<Either<Failure, PresetPreview>> preview(Preset p) => previewUsecase(params: p.id);

  Future<Either<Failure, PresetApplied>> apply(Preset p) => applyUsecase(params: p.id);
}
