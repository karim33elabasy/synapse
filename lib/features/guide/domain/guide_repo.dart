import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/help_state.dart';

/// What a step's tick needs: the step and the record it belongs to.
class MarkStepParams {
  const MarkStepParams({
    required this.flow,
    required this.step,
    required this.subjectKind,
    required this.subjectId,
    this.skipped = false,
    this.undo = false,
  });

  final String flow;
  final String step;
  final String subjectKind;
  final String subjectId;
  final bool skipped;

  /// Removes the tick instead.
  final bool undo;
}

abstract class GuideRepo {
  /// The flows the app ships (`assets/guide/flows.json`), read once.
  Future<Either<Failure, FlowDefs>> loadFlows();

  Stream<Either<Failure, Map<String, GuideMark>>> watchMarks();

  Future<Either<Failure, Unit>> mark(MarkStepParams params);

  Stream<Either<Failure, GuideSettings>> watchSettings();

  Stream<Either<Failure, Set<String>>> watchOthersPermissions();

  Stream<Either<Failure, HelpState>> watchHelp();

  /// Sets the member's Help switch (null = automatic). Works offline: sent when back online.
  Future<Either<Failure, Unit>> setHelp(String? mode);

  /// Counts today as a sign-in day (once per day), and sends a Help change made offline.
  Future<Either<Failure, Unit>> noteHelpDay();

  Future<Either<Failure, Unit>> helpNoteShown();
}
