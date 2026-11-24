import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/automation/data/flows_remote.dart';
import 'package:synapse/features/automation/data/local_flow_runs_datasource.dart';
import 'package:synapse/features/automation/data/local_flows_datasource.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/repo/flows_repo.dart';

class FlowsRepoImpl with RepoExecutor implements FlowsRepo {
  const FlowsRepoImpl({
    required this.local,
    required this.runs,
    required this.db,
    required this.identity,
    this.remote,
  });

  final LocalFlowsDatasource local;
  final LocalFlowRunsDatasource runs;
  final AppDatabase db;
  final CurrentIdentity identity;

  /// Null where nothing reaches the server (tests, the gallery): online actions say "needs the internet".
  final FlowsRemote? remote;

  Future<FlowsRemote> _online() async {
    final FlowsRemote? r = remote;
    if (r == null || !(await db.watchConnection().first).connected) {
      throw const NeedsInternetException();
    }
    return r;
  }

  @override
  Stream<Either<Failure, List<FlowEntity>>> watchFlows() => executeStream(local.watchFlows);

  @override
  Stream<Either<Failure, int>> watchProblemCount() => executeStream(local.watchProblemCount);

  @override
  Stream<Either<Failure, FlowEditorData>> watchEditor({required String flowId}) =>
      executeStream(() => local.watchEditor(flowId));

  @override
  Stream<Either<Failure, bool>> watchOnline() => executeStream(local.watchOnline);

  @override
  Future<Either<Failure, String>> saveSettings({required FlowSettingsParams params}) =>
      execute(() => local.saveSettings(params));

  @override
  Future<Either<Failure, String>> saveSteps({required SaveStepsParams params}) =>
      execute(() => local.saveSteps(params.flowId, params.graph));

  @override
  Future<Either<Failure, Unit>> setState({required FlowStateParams params}) => execute(() async {
    await local.setState(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> emergencyStop({required EmergencyStopParams params}) =>
      execute(() async {
        await local.emergencyStop(params);
        return unit;
      });

  @override
  Future<Either<Failure, String>> duplicate({required DuplicateFlowParams params}) =>
      execute(() => local.duplicate(params));

  @override
  Stream<Either<Failure, FlowNumbers>> watchNumbers({required FlowNumbersParams params}) =>
      executeStream(() => runs.watchNumbers(params));

  @override
  Stream<Either<Failure, PersonFlows>> watchPersonFlows({required String contactId}) =>
      executeStream(() => runs.watchPersonFlows(contactId));

  @override
  Stream<Either<Failure, FlowRunEntity?>> watchRun({required String runId}) =>
      executeStream(() => runs.watchRun(runId));

  @override
  Future<Either<Failure, List<EditorOption>>> searchPeople({required String query}) =>
      execute(() => runs.searchPeople(query));

  @override
  Future<Either<Failure, List<EditorOption>>> activeFlows() => execute(local.activeFlows);

  /// The server tests the saved version, so this PC's last edits must have reached it first.
  @override
  Future<Either<Failure, String>> testFlow({required TestFlowParams params}) => execute(() async {
    final FlowsRemote r = await _online();
    try {
      await db
          .watchPendingUploads()
          .firstWhere((int n) => n == 0)
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw AutomationRemoteFailure.of(AutomationRemoteFailure.notUploaded);
    }
    return r.testFlow(
      memberId: identity.memberId,
      flowId: params.flowId,
      versionId: params.versionId,
      contactId: params.contactId,
    );
  });

  @override
  Future<Either<Failure, Unit>> stopTest({required String runId}) => execute(() async {
    await (await _online()).stopTest(memberId: identity.memberId, runId: runId);
    return unit;
  });

  @override
  Future<Either<Failure, String>> enterFlow({required EnterFlowParams params}) => execute(
    () async => (await _online()).enterFlow(
      memberId: identity.memberId,
      flowId: params.flowId,
      contactId: params.contactId,
    ),
  );

  @override
  Future<Either<Failure, Unit>> stopRun({required StopRunParams params}) => execute(() async {
    await (await _online()).stopRun(
      memberId: identity.memberId,
      runId: params.runId,
      reason: params.reason.trim(),
    );
    return unit;
  });

  @override
  Future<Either<Failure, int>> migrateRuns({required MigrateRunsParams params}) => execute(
    () async => (await _online()).migrateRuns(
      memberId: identity.memberId,
      flowId: params.flowId,
      fromVersionId: params.fromVersionId,
      toVersionId: params.toVersionId,
      map: params.map,
    ),
  );

  @override
  Future<Either<Failure, EnterManyResult>> enterMany({required EnterFlowManyParams params}) =>
      execute(() async {
        final Map<String, Object?> r = await (await _online()).enterMany(
          memberId: identity.memberId,
          flowId: params.flowId,
          contactIds: params.contactIds,
          reason: params.reason,
        );
        int n(Object? v) => v is num ? v.toInt() : 0;
        return EnterManyResult(
          entered: n(r['entered']),
          waiting: n(r['waiting']),
          skipped: n(r['skipped']),
        );
      });

  @override
  Future<Either<Failure, EntryPreview>> preview({required String flowId}) => execute(
    () async => EntryPreview.fromJson(
      await (await _online()).flowPreview(memberId: identity.memberId, flowId: flowId),
      nowKey: 'inside_now',
    ),
  );

  @override
  Stream<Either<Failure, List<EngineNote>>> watchNotes({
    required String memberId,
    required DateTime since,
  }) => executeStream(() => runs.watchNotes(memberId, since));
}
