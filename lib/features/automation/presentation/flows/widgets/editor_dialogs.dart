import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/steps.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// The flow editor's questions: which step to add, the priority at activation, the refused activation, the
/// emergency stop's reason, and where people of an older version go.
abstract final class EditorDialogs {
  /// The kind of a new step; steps that end the flow only at the end of a lane.
  static Future<String?> stepKind(BuildContext context, {required bool allowTerminal}) =>
      showAppDialog<String>(
        context,
        builder: (BuildContext ctx) => AppDialog(
          title: AutomationStrings.flowAddStepTitle.tr(),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final CatalogueEntry e in FlowStepKinds.all)
                  if (allowTerminal || !StepDraft.terminal.contains(e.key))
                    Row(
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        SizedBox(
                          width: AppSizes.sheetNarrow / 3,
                          child: AppButton(
                            key: ValueKey<String>('add_${e.key}'),
                            label: e.name.tr(),
                            icon: AppStepKind.fromCode(e.key).icon,
                            variant: AppButtonVariant.secondary,
                            expand: true,
                            onPressed: () => Navigator.of(ctx).pop(e.key),
                          ),
                        ),
                        Expanded(child: AppDescription(e.description.tr())),
                      ],
                    ),
              ],
            ),
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      );

  /// Activate asks for the priority once while it is still the default (ui-contract "Settings"); null cancels.
  static Future<int?> priority(BuildContext context, int current) {
    int value = current;
    return showAppDialog<int>(
      context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AppDialog(
          title: AutomationStrings.flowActivateTitle.tr(),
          body: AppSelect<int>(
            label: AutomationStrings.flowPriority.tr(),
            description: AutomationStrings.flowPriorityTip.tr(),
            help: AutomationStrings.flowPriorityHelp.tr(),
            items: <int>[for (int i = 10; i >= 1; i--) i],
            labelOf: (int p) => '$p',
            value: value,
            placeholder: '${FlowRules.defaultPriority}',
            onChanged: (int p) => set(() => value = p),
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            AppButton(
              key: const ValueKey<String>('activate_confirm'),
              label: AutomationStrings.flowActivate.tr(),
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(value),
            ),
          ],
        ),
      ),
    );
  }

  /// The blocking problems that keep the flow from being activated.
  static Future<void> refused(
    BuildContext context,
    List<FlowProblem> problems,
    Map<String, int> numbers,
  ) => showAppDialog<void>(
    context,
    builder: (BuildContext ctx) => AppDialog(
      title: AutomationStrings.flowRefusedTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          for (final FlowProblem p in problems)
            if (p.severity == CheckSeverity.block) AppDescription(line(p, numbers)),
        ],
      ),
      actions: <Widget>[
        AppButton(label: CommonStrings.close.tr(), onPressed: () => Navigator.of(ctx).pop()),
      ],
    ),
  );

  /// "Step 3: The message has no way to be sent." or the flow-wide sentence.
  static String line(FlowProblem p, Map<String, int> numbers) {
    final int? n = p.stepId == null ? null : numbers[p.stepId];
    final String text = FlowLabels.problem(p.code);
    return n == null ? text : AutomationStrings.flowProblemAtStep.tr(args: <String>['$n', text]);
  }

  /// The flow's emergency stop: names the flow and how many people are inside; returns the reason.
  static Future<String?> emergencyStop(
    BuildContext context, {
    required String flow,
    required int inside,
  }) => showAppReasonDialog(
    context,
    title: AutomationStrings.flowStopTitle.tr(args: <String>[flow]),
    body: AutomationStrings.flowStopBody.counted(inside),
    presets: <String>[
      AutomationStrings.flowStopReasonWrong.tr(),
      AutomationStrings.flowStopReasonComplaint.tr(),
      AutomationStrings.flowStopReasonCheck.tr(),
    ],
    confirmLabel: AutomationStrings.flowStop.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
    typedLabel: AutomationStrings.flowStopTyped.tr(),
  );

  /// "Stop for this person": names the person and the flow; returns the reason the audit log keeps.
  static Future<String?> stopPerson(
    BuildContext context, {
    required String person,
    required String flow,
  }) => showAppReasonDialog(
    context,
    title: AutomationStrings.flowStopPersonTitle.tr(args: <String>[person, flow]),
    body: AutomationStrings.flowStopPersonBody.tr(),
    presets: <String>[
      AutomationStrings.flowStopPersonAsked.tr(),
      AutomationStrings.flowStopPersonBooked.tr(),
      AutomationStrings.flowStopReasonWrong.tr(),
    ],
    confirmLabel: AutomationStrings.flowStopPerson.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
    typedLabel: AutomationStrings.flowStopTyped.tr(),
  );

  /// "Move people to vN": for each step of the older version, the step of the live version they go to (the same
  /// key by default); people on a step left empty stay where they are. Returns old key → new key.
  static Future<Map<String, String>?> movePeople(
    BuildContext context, {
    required FlowEditorData data,
    required int toNumber,
  }) {
    final String lang = Localizations.localeOf(context).languageCode;
    final List<StepDraft> live = data.liveGraph.ordered();
    final Map<String, int> liveNo = data.liveGraph.numbers();
    final Map<String, String> map = <String, String>{
      for (final StepDraft s in data.olderGraph.ordered())
        if (live.any((StepDraft x) => x.key == s.key)) s.key: s.key,
    };
    const String stay = '';
    String word(StepDraft s, Map<String, int> n, FlowGraph g) =>
        '${n[s.id] ?? ''}. ${AppStepKind.fromCode(s.kind).word} · ${FlowLabels.summary(s, data, lang)}';
    return showAppDialog<Map<String, String>>(
      context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AppDialog(
          title: AutomationStrings.flowMoveTitle.tr(args: <String>['$toNumber']),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s12,
              children: <Widget>[
                AppDescription(AutomationStrings.flowMoveDesc.tr()),
                for (final StepDraft old in data.olderGraph.ordered())
                  if (old.kind == 'wait' || old.kind == 'message' || old.kind == 'task')
                    AppSelect<String>(
                      label: word(old, data.olderGraph.numbers(), data.olderGraph),
                      help: AutomationStrings.flowMoveStepHelp.tr(),
                      items: <String>[stay, for (final StepDraft s in live) s.key],
                      labelOf: (String k) => k == stay
                          ? AutomationStrings.flowMoveStay.tr()
                          : word(
                              live.firstWhere((StepDraft s) => s.key == k),
                              liveNo,
                              data.liveGraph,
                            ),
                      value: map[old.key] ?? stay,
                      placeholder: AutomationStrings.flowMoveStay.tr(),
                      onChanged: (String k) =>
                          set(() => k == stay ? map.remove(old.key) : map[old.key] = k),
                    ),
              ],
            ),
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            AppButton(
              key: const ValueKey<String>('move_confirm'),
              label: AutomationStrings.flowMove.tr(args: <String>['$toNumber']),
              onPressed: map.isEmpty ? null : () => Navigator.of(ctx).pop(map),
              disabledReason: AutomationStrings.flowMoveNone.tr(),
            ),
          ],
        ),
      ),
    );
  }
}
