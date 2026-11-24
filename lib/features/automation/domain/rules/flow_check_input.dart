import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/cost_estimate.dart';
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
        for (final MessageTemplateEntity t in d.archivedTemplates) t.id: template(t, d),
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

  /// Sendable as the server's `_engine_sendable_template` sees it: a conversation message, approved, or another
  /// approved template version of the same key and language (an older one still sending, or the newer one that
  /// replaced an archived version).
  static CheckTemplate template(MessageTemplateEntity t, FlowEditorData d) => CheckTemplate(
    id: t.id,
    isSession: t.isSession,
    archived: t.status == TemplateStatus.archived,
    sendable:
        t.isSession ||
        t.status == TemplateStatus.approved ||
        d.templates.any(
          (MessageTemplateEntity o) =>
              !o.isSession &&
              o.key == t.key &&
              o.language == t.language &&
              o.status == TemplateStatus.approved,
        ),
    category: t.isSession ? null : t.category?.code,
    header: t.headerText ?? '',
    body: t.body,
    fallbacks: t.variableFallbacks,
  );

  /// The message steps as the cost estimate needs them, in step order: the category of the step's template
  /// (`service` for a conversation message only); free inside the free window in a sales flow when the coach found
  /// the step before the window closes; nothing through Meta when the first method is not automatic WhatsApp.
  static List<CostStep> costSteps(FlowEditorData d, FlowGraph g, List<FlowProblem> problems) {
    final Map<String, int> numbers = g.numbers();
    final List<StepDraft> messages = <StepDraft>[
      for (final StepDraft s in g.steps.values)
        if (s.kind == 'message' && numbers.containsKey(s.id)) s,
    ]..sort((StepDraft a, StepDraft b) => numbers[a.id]!.compareTo(numbers[b.id]!));
    final Map<String, MessageTemplateEntity> byId = <String, MessageTemplateEntity>{
      for (final MessageTemplateEntity t in d.archivedTemplates) t.id: t,
      for (final MessageTemplateEntity t in d.templates) t.id: t,
    };
    final bool sales = d.flow.kind == FlowKind.sales;
    return <CostStep>[
      for (final StepDraft s in messages)
        CostStep(
          stepId: s.id,
          category: _category(byId[s.text(FlowStepsCols.templateId)]),
          insideFreeWindow:
              sales && !problems.contains(FlowProblem(FlowCheckCode.afterFreeWindow, s.id)),
          byHand: s.text(FlowStepsCols.method) != 'wa_auto',
        ),
    ];
  }

  static String _category(MessageTemplateEntity? t) =>
      t == null || t.isSession ? 'service' : (t.category?.code ?? 'utility');

  /// The one-click fix of "no ready method": the first free fallback becomes WhatsApp by hand when the step names a
  /// message (ready as soon as it has one), else a call task (always ready); with both fallbacks taken the second is
  /// replaced. Returns the changed step and the method chosen.
  static (StepDraft, String) withReadyFallback(StepDraft s, FlowEditorData d) {
    bool known(String? id) =>
        id != null &&
        (d.templates.any((MessageTemplateEntity t) => t.id == id) ||
            d.archivedTemplates.any((MessageTemplateEntity t) => t.id == id));
    final String method =
        known(s.text(FlowStepsCols.templateId)) || known(s.text(FlowStepsCols.sessionTemplateId))
        ? 'wa_manual'
        : 'call_task';
    final String slot = s.text(FlowStepsCols.fallback1) == null
        ? FlowStepsCols.fallback1
        : FlowStepsCols.fallback2;
    return (s.withField(slot, method), method);
  }
}
