import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';
import 'package:synapse/features/automation/domain/repo/presets_repo.dart';
import 'package:synapse/features/automation/domain/rules/preset_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';

Left<Failure, T> _notAllowed<T>() => Left<Failure, T>(const NotAllowedFailure());

/// The library (Synapse team only, online).
class ListFlowPresetsUsecase extends MainUsecase<List<Preset>, NoParams> {
  const ListFlowPresetsUsecase({required this.repo, required this.member});

  final PresetsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, List<Preset>>> call({required NoParams params}) async =>
      PresetRules.canUse(member()) ? repo.list() : _notAllowed();
}

/// "What will be created" in this clinic.
class PreviewFlowPresetUsecase extends MainUsecase<PresetPreview, String> {
  const PreviewFlowPresetUsecase({required this.repo, required this.member});

  final PresetsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, PresetPreview>> call({required String params}) async =>
      PresetRules.canUse(member()) ? repo.preview(presetId: params) : _notAllowed();
}

/// **Apply to this clinic**: new flows paused, rules and messages as drafts, tags reused by key.
class ApplyFlowPresetUsecase extends MainUsecase<PresetApplied, String> {
  const ApplyFlowPresetUsecase({required this.repo, required this.member});

  final PresetsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, PresetApplied>> call({required String params}) async =>
      PresetRules.canUse(member()) ? repo.apply(presetId: params) : _notAllowed();
}

/// **Save as preset** on a flow's row.
class SaveFlowAsPresetUsecase extends MainUsecase<int, SavePresetParams> {
  const SaveFlowAsPresetUsecase({required this.repo, required this.member});

  final PresetsRepo repo;
  final MemberOf member;

  @override
  Future<Either<Failure, int>> call({required SavePresetParams params}) async {
    if (!PresetRules.canUse(member())) {
      return _notAllowed();
    }
    if (!PresetRules.validKey(params.key)) {
      return const Left<Failure, int>(
        ValidationFailure(field: 'key', messageKey: AutomationStrings.presetsKeyBad),
      );
    }
    return repo.saveFromFlow(params: params);
  }
}
