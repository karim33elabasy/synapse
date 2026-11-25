import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

/// Rows of `flows`, `flow_steps` and `flow_runs` as entities, and steps back as rows.
abstract final class FlowModels {
  static String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

  static int intOf(Object? v, [int fallback = 0]) =>
      v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? fallback : fallback);

  static bool boolOf(Object? v) => v == true || v == 1 || v == '1' || v == 'true';

  static DateTime? date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

  static Object? json(Object? v) {
    if (v is! String || v.isEmpty) {
      return v is Map || v is List ? v : null;
    }
    try {
      return jsonDecode(v);
    } on FormatException {
      return null;
    }
  }

  static FlowEntity flow(DbRow r) => FlowEntity(
    id: r[CommonCols.id]! as String,
    key: (r[FlowsCols.key] as String?) ?? '',
    nameEn: text(r[FlowsCols.nameEn]),
    nameAr: text(r[FlowsCols.nameAr]),
    descriptionEn: text(r[FlowsCols.descriptionEn]),
    descriptionAr: text(r[FlowsCols.descriptionAr]),
    kind: FlowKind.fromCode(r[FlowsCols.kind]),
    priority: intOf(r[FlowsCols.priority], 5),
    state: FlowState.fromCode(r[FlowsCols.state]),
    currentVersionId: text(r[FlowsCols.currentVersionId]),
    draftVersionId: text(r[FlowsCols.draftVersionId]),
    currentVersionNo: r['current_no'] == null ? null : intOf(r['current_no']),
    draftVersionNo: r['draft_no'] == null ? null : intOf(r['draft_no']),
    reentry: FlowReentry.fromCode(r[FlowsCols.reentry]),
    reentryDays: r[FlowsCols.reentryDays] == null ? null : intOf(r[FlowsCols.reentryDays]),
    dailyEntryCap: intOf(r[FlowsCols.dailyEntryCap], 200),
    replyStops: r[FlowsCols.replyStops] == null || boolOf(r[FlowsCols.replyStops]),
    goalEvent: text(r[FlowsCols.goalEvent]),
    activationProblem: text(r[FlowsCols.activationProblem]),
    insideNow: intOf(r['inside_now']),
    entered30: intOf(r['entered_30']),
    booked30: intOf(r['booked_30']),
    cost30UsdMicro: intOf(r['cost_30']),
    templateProblem: intOf(r['template_problems']) > 0,
    reportGroup: FlowReportGroup.fromCode(r[FlowsCols.reportGroup]),
  );

  /// The parameter columns of a step (everything but its identity and links).
  static const List<String> stepFields = <String>[
    FlowStepsCols.method,
    FlowStepsCols.fallback1,
    FlowStepsCols.fallback2,
    FlowStepsCols.templateId,
    FlowStepsCols.sessionTemplateId,
    FlowStepsCols.notAfterMinutes,
    FlowStepsCols.notAfterAnchor,
    FlowStepsCols.waitKind,
    FlowStepsCols.waitMinutes,
    FlowStepsCols.waitEvent,
    FlowStepsCols.waitMaxMinutes,
    FlowStepsCols.waitAtMinute,
    FlowStepsCols.condition,
    FlowStepsCols.tagId,
    FlowStepsCols.tagAction,
    FlowStepsCols.tagDays,
    FlowStepsCols.stage,
    FlowStepsCols.subjectItemId,
    FlowStepsCols.taskTitleEn,
    FlowStepsCols.taskTitleAr,
    FlowStepsCols.taskRoleId,
    FlowStepsCols.notifyRoleId,
    FlowStepsCols.notifyMemberId,
    FlowStepsCols.notifyTextEn,
    FlowStepsCols.notifyTextAr,
    FlowStepsCols.splitPercent,
    FlowStepsCols.targetFlowId,
  ];

  static StepDraft step(DbRow r) => StepDraft(
    id: r[CommonCols.id]! as String,
    key: (r[FlowStepsCols.stepKey] as String?) ?? (r[CommonCols.id]! as String).substring(0, 8),
    kind: (r[FlowStepsCols.kind] as String?) ?? 'end',
    next: text(r[FlowStepsCols.nextStepId]),
    elseId: text(r[FlowStepsCols.elseStepId]),
    fields: <String, Object?>{
      for (final String c in stepFields)
        if (r[c] != null) c: c == FlowStepsCols.condition ? json(r[c]) : r[c],
    },
  );

  static FlowGraph graph(String? firstId, List<DbRow> rows) {
    final Map<String, StepDraft> steps = <String, StepDraft>{
      for (final DbRow r in rows) r[CommonCols.id]! as String: step(r),
    };
    return FlowGraph(
      firstId: firstId ?? (rows.isEmpty ? null : rows.first[CommonCols.id] as String?),
      steps: steps,
    );
  }

  /// A step as the row written to `flow_steps` (JSON columns as text, as the app stores them).
  static DbRow stepRow(
    StepDraft s, {
    required String versionId,
    required int sort,
    Map<String, String>? ids,
  }) {
    String? link(String? id) => id == null ? null : (ids?[id] ?? id);
    return <String, Object?>{
      FlowStepsCols.versionId: versionId,
      FlowStepsCols.stepKey: s.key,
      FlowStepsCols.sort: sort,
      FlowStepsCols.kind: s.kind,
      FlowStepsCols.nextStepId: link(s.next),
      FlowStepsCols.elseStepId: link(s.elseId),
      for (final String c in stepFields)
        c: c == FlowStepsCols.condition && s[c] != null ? jsonEncode(s[c]) : s[c],
    };
  }

  static List<RunLogLine> log(Object? raw) {
    final Object? d = json(raw);
    return <RunLogLine>[
      if (d is List)
        for (final Object? e in d)
          if (e is Map && date(e['at']) != null)
            RunLogLine(
              at: date(e['at'])!,
              stepId: text(e['step_id']),
              would: text(e['would']),
              result: text(e['result']),
              reason: text(e['reason']),
              to: text(e['to']),
            ),
    ];
  }

  static FlowRunEntity run(DbRow r, {Map<String, int>? numbers, List<RunMessage>? messages}) {
    final bool test = boolOf(r[FlowRunsCols.isTest]);
    final String? step = text(r[FlowRunsCols.currentStepId]);
    return FlowRunEntity(
      id: r[CommonCols.id]! as String,
      flowId: (r[FlowRunsCols.flowId] as String?) ?? '',
      contactId: (r[FlowRunsCols.contactId] as String?) ?? '',
      status: (r[FlowRunsCols.status] as String?) ?? 'ended',
      enteredAt: date(r[FlowRunsCols.enteredAt]) ?? DateTime.now().toUtc(),
      flowNameEn: text(r['flow_name_en']),
      flowNameAr: text(r['flow_name_ar']),
      flowKey: (r['flow_key'] as String?) ?? '',
      versionId: text(r[FlowRunsCols.versionId]),
      contactName: text(r['contact_name']),
      currentStepId: step,
      stepKind: text(r['step_kind']),
      stepNumber: step == null ? null : numbers?[step],
      nextAt: date(r[FlowRunsCols.nextAt]),
      waitingFor: text(r[FlowRunsCols.waitingFor]),
      endedAt: date(r[FlowRunsCols.endedAt]),
      endReason: text(r[FlowRunsCols.endReason]),
      isTest: test,
      log: log(test ? r[FlowRunsCols.testLog] : r[FlowRunsCols.sendLog]),
      messages: messages ?? const <RunMessage>[],
    );
  }

  /// A row of `FlowsSql.stepStats` (one step key over a period) with the step's number in the live version.
  static StepNumbers stepNumbers(DbRow r, {int number = 0}) => StepNumbers(
    stepKey: (r['step_key'] as String?) ?? '',
    kind: (r['kind'] as String?) ?? '',
    number: number,
    entered: intOf(r['entered']),
    sent: intOf(r['sent']),
    delivered: intOf(r['delivered']),
    read: intOf(r['read']),
    replied: intOf(r['replied']),
    failed: intOf(r['failed']),
    expired: intOf(r['expired']),
    skipped: reasons(r['skipped']),
  );

  /// A row of `FlowsSql.sides`.
  static SplitSide side(DbRow s) => SplitSide(
    side: (s['side'] as String?) ?? 'a',
    entered: intOf(s['entered']),
    replied: intOf(s['replied']),
    booked: intOf(s['booked']),
  );

  /// The `skipped` objects of several days joined (`{"quiet_hours": 2}|{"care_first": 1}`).
  static Map<String, int> reasons(Object? raw) {
    final Map<String, int> out = <String, int>{};
    for (final String part in ((raw as String?) ?? '').split('|')) {
      if (part.trim().isEmpty) {
        continue;
      }
      final Object? m = json(part);
      if (m is Map) {
        for (final MapEntry<dynamic, dynamic> e in m.entries) {
          out['${e.key}'] = (out['${e.key}'] ?? 0) + intOf(e.value);
        }
      }
    }
    return out;
  }
}
