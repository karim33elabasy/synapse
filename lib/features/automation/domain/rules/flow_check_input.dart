import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

/// Builds what the coach's checks read ([FlowChecks]) from the editor's data and the steps being edited.
abstract final class FlowCheckInputs {
  static FlowCheckInput of(FlowEditorData d, FlowGraph g, {FlowEntity? flow}) {
    final FlowEntity f = flow ?? d.flow;
    return FlowCheckInput(
      flowId: f.id,
      kind: f.kind.code,
      replyStops: f.replyStops,
      firstStepId: g.firstId,
      goalEvent: f.goalEvent,
      steps: <CheckStep>[for (final StepDraft s in g.steps.values) step(s)],
      templates: <String, CheckTemplate>{
        for (final MessageTemplateEntity t in d.templates) t.id: template(t, d),
      },
      connected: d.connected,
      weeklyCap: d.weeklyCap,
      freeWindowHours: d.freeWindowHours,
      startEvents: d.startEvents,
      gotoGraph: d.gotoGraph,
    );
  }

  static CheckStep step(StepDraft s) => CheckStep(
    id: s.id,
    kind: s.kind,
    next: s.isTerminal ? null : s.next,
    elseId: s.elseId,
    method: s.text(FlowStepsCols.method),
    fallback1: s.text(FlowStepsCols.fallback1),
    fallback2: s.text(FlowStepsCols.fallback2),
    templateId: s.text(FlowStepsCols.templateId),
    sessionTemplateId: s.text(FlowStepsCols.sessionTemplateId),
    waitKind: s.text(FlowStepsCols.waitKind),
    waitMinutes: s.number(FlowStepsCols.waitMinutes),
    waitEvent: s.text(FlowStepsCols.waitEvent),
    waitAtMinute: s.number(FlowStepsCols.waitAtMinute),
    condition: s[FlowStepsCols.condition],
    tagId: s.text(FlowStepsCols.tagId),
    stage: s.text(FlowStepsCols.stage),
    targetFlowId: s.text(FlowStepsCols.targetFlowId),
    splitPercent: s.number(FlowStepsCols.splitPercent),
    taskTitle: s.text(FlowStepsCols.taskTitleEn) ?? s.text(FlowStepsCols.taskTitleAr),
  );

  /// Sendable as the server sees it: approved, a conversation message, or an earlier approved version still sending.
  static CheckTemplate template(MessageTemplateEntity t, FlowEditorData d) => CheckTemplate(
    id: t.id,
    isSession: t.isSession,
    sendable:
        t.isSession ||
        t.status == TemplateStatus.approved ||
        d.templates.any(
          (MessageTemplateEntity o) =>
              o.key == t.key && o.version < t.version && o.status == TemplateStatus.approved,
        ),
    category: t.isSession ? null : t.category?.code,
    header: t.headerText ?? '',
    body: t.body,
    fallbacks: t.variableFallbacks,
  );
}
