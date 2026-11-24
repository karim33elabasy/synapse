import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/catalogue/conditions.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/catalogue/steps.dart';
import 'package:synapse/features/automation/domain/catalogue/variables.dart';

/// How bad a coach problem is: `block` stops activation (FR-040), `warn` is shown and the flow still runs.
enum CheckSeverity { block, warn }

/// The coach's problem codes, the same as the server's `check_flow` (constitution IV; research R13).
enum FlowCheckCode {
  malformed('malformed', CheckSeverity.block),
  methodNotReady('method_not_ready', CheckSeverity.block),
  loop('loop', CheckSeverity.block),
  marketingInCare('marketing_in_care', CheckSeverity.warn),
  noGoal('no_goal', CheckSeverity.warn),
  noReplyStop('no_reply_stop', CheckSeverity.warn),
  afterFreeWindow('after_free_window', CheckSeverity.warn),
  variableNoFallback('variable_no_fallback', CheckSeverity.warn),
  manualRepliesElsewhere('manual_replies_elsewhere', CheckSeverity.warn),
  careNotFromTreatment('care_not_from_treatment', CheckSeverity.warn),
  overWeeklyCap('over_weekly_cap', CheckSeverity.warn);

  const FlowCheckCode(this.code, this.severity);

  final String code;
  final CheckSeverity severity;
}

/// One problem: its code and the step it is about (null for the whole flow).
class FlowProblem extends Equatable {
  const FlowProblem(this.code, [this.stepId]);

  final FlowCheckCode code;
  final String? stepId;

  CheckSeverity get severity => code.severity;

  @override
  List<Object?> get props => <Object?>[code, stepId];

  @override
  String toString() => '${code.code}${stepId == null ? '' : '@$stepId'}';
}

/// A message template as the coach needs it. [sendable] is true when it can be sent automatically now, as the
/// server's `_engine_sendable_template` decides: approved, a conversation message, or another approved version of
/// the same key and language sends in its place (research R2; an archived version replaced by a newer one too).
class CheckTemplate extends Equatable {
  const CheckTemplate({
    required this.id,
    required this.isSession,
    required this.sendable,
    this.archived = false,
    this.category,
    this.header = '',
    this.body = '',
    this.fallbacks = const <String, String>{},
  });

  final String id;
  final bool isSession;
  final bool sendable;

  /// Archived: still read by the checks (a step may name it), never used as a conversation message.
  final bool archived;

  /// `marketing`, `utility` or `authentication`; null for a conversation message.
  final String? category;
  final String header;
  final String body;
  final Map<String, String> fallbacks;

  @override
  List<Object?> get props => <Object?>[
    id,
    isSession,
    sendable,
    archived,
    category,
    header,
    body,
    fallbacks,
  ];
}

/// One step of the version being checked (the columns of `flow_steps` the checks read).
class CheckStep extends Equatable {
  const CheckStep({
    required this.id,
    required this.kind,
    this.next,
    this.elseId,
    this.method,
    this.fallback1,
    this.fallback2,
    this.templateId,
    this.sessionTemplateId,
    this.waitKind,
    this.waitMinutes,
    this.waitEvent,
    this.waitAtMinute,
    this.condition,
    this.tagId,
    this.stage,
    this.targetFlowId,
    this.splitPercent,
    this.taskTitle,
  });

  final String id;
  final String kind;
  final String? next;
  final String? elseId;
  final String? method;
  final String? fallback1;
  final String? fallback2;
  final String? templateId;
  final String? sessionTemplateId;
  final String? waitKind;
  final int? waitMinutes;
  final String? waitEvent;
  final int? waitAtMinute;
  final Object? condition;
  final String? tagId;
  final String? stage;
  final String? targetFlowId;
  final int? splitPercent;
  final String? taskTitle;

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    next,
    elseId,
    method,
    fallback1,
    fallback2,
    templateId,
    sessionTemplateId,
    waitKind,
    waitMinutes,
    waitEvent,
    waitAtMinute,
    condition,
    tagId,
    stage,
    targetFlowId,
    splitPercent,
    taskTitle,
  ];
}

/// Everything the coach reads about one flow version, from the local database.
class FlowCheckInput {
  const FlowCheckInput({
    required this.flowId,
    required this.kind,
    required this.replyStops,
    required this.firstStepId,
    required this.steps,
    this.goalEvent,
    this.templates = const <String, CheckTemplate>{},
    this.connected = false,
    this.weeklyCap = 4,
    this.freeWindowHours = 72,
    this.startEvents = const <String>[],
    this.gotoGraph = const <String, Set<String>>{},
  });

  final String flowId;

  /// `care` or `sales`.
  final String kind;
  final bool replyStops;
  final String? firstStepId;
  final List<CheckStep> steps;
  final String? goalEvent;
  final Map<String, CheckTemplate> templates;

  /// Some WhatsApp connection of the clinic is connected.
  final bool connected;
  final int weeklyCap;
  final int freeWindowHours;

  /// The events of the rules (any state) with an "enter this flow" action.
  final List<String> startEvents;

  /// For every other flow (archived ones too), the flows its current version goes to ("go to flow" steps).
  final Map<String, Set<String>> gotoGraph;
}

/// The coach's checks (FR-040), a copy of the server's `check_flow` for instant feedback; both share the cases of
/// supabase/tests/017_engine.test.sql group 3. Pure: no time, no database.
abstract final class FlowChecks {
  static List<FlowProblem> check(FlowCheckInput f) {
    final Map<String, CheckStep> byId = <String, CheckStep>{
      for (final CheckStep s in f.steps) s.id: s,
    };
    final List<FlowProblem> out = <FlowProblem>[];
    if (f.firstStepId == null || !byId.containsKey(f.firstStepId)) {
      return const <FlowProblem>[FlowProblem(FlowCheckCode.malformed)];
    }
    for (final CheckStep s in f.steps) {
      if (_malformed(s, byId)) {
        out.add(FlowProblem(FlowCheckCode.malformed, s.id));
        continue;
      }
      if (s.kind != 'message') {
        continue;
      }
      final List<String?> methods = <String?>[s.method, s.fallback1, s.fallback2];
      if (!methods.any((String? m) => _ready(f, m, s))) {
        out.add(FlowProblem(FlowCheckCode.methodNotReady, s.id));
      }
      final CheckTemplate? t = f.templates[s.templateId ?? s.sessionTemplateId];
      if (f.kind == 'care' && t?.category == 'marketing') {
        out.add(FlowProblem(FlowCheckCode.marketingInCare, s.id));
      }
      if (t != null &&
          MessageVariables.usedIn(
            '${t.header} ${t.body}',
          ).any((String v) => (t.fallbacks[v] ?? '').isEmpty)) {
        out.add(FlowProblem(FlowCheckCode.variableNoFallback, s.id));
      }
      if (methods.contains('wa_manual')) {
        out.add(FlowProblem(FlowCheckCode.manualRepliesElsewhere, s.id));
      }
    }
    if (_quietLoop(f.steps, byId) || _gotoLoop(f)) {
      out.add(const FlowProblem(FlowCheckCode.loop));
    }
    if (f.goalEvent == null) {
      out.add(const FlowProblem(FlowCheckCode.noGoal));
    }
    if (!f.replyStops) {
      out.add(const FlowProblem(FlowCheckCode.noReplyStop));
    }
    if (f.kind == 'care' && !f.startEvents.any(EngineEvents.treatment.contains)) {
      out.add(const FlowProblem(FlowCheckCode.careNotFromTreatment));
    }
    if (f.steps.where((CheckStep s) => s.kind == 'message').length > f.weeklyCap) {
      out.add(const FlowProblem(FlowCheckCode.overWeeklyCap));
    }
    if (f.kind == 'sales') {
      for (final String id in _afterFreeWindow(f, byId)) {
        out.add(FlowProblem(FlowCheckCode.afterFreeWindow, id));
      }
    }
    return out;
  }

  /// Whether any problem stops activation.
  static bool blocks(List<FlowProblem> problems) =>
      problems.any((FlowProblem p) => p.severity == CheckSeverity.block);

  static bool _malformed(CheckStep s, Map<String, CheckStep> byId) {
    if ((s.next != null && !byId.containsKey(s.next)) ||
        (s.elseId != null && !byId.containsKey(s.elseId))) {
      return true;
    }
    return switch (s.kind) {
      'branch' => s.condition == null || !ConditionFields.isValid(s.condition),
      'wait' => switch (s.waitKind) {
        'duration' || 'relative_to_subject' => s.waitMinutes == null,
        'until_time' => s.waitAtMinute == null,
        'until_event' => s.waitEvent == null,
        _ => true,
      },
      'message' => s.method == null || (s.templateId == null && s.sessionTemplateId == null),
      'tag' => s.tagId == null,
      'stage' => s.stage == null,
      'goto_flow' => s.targetFlowId == null,
      'split' => s.splitPercent == null || s.elseId == null,
      'task' => s.taskTitle == null || s.taskTitle!.isEmpty,
      _ => FlowStepKinds.byKey(s.kind) == null,
    };
  }

  /// The same readiness as the server's `_engine_method_ready`.
  static bool _ready(FlowCheckInput f, String? method, CheckStep s) {
    final CheckTemplate? t = f.templates[s.templateId];
    final CheckTemplate? session = f.templates[s.sessionTemplateId];
    return switch (method) {
      'wa_auto' =>
        f.connected &&
            ((t?.sendable ?? false) || (session != null && session.isSession && !session.archived)),
      'wa_manual' => t != null || session != null,
      'call_task' => true,
      _ => false,
    };
  }

  /// A circle of steps none of which waits (no wait, message or task): it would never end.
  static bool _quietLoop(List<CheckStep> steps, Map<String, CheckStep> byId) {
    bool quiet(String? id) =>
        id != null && byId[id] != null && !FlowStepKinds.pausing.contains(byId[id]!.kind);
    final Map<String, int> mark = <String, int>{};
    bool visit(String id) {
      mark[id] = 1;
      for (final String? n in <String?>[byId[id]!.next, byId[id]!.elseId]) {
        if (!quiet(n)) {
          continue;
        }
        if (mark[n] == 1 || (mark[n] == null && visit(n!))) {
          return true;
        }
      }
      mark[id] = 2;
      return false;
    }

    for (final CheckStep s in steps) {
      if (quiet(s.id) && mark[s.id] == null && visit(s.id)) {
        return true;
      }
    }
    return false;
  }

  /// "Go to flow" steps that lead back to this flow.
  static bool _gotoLoop(FlowCheckInput f) {
    final List<String> todo = <String>[
      for (final CheckStep s in f.steps)
        if (s.kind == 'goto_flow' && s.targetFlowId != null) s.targetFlowId!,
    ];
    final Set<String> seen = <String>{};
    while (todo.isNotEmpty) {
      final String id = todo.removeLast();
      if (id == f.flowId) {
        return true;
      }
      if (seen.add(id)) {
        todo.addAll(f.gotoGraph[id] ?? const <String>{});
      }
    }
    return false;
  }

  /// Message steps reached after more than the free window of duration waits on some path.
  static Set<String> _afterFreeWindow(FlowCheckInput f, Map<String, CheckStep> byId) {
    final Set<String> late = <String>{};
    final int limit = f.freeWindowHours * 60;
    void walk(String id, int minutes, Set<String> path) {
      final CheckStep s = byId[id]!;
      if (s.kind == 'message' && minutes > limit) {
        late.add(id);
      }
      final int after =
          minutes + (s.kind == 'wait' && s.waitKind == 'duration' ? (s.waitMinutes ?? 0) : 0);
      for (final String? n in <String?>[s.next, s.elseId]) {
        if (n != null && byId.containsKey(n) && !path.contains(n) && path.length < 300) {
          walk(n, after, <String>{...path, n});
        }
      }
    }

    walk(f.firstStepId!, 0, <String>{f.firstStepId!});
    return late;
  }
}
