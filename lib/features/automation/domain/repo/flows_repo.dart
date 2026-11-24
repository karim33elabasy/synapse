import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';

/// The clinic's flows (specs/017 US1). Editing, activating, pausing and the emergency stop work offline (merge_row;
/// the server checks an activation when it arrives). Testing on a number, entering a person by hand, stopping a
/// person and moving people between versions need the internet.
abstract class FlowsRepo {
  Stream<Either<Failure, List<FlowEntity>>> watchFlows();

  /// How many flows need attention (the rail's badge).
  Stream<Either<Failure, int>> watchProblemCount();

  Stream<Either<Failure, FlowEditorData>> watchEditor({required String flowId});

  /// Whether this PC reaches the server now.
  Stream<Either<Failure, bool>> watchOnline();

  /// Writes the settings; a new flow returns its id.
  Future<Either<Failure, String>> saveSettings({required FlowSettingsParams params});

  /// Writes the steps as the flow's draft; returns the version's id.
  Future<Either<Failure, String>> saveSteps({required SaveStepsParams params});

  Future<Either<Failure, Unit>> setState({required FlowStateParams params});

  Future<Either<Failure, Unit>> emergencyStop({required EmergencyStopParams params});

  /// A copy of a flow as a new draft (its edited version's steps); returns the new flow's id.
  Future<Either<Failure, String>> duplicate({required DuplicateFlowParams params});

  Stream<Either<Failure, FlowNumbers>> watchNumbers({required FlowNumbersParams params});

  Stream<Either<Failure, PersonFlows>> watchPersonFlows({required String contactId});

  /// One run with its log and messages (the test run sheet).
  Stream<Either<Failure, FlowRunEntity?>> watchRun({required String runId});

  Future<Either<Failure, List<EditorOption>>> searchPeople({required String query});

  Future<Either<Failure, List<EditorOption>>> activeFlows();

  /// Online: starts a test run on the clinic's test numbers; returns the run's id.
  Future<Either<Failure, String>> testFlow({required TestFlowParams params});

  Future<Either<Failure, Unit>> stopTest({required String runId});

  /// Online: enters a person by hand; returns `entered`, or the reason it was skipped (`already_inside`…).
  Future<Either<Failure, String>> enterFlow({required EnterFlowParams params});

  Future<Either<Failure, Unit>> stopRun({required StopRunParams params});

  /// Online: moves the waiting people of an older version; returns how many moved.
  Future<Either<Failure, int>> migrateRuns({required MigrateRunsParams params});

  /// Online: enters a selection of people by hand (`engine_enter_many`).
  Future<Either<Failure, EnterManyResult>> enterMany({required EnterFlowManyParams params});

  /// Online: the coach's "who would enter" (`flow_preview`): inside now, entered by rules in 30 days, their WhatsApp.
  Future<Either<Failure, EntryPreview>> preview({required String flowId});

  /// The bell notes of rules and flow steps for [memberId] (or their role) since [since], newest first.
  Stream<Either<Failure, List<EngineNote>>> watchNotes({
    required String memberId,
    required DateTime since,
  });
}
