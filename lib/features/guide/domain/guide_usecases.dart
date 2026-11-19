import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_repo.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/help_state.dart';

class LoadFlowsUsecase extends MainUsecase<FlowDefs, NoParams> {
  const LoadFlowsUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Future<Either<Failure, FlowDefs>> call({required NoParams params}) => repo.loadFlows();
}

class WatchGuideMarksUsecase extends StreamUsecase<Map<String, GuideMark>, NoParams> {
  const WatchGuideMarksUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Stream<Either<Failure, Map<String, GuideMark>>> call({required NoParams params}) =>
      repo.watchMarks();
}

/// Ticks, skips or un-ticks a step. A required step is never skipped (the server refuses it too).
class MarkStepUsecase extends MainUsecase<Unit, MarkStepParams> {
  const MarkStepUsecase({required this.repo, required this.requiredSteps});

  final GuideRepo repo;

  /// `flow.step` keys that cannot be skipped.
  final Set<String> Function() requiredSteps;

  @override
  Future<Either<Failure, Unit>> call({required MarkStepParams params}) {
    if (params.skipped && requiredSteps().contains('${params.flow}.${params.step}')) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(ValidationFailure(field: 'step', messageKey: 'guide.panel.skip')),
      );
    }
    return repo.mark(params);
  }
}

class WatchGuideSettingsUsecase extends StreamUsecase<GuideSettings, NoParams> {
  const WatchGuideSettingsUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Stream<Either<Failure, GuideSettings>> call({required NoParams params}) => repo.watchSettings();
}

class WatchOthersPermissionsUsecase extends StreamUsecase<Set<String>, NoParams> {
  const WatchOthersPermissionsUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Stream<Either<Failure, Set<String>>> call({required NoParams params}) =>
      repo.watchOthersPermissions();
}

class WatchHelpUsecase extends StreamUsecase<HelpState, NoParams> {
  const WatchHelpUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Stream<Either<Failure, HelpState>> call({required NoParams params}) => repo.watchHelp();
}

/// Sets Help on, off, or back to automatic (null).
class SetHelpUsecase extends MainUsecase<Unit, String?> {
  const SetHelpUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String? params}) {
    if (params != null && params != 'on' && params != 'off') {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(ValidationFailure(field: 'help', messageKey: 'guide.help.title')),
      );
    }
    return repo.setHelp(params);
  }
}

class NoteHelpDayUsecase extends MainUsecase<Unit, NoParams> {
  const NoteHelpDayUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) => repo.noteHelpDay();
}

class HelpNoteShownUsecase extends MainUsecase<Unit, NoParams> {
  const HelpNoteShownUsecase({required this.repo});

  final GuideRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) => repo.helpNoteShown();
}
