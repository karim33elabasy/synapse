import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/audit_log_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/data/flow_coach_reader.dart';
import 'package:synapse/features/automation/data/flow_models.dart';
import 'package:synapse/features/automation/data/flows_sql.dart';
import 'package:synapse/features/automation/data/local_templates_datasource.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';

/// The clinic's flows on this PC. Writes upload through `merge_row` (`automation.manage`): a flow set active is
/// checked by the server when it arrives (a refusal comes back as `activation_problem`); a version a run used is
/// never changed (a new version is written instead).
class LocalFlowsDatasource {
  const LocalFlowsDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// Every table the editor reads: any change re-reads it.
  static const String _editorTrigger =
      'SELECT (SELECT 1 FROM ${Tables.flows} LIMIT 1), (SELECT 1 FROM ${Tables.flowVersions} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.flowSteps} LIMIT 1), (SELECT 1 FROM ${Tables.messageTemplates} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.flowRuns} LIMIT 1), (SELECT 1 FROM ${Tables.tags} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.rules} LIMIT 1), (SELECT 1 FROM ${Tables.messagingSettings} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.channelConnections} LIMIT 1), (SELECT 1 FROM ${Tables.flowStepStats} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.priceTable} LIMIT 1), (SELECT 1 FROM ${Tables.organizations} LIMIT 1)';

  String _since(int days) => clock.now().toUtc().subtract(Duration(days: days)).toIso8601String();

  String _now() => clock.now().toUtc().toIso8601String();

  Stream<List<FlowEntity>> watchFlows() => db.watch(_editorTrigger).asyncMap((_) async {
    final String since = _since(30);
    final String day = since.substring(0, 10);
    return <FlowEntity>[
      for (final DbRow r in await db.getAll(FlowsSql.flows, <Object?>[since, day, day]))
        FlowModels.flow(r),
    ];
  });

  Stream<int> watchProblemCount() =>
      db.watch(FlowsSql.problemCount).map((List<DbRow> r) => FlowModels.intOf(r.firstOrNull?['n']));

  Stream<bool> watchOnline() => db.watchConnection().map((ConnectionStatus s) => s.connected);

  Stream<FlowEditorData> watchEditor(String flowId) =>
      db.watch(_editorTrigger).asyncMap((_) => _editor(flowId));

  Future<FlowEditorData> _editor(String flowId) async {
    final String since = _since(30);
    final String day = since.substring(0, 10);
    final DbRow? row = await db.getOptional(
      '${FlowsSql.flows} AND f.${CommonCols.id} = ?',
      <Object?>[since, day, day, flowId],
    );
    if (row == null) {
      throw const NotFoundFailure();
    }
    final FlowEntity flow = FlowModels.flow(row);
    final List<FlowVersionEntity> versions = <FlowVersionEntity>[
      for (final DbRow v in await db.getAll(FlowsSql.versions, <Object?>[flowId]))
        FlowVersionEntity(
          id: v[CommonCols.id]! as String,
          number: FlowModels.intOf(v['no']),
          published: v['published_at'] != null,
          peopleInside: FlowModels.intOf(v['inside']),
          runsEver: FlowModels.intOf(v['runs']),
        ),
    ];
    final FlowGraph graph = await _graphOf(flow.editVersionId);
    final FlowGraph liveGraph = flow.currentVersionId == flow.editVersionId
        ? graph
        : await _graphOf(flow.currentVersionId);
    FlowVersionEntity? older;
    for (final FlowVersionEntity v in versions) {
      if (v.id != flow.currentVersionId &&
          v.peopleInside > 0 &&
          (older == null || v.peopleInside > older.peopleInside)) {
        older = v;
      }
    }
    final DbRow? settings = await db.getOptional(FlowsSql.settings);
    final DbRow? conn = await db.getOptional(FlowsSql.connection);
    final List<EditorOption> flows = <EditorOption>[
      for (final DbRow f in await db.getAll(FlowsSql.otherFlows, <Object?>[flowId]))
        EditorOption(
          id: f['id']! as String,
          nameEn: FlowModels.text(f['name_en']) ?? (f['key'] as String? ?? f['id']! as String),
          nameAr: FlowModels.text(f['name_ar']),
          detail: f['state'] as String?,
        ),
    ];
    final Map<String, Set<String>> gotos = <String, Set<String>>{
      for (final DbRow f in await db.getAll(FlowsSql.gotoTargets, <Object?>[flowId]))
        f['id']! as String: <String>{
          for (final String t in ((f['targets'] as String?) ?? '').split(','))
            if (t.isNotEmpty) t,
        },
    };
    return FlowEditorData(
      flow: flow,
      versions: versions,
      graph: graph,
      templates: <MessageTemplateEntity>[
        for (final DbRow t in await db.getAll(FlowsSql.templates)) TemplateModels.template(t),
      ],
      archivedTemplates: <MessageTemplateEntity>[
        for (final DbRow t in await db.getAll(FlowsSql.archivedTemplates))
          TemplateModels.template(t),
      ],
      tags: <EditorOption>[
        for (final DbRow t in await db.getAll(FlowsSql.tags))
          EditorOption(
            id: t['id']! as String,
            nameEn: FlowModels.text(t['name_en']) ?? FlowModels.text(t['name_ar']) ?? '',
            nameAr: FlowModels.text(t['name_ar']),
          ),
      ],
      roles: <EditorOption>[
        for (final DbRow t in await db.getAll(FlowsSql.roles))
          EditorOption(id: t['id']! as String, nameEn: (t['name'] as String?) ?? ''),
      ],
      flows: flows,
      connected: FlowModels.intOf(conn?['connected']) == 1,
      weeklyCap: FlowModels.intOf(settings?['weekly_cap'], 4),
      freeWindowHours: FlowModels.intOf(conn?['free_hours'], 72),
      testNumbers: <String>[
        for (final String n in ((settings?['test_numbers'] as String?) ?? '').split(','))
          if (n.trim().isNotEmpty) n.trim(),
      ],
      startEvents: <String>[
        for (final DbRow e in await db.getAll(FlowsSql.startEvents, <Object?>[flowId]))
          if (e['e'] is String) e['e']! as String,
      ],
      gotoGraph: gotos,
      liveGraph: liveGraph,
      olderId: flow.currentVersionId == null ? null : older?.id,
      olderGraph: flow.currentVersionId == null ? const FlowGraph() : await _graphOf(older?.id),
      coach: await FlowCoachReader.read(
        db,
        flowId,
        now: clock.now(),
        freeServiceUsed: FlowModels.intOf(conn?['free_used']),
      ),
    );
  }

  Future<FlowGraph> _graphOf(String? versionId) async {
    if (versionId == null) {
      return const FlowGraph();
    }
    final DbRow? v = await db.getOptional(FlowsSql.version, <Object?>[versionId]);
    return FlowModels.graph(
      FlowModels.text(v?[FlowVersionsCols.firstStepId]),
      await db.getAll(FlowsSql.steps, <Object?>[versionId]),
    ).pruned();
  }

  static String? _clean(String? v) {
    final String t = (v ?? '').trim();
    return t.isEmpty ? null : t;
  }

  /// The settings sheet; a new flow is a draft with no steps yet.
  Future<String> saveSettings(FlowSettingsParams p) =>
      db.writeTransaction((DbTransaction tx) async {
        final DbRow row = <String, Object?>{
          FlowsCols.nameEn: _clean(p.nameEn),
          FlowsCols.nameAr: _clean(p.nameAr),
          FlowsCols.descriptionEn: _clean(p.descriptionEn),
          FlowsCols.descriptionAr: _clean(p.descriptionAr),
          FlowsCols.kind: p.kind.code,
          FlowsCols.priority: p.priority,
          FlowsCols.goalEvent: p.goalEvent,
          FlowsCols.replyStops: p.replyStops ? 1 : 0,
          FlowsCols.reentry: p.reentry.code,
          FlowsCols.reentryDays: p.reentry == FlowReentry.afterDays ? p.reentryDays : null,
          FlowsCols.dailyEntryCap: p.dailyEntryCap,
          // The report group only when changed (specs/019): the server suggests it for a new flow from its rule
          // and records who set it (merge_row's route, automation.manage).
          if (p.reportGroup case final FlowReportGroup g) FlowsCols.reportGroup: g.code,
        };
        final String? id = p.id;
        if (id == null) {
          final String newId = RowStamper(identity: identity, clock: clock).newId();
          await tx.insert(Tables.flows, <String, Object?>{
            CommonCols.id: newId,
            FlowsCols.key: TemplateRules.keyFor(p.nameEn.trim().isEmpty ? 'flow' : p.nameEn, newId),
            FlowsCols.state: FlowState.draft.code,
            FlowsCols.goalConditions: '{}',
            ...row,
          });
          return newId;
        }
        if (await tx.getOptional(FlowsSql.flowById, <Object?>[id]) == null) {
          throw const NotFoundFailure();
        }
        await tx.update(Tables.flows, id, row);
        return id;
      });

  /// Writes [graph] as the flow's draft: in place while the draft was never published nor used by a run (and the
  /// flow is not live), else as a new version (people inside keep theirs; an active flow publishes it on arrival).
  Future<String> saveSteps(String flowId, FlowGraph graph) => db.writeTransaction((
    DbTransaction tx,
  ) async {
    final DbRow? f = await tx.getOptional(FlowsSql.flowById, <Object?>[flowId]);
    if (f == null) {
      throw const NotFoundFailure();
    }
    final List<StepDraft> ordered = graph.ordered();
    final String? draft = FlowModels.text(f[FlowsCols.draftVersionId]);
    final bool live = f[FlowsCols.state] == FlowState.active.code;
    if (draft != null && !live && await _editable(tx, draft)) {
      final Set<String> before = <String>{
        for (final DbRow r in await tx.getAll(FlowsSql.steps, <Object?>[draft]))
          r[CommonCols.id]! as String,
      };
      for (final (int i, StepDraft s) in ordered.indexed) {
        final DbRow row = FlowModels.stepRow(s, versionId: draft, sort: i);
        if (before.remove(s.id)) {
          row.remove(FlowStepsCols.versionId);
          await tx.update(Tables.flowSteps, s.id, row);
        } else {
          await tx.insert(Tables.flowSteps, <String, Object?>{CommonCols.id: s.id, ...row});
        }
      }
      for (final String gone in before) {
        await tx.update(Tables.flowSteps, gone, <String, Object?>{CommonCols.deletedAt: _now()});
      }
      await tx.update(Tables.flowVersions, draft, <String, Object?>{
        FlowVersionsCols.firstStepId: graph.firstId,
      });
      return draft;
    }
    return _newVersion(tx, flowId, ordered, graph.firstId);
  });

  Future<bool> _editable(DbTransaction tx, String versionId) async {
    final DbRow? v = await tx.getOptional(FlowsSql.version, <Object?>[versionId]);
    return v != null &&
        v[FlowVersionsCols.publishedAt] == null &&
        await tx.getOptional(FlowsSql.versionUsed, <Object?>[versionId]) == null;
  }

  Future<String> _newVersion(
    DbTransaction tx,
    String flowId,
    List<StepDraft> steps,
    String? first,
  ) async {
    final RowStamper stamper = RowStamper(identity: identity, clock: clock);
    final String versionId = stamper.newId();
    final DbRow? max = await tx.getOptional(FlowsSql.maxVersion, <Object?>[flowId]);
    await tx.insert(Tables.flowVersions, <String, Object?>{
      CommonCols.id: versionId,
      FlowVersionsCols.flowId: flowId,
      FlowVersionsCols.versionNo: FlowModels.intOf(max?['n']) + 1,
    });
    final Map<String, String> ids = <String, String>{
      for (final StepDraft s in steps) s.id: stamper.newId(),
    };
    for (final (int i, StepDraft s) in steps.indexed) {
      await tx.insert(Tables.flowSteps, <String, Object?>{
        CommonCols.id: ids[s.id],
        ...FlowModels.stepRow(s, versionId: versionId, sort: i, ids: ids),
      });
    }
    await tx.update(Tables.flowVersions, versionId, <String, Object?>{
      FlowVersionsCols.firstStepId: ids[first],
    });
    await tx.update(Tables.flows, flowId, <String, Object?>{FlowsCols.draftVersionId: versionId});
    return versionId;
  }

  Future<void> setState(FlowStateParams p) => db.writeTransaction((DbTransaction tx) async {
    if (await tx.getOptional(FlowsSql.flowById, <Object?>[p.flowId]) == null) {
      throw const NotFoundFailure();
    }
    if (p.state == FlowState.archived &&
        FlowModels.intOf((await tx.getOptional(FlowsSql.insideNow, <Object?>[p.flowId]))?['n']) >
            0) {
      throw const NotAllowedFailure();
    }
    await tx.update(Tables.flows, p.flowId, <String, Object?>{
      FlowsCols.state: p.state.code,
      if (p.priority != null) FlowsCols.priority: p.priority,
    });
  });

  /// The flow's emergency stop: paused now, and the audit log keeps who, why and how many people were inside.
  Future<void> emergencyStop(EmergencyStopParams p) =>
      db.writeTransaction((DbTransaction tx) async {
        final DbRow? f = await tx.getOptional(FlowsSql.flowById, <Object?>[p.flowId]);
        if (f == null) {
          throw const NotFoundFailure();
        }
        await tx.update(Tables.flows, p.flowId, <String, Object?>{
          FlowsCols.state: FlowState.paused.code,
        });
        await tx.insert(Tables.auditLog, <String, Object?>{
          AuditLogCols.actorMemberId: identity.memberId,
          AuditLogCols.entity: Tables.flows,
          AuditLogCols.entityId: p.flowId,
          AuditLogCols.action: 'flow_emergency_stop',
          AuditLogCols.diff: jsonEncode(<String, Object?>{
            'state': <String, Object?>{'from': f[FlowsCols.state], 'to': FlowState.paused.code},
            'inside': p.inside,
          }),
          AuditLogCols.reason: p.reason.trim(),
          AuditLogCols.at: _now(),
        });
      });

  Future<String> duplicate(DuplicateFlowParams p) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? f = await tx.getOptional(FlowsSql.flowById, <Object?>[p.flowId]);
    if (f == null) {
      throw const NotFoundFailure();
    }
    final RowStamper stamper = RowStamper(identity: identity, clock: clock);
    final String id = stamper.newId();
    String? named(Object? v) =>
        FlowModels.text(v) == null ? null : '${(v! as String).trim()} (${p.copyWord})';
    await tx.insert(Tables.flows, <String, Object?>{
      CommonCols.id: id,
      FlowsCols.key: TemplateRules.keyFor((f[FlowsCols.key] as String?) ?? 'flow', id),
      FlowsCols.state: FlowState.draft.code,
      for (final String c in <String>[
        FlowsCols.descriptionEn,
        FlowsCols.descriptionAr,
        FlowsCols.departmentId,
        FlowsCols.subSpecialty,
        FlowsCols.kind,
        FlowsCols.priority,
        FlowsCols.reentry,
        FlowsCols.reentryDays,
        FlowsCols.dailyEntryCap,
        FlowsCols.replyStops,
        FlowsCols.goalEvent,
        FlowsCols.goalConditions,
        FlowsCols.reportGroup,
      ])
        c: f[c],
      FlowsCols.nameEn: named(f[FlowsCols.nameEn]),
      FlowsCols.nameAr: named(f[FlowsCols.nameAr]),
    });
    final String? source =
        FlowModels.text(f[FlowsCols.draftVersionId]) ??
        FlowModels.text(f[FlowsCols.currentVersionId]);
    if (source != null) {
      final DbRow? v = await tx.getOptional(FlowsSql.version, <Object?>[source]);
      final FlowGraph g = FlowModels.graph(
        FlowModels.text(v?[FlowVersionsCols.firstStepId]),
        await tx.getAll(FlowsSql.steps, <Object?>[source]),
      );
      if (!g.isEmpty) {
        await _newVersion(tx, id, g.ordered(), g.firstId);
      }
    }
    return id;
  });

  Future<List<EditorOption>> activeFlows() async => <EditorOption>[
    for (final DbRow f in await db.getAll(FlowsSql.activeFlows))
      EditorOption(
        id: f['id']! as String,
        nameEn: FlowModels.text(f['name_en']) ?? (f['key'] as String? ?? ''),
        nameAr: FlowModels.text(f['name_ar']),
      ),
  ];
}
