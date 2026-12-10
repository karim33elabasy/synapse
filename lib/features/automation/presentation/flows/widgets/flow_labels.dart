import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';

/// The words of the flow screens for the codes of the data model, and a step's one-line summary in plain words.
abstract final class FlowLabels {
  static String kind(FlowKind k) =>
      (k == FlowKind.care ? AutomationStrings.kindCare : AutomationStrings.kindSales).tr();

  /// The flow's report group (specs/019 FR-024).
  static String reportGroup(FlowReportGroup g) => switch (g) {
    FlowReportGroup.newLeads => GrowthStrings.groupNewLeads,
    FlowReportGroup.bringBack => GrowthStrings.groupBringBack,
    FlowReportGroup.nextTreatment => GrowthStrings.groupNextTreatment,
    FlowReportGroup.care => GrowthStrings.groupCare,
  }.tr();

  static AppTone kindTone(FlowKind k) => k == FlowKind.care ? AppTone.success : AppTone.primary;

  static String state(FlowState s) => switch (s) {
    FlowState.draft => AutomationStrings.flowStateDraft,
    FlowState.active => AutomationStrings.flowStateActive,
    FlowState.paused => AutomationStrings.flowStatePaused,
    FlowState.archived => AutomationStrings.flowStateArchived,
  }.tr();

  static AppTone stateTone(FlowState s) => switch (s) {
    FlowState.active => AppTone.success,
    FlowState.paused => AppTone.warning,
    FlowState.draft => AppTone.info,
    FlowState.archived => AppTone.neutral,
  };

  static String method(String? m) => switch (m) {
    'wa_auto' => AutomationStrings.methodWaAuto.tr(),
    'wa_manual' => AutomationStrings.methodWaManual.tr(),
    'call_task' => AutomationStrings.methodCallTask.tr(),
    'sms' => '${AutomationStrings.methodSms.tr()} · ${AutomationStrings.methodNotReady.tr()}',
    'email' => '${AutomationStrings.methodEmail.tr()} · ${AutomationStrings.methodNotReady.tr()}',
    _ => AutomationStrings.flowNone.tr(),
  };

  static String event(String? key) {
    final CatalogueEntry? e = EngineEvents.byKey(key);
    return e == null ? (key ?? AutomationStrings.flowNone.tr()) : e.name.tr();
  }

  static String stage(String? code) => switch (code) {
    'lead' => InboxStrings.journeyStageLead,
    'booked' => InboxStrings.journeyStageBooked,
    'attended' => InboxStrings.journeyStageAttended,
    'plan' => InboxStrings.journeyStagePlan,
    'completed' => InboxStrings.journeyStageCompleted,
    'returned' => InboxStrings.journeyStageReturned,
    'lost' => InboxStrings.journeyStageLost,
    _ => AutomationStrings.flowNone,
  }.tr();

  static const List<String> stages = <String>[
    'lead',
    'booked',
    'attended',
    'plan',
    'completed',
    'returned',
    'lost',
  ];

  /// "3 days", "4 hours", "30 minutes".
  static String duration(int minutes) {
    final int m = minutes.abs();
    if (m >= 1440 && m % 1440 == 0) {
      return AutomationStrings.flowDays.counted(m ~/ 1440);
    }
    if (m >= 60 && m % 60 == 0) {
      return AutomationStrings.flowHours.counted(m ~/ 60);
    }
    return AutomationStrings.flowMinutes.counted(m);
  }

  /// A time of day from minutes after midnight ("10:00").
  static String clock(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  static String _named(List<EditorOption> all, String? id, String lang) {
    for (final EditorOption o in all) {
      if (o.id == id) {
        return o.nameIn(lang);
      }
    }
    return AutomationStrings.flowNone.tr();
  }

  static MessageTemplateEntity? template(List<MessageTemplateEntity> all, String? id) {
    for (final MessageTemplateEntity t in all) {
      if (t.id == id) {
        return t;
      }
    }
    return null;
  }

  /// The step's one line in plain words (ui-contract "Step card").
  static String summary(StepDraft s, FlowEditorData d, String lang) {
    String? t(String c) => s.text(c);
    int? n(String c) => s.number(c);
    switch (s.kind) {
      case 'message':
        final MessageTemplateEntity? m = template(
          d.templates,
          t(FlowStepsCols.templateId) ?? t(FlowStepsCols.sessionTemplateId),
        );
        return m == null ? AutomationStrings.flowSumMessageNone.tr() : '“${m.nameIn(lang)}”';
      case 'wait':
        final int minutes = n(FlowStepsCols.waitMinutes) ?? 0;
        final int? at = n(FlowStepsCols.waitAtMinute);
        final String base = switch (t(FlowStepsCols.waitKind)) {
          'until_time' => AutomationStrings.flowSumWaitUntilTime.tr(args: <String>[clock(at ?? 0)]),
          'until_event' => AutomationStrings.flowSumWaitUntilEvent.tr(
            args: <String>[
              event(t(FlowStepsCols.waitEvent)),
              duration(n(FlowStepsCols.waitMaxMinutes) ?? 10080),
            ],
          ),
          'relative_to_subject' =>
            (minutes < 0 ? AutomationStrings.flowSumWaitBefore : AutomationStrings.flowSumWaitAfter)
                .tr(args: <String>[duration(minutes)]),
          _ => AutomationStrings.flowSumWait.tr(args: <String>[duration(minutes)]),
        };
        return at != null && t(FlowStepsCols.waitKind) == 'duration'
            ? AutomationStrings.flowSumThenUntil.tr(args: <String>[base, clock(at)])
            : base;
      case 'branch':
        final Object? c = s[FlowStepsCols.condition];
        final bool any = c is Map && c.containsKey('any');
        final Object? rows = c is Map ? (c['all'] ?? c['any']) : null;
        final int count = rows is List ? rows.length : 0;
        return count == 0
            ? AutomationStrings.flowSumBranchEmpty.tr()
            : (any ? AutomationStrings.flowSumBranchAny : AutomationStrings.flowSumBranchAll).tr(
                args: <String>['$count'],
              );
      case 'tag':
        final String tag = _named(d.tags, t(FlowStepsCols.tagId), lang);
        final int? days = n(FlowStepsCols.tagDays);
        final String line =
            (t(FlowStepsCols.tagAction) == 'remove'
                    ? AutomationStrings.flowSumTagRemove
                    : AutomationStrings.flowSumTagAdd)
                .tr(args: <String>[tag]);
        return days == null
            ? line
            : AutomationStrings.flowSumForDays.counted(days, args: <String>[line, '$days']);
      case 'stage':
        return AutomationStrings.flowSumStage.tr(args: <String>[stage(t(FlowStepsCols.stage))]);
      case 'task':
        return AutomationStrings.flowSumTask.tr(
          args: <String>[
            (lang == 'ar' ? t(FlowStepsCols.taskTitleAr) ?? t(FlowStepsCols.taskTitleEn) : null) ??
                t(FlowStepsCols.taskTitleEn) ??
                t(FlowStepsCols.taskTitleAr) ??
                AutomationStrings.flowNone.tr(),
          ],
        );
      case 'notify':
        return AutomationStrings.flowSumNotify.tr(
          args: <String>[_named(d.roles, t(FlowStepsCols.notifyRoleId), lang)],
        );
      case 'split':
        final int a = n(FlowStepsCols.splitPercent) ?? 50;
        return AutomationStrings.flowSumSplit.tr(args: <String>['$a', '${100 - a}']);
      case 'goto_flow':
        return AutomationStrings.flowSumGoto.tr(
          args: <String>[_named(d.flows, t(FlowStepsCols.targetFlowId), lang)],
        );
      default:
        return AutomationStrings.flowSumEnd.tr();
    }
  }

  /// "WhatsApp automatic → by hand → call task · not after 14 days".
  static String? methodLine(StepDraft s) {
    if (s.kind != 'message') {
      return null;
    }
    final String chain = <String?>[
      s.text(FlowStepsCols.method),
      s.text(FlowStepsCols.fallback1),
      s.text(FlowStepsCols.fallback2),
    ].whereType<String>().map(method).join(' → ');
    final int? notAfter = s.number(FlowStepsCols.notAfterMinutes);
    return notAfter == null
        ? chain
        : '$chain · ${AutomationStrings.flowSumNotAfter.tr(args: <String>[duration(notAfter)])}';
  }

  static String problem(FlowCheckCode c) => switch (c) {
    FlowCheckCode.malformed => AutomationStrings.problemMalformed,
    FlowCheckCode.methodNotReady => AutomationStrings.problemMethodNotReady,
    FlowCheckCode.loop => AutomationStrings.problemLoop,
    FlowCheckCode.marketingInCare => AutomationStrings.problemMarketingInCare,
    FlowCheckCode.noGoal => AutomationStrings.problemNoGoal,
    FlowCheckCode.noReplyStop => AutomationStrings.problemNoReplyStop,
    FlowCheckCode.afterFreeWindow => AutomationStrings.problemAfterFreeWindow,
    FlowCheckCode.variableNoFallback => AutomationStrings.problemVariableNoFallback,
    FlowCheckCode.manualRepliesElsewhere => AutomationStrings.problemManualRepliesElsewhere,
    FlowCheckCode.careNotFromTreatment => AutomationStrings.problemCareNotFromTreatment,
    FlowCheckCode.overWeeklyCap => AutomationStrings.problemOverWeeklyCap,
  }.tr();

  /// A server problem code of `activation_problem`.
  static String problemCode(String code) {
    for (final FlowCheckCode c in FlowCheckCode.values) {
      if (c.code == code) {
        return problem(c);
      }
    }
    return AutomationStrings.problemMalformed.tr();
  }

  /// Why a run ended, or why a send was skipped, expired or failed.
  static String reason(String? code) => switch (code) {
    'goal' || 'goal_reached' => AutomationStrings.flowEndGoal,
    'end' || 'ended' => AutomationStrings.flowEndEnded,
    'member' || 'stopped' => AutomationStrings.flowEndStopped,
    'handed_over' => AutomationStrings.flowEndHandedOver,
    'merged' => AutomationStrings.flowEndMerged,
    'goto_flow' => AutomationStrings.flowEndGoto,
    'care_first' => AutomationStrings.flowSkipCareFirst,
    'lower_priority' => AutomationStrings.flowSkipLowerPriority,
    'test_stopped' || 'test_replaced' => AutomationStrings.flowEndTestStopped,
    'do_not_message' => AutomationStrings.flowSkipDoNotMessage,
    'quiet_hours' => AutomationStrings.flowSkipQuietHours,
    'weekly_cap' => AutomationStrings.flowSkipWeeklyCap,
    'spend_cap' => AutomationStrings.flowSkipSpendCap,
    'expired_24h' => AutomationStrings.flowSkipLate,
    'not_after' => AutomationStrings.flowSkipNotAfter,
    'no_phone' => AutomationStrings.flowSkipNoPhone,
    'no_whatsapp' => AutomationStrings.flowSkipNoWhatsapp,
    'not_ready' => AutomationStrings.flowSkipNotReady,
    'window_closed' => AutomationStrings.flowSkipWindowClosed,
    'meta_opt_out' => AutomationStrings.flowSkipOptOut,
    'marketing_limit' => AutomationStrings.flowSkipMarketingLimit,
    'test_only' => AutomationStrings.flowSkipTestOnly,
    'run_ended' => AutomationStrings.flowSkipRunEnded,
    'paused' => AutomationStrings.flowSkipPaused,
    _ when code?.startsWith('replaced') ?? false => AutomationStrings.flowEndReplaced,
    _ when code?.startsWith('meta_') ?? false => AutomationStrings.flowSkipMeta,
    _ => AutomationStrings.flowSkipOther,
  }.tr();

  /// A "would do" line of a test run.
  static String would(String? code) => switch (code) {
    'tag_add' => AutomationStrings.flowWouldTagAdd,
    'tag_remove' => AutomationStrings.flowWouldTagRemove,
    'stage' => AutomationStrings.flowWouldStage,
    'task' || 'call_task' => AutomationStrings.flowWouldTask,
    'notify' => AutomationStrings.flowWouldNotify,
    'manual_message' => AutomationStrings.flowWouldManual,
    'goto_flow' => AutomationStrings.flowWouldGoto,
    _ => AutomationStrings.flowWouldOther,
  }.tr();
}
