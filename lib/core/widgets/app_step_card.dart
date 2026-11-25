import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// The kinds a step card shows: the trigger at the top of a flow, then the step kinds of `flow_steps.kind`.
enum AppStepKind {
  start,
  message,
  wait,
  branch,
  tag,
  stage,
  task,
  notify,
  split,
  gotoFlow,
  end;

  static AppStepKind fromCode(String? code) => switch (code) {
    'message' => message,
    'wait' => wait,
    'branch' => branch,
    'tag' => tag,
    'stage' => stage,
    'task' => task,
    'notify' => notify,
    'split' => split,
    'goto_flow' => gotoFlow,
    'end' => end,
    _ => start,
  };

  /// The kind word, already translated (the catalogue's step names; the trigger is "Starts when").
  String get word => switch (this) {
    start => AutomationStrings.stepStartsWhen.tr(),
    message => AutomationHelpStrings.stepMessageName.tr(),
    wait => AutomationHelpStrings.stepWaitName.tr(),
    branch => AutomationHelpStrings.stepBranchName.tr(),
    tag => AutomationHelpStrings.stepTagName.tr(),
    stage => AutomationHelpStrings.stepStageName.tr(),
    task => AutomationHelpStrings.stepTaskName.tr(),
    notify => AutomationHelpStrings.stepNotifyName.tr(),
    split => AutomationHelpStrings.stepSplitName.tr(),
    gotoFlow => AutomationHelpStrings.stepGotoFlowName.tr(),
    end => AutomationHelpStrings.stepEndName.tr(),
  };

  IconData get icon => switch (this) {
    start => AppIcons.stepStart,
    message => AppIcons.stepMessage,
    wait => AppIcons.stepWait,
    branch => AppIcons.stepBranch,
    tag => AppIcons.tag,
    stage => AppIcons.stepStage,
    task => AppIcons.stepTask,
    notify => AppIcons.stepNotify,
    split => AppIcons.stepSplit,
    gotoFlow => AppIcons.stepGoto,
    end => AppIcons.stepEnd,
  };
}

/// What the coach says about a step: nothing, something to consider, or something that must be fixed.
enum AppStepProblem { none, warn, block }

/// One step of a flow in the editor (ui-contract.md "Step card"): number, icon and kind word, a one-line summary in
/// plain words, chips (method, template status), an optional muted detail line, and the coach's mark as a coloured
/// start edge plus a word for screen readers. Enter or a click opens the step; Move up / Move down reorder it from
/// the keyboard; the drag handle shows where a mouse can grab it.
class AppStepCard extends StatelessWidget {
  const AppStepCard({
    required this.number,
    required this.kind,
    required this.summary,
    this.detail,
    this.chips = const <Widget>[],
    this.problem = AppStepProblem.none,
    this.selected = false,
    this.onPressed,
    this.onMoveUp,
    this.onMoveDown,
    this.showDragHandle = true,
    super.key,
  });

  final int number;
  final AppStepKind kind;
  final String summary;
  final String? detail;
  final List<Widget> chips;
  final AppStepProblem problem;
  final bool selected;
  final VoidCallback? onPressed;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Color? edge = switch (problem) {
      AppStepProblem.block => c.danger,
      AppStepProblem.warn => c.warning,
      AppStepProblem.none => null,
    };
    final (Color iconFg, Color iconBg) = switch (kind) {
      AppStepKind.start => (c.care, c.careSoft),
      AppStepKind.task => (c.warning, c.warningSoft),
      AppStepKind.end => (c.textSecondary, c.surfaceSunken),
      _ => (c.primary, c.primarySoft),
    };
    final String problemWord = switch (problem) {
      AppStepProblem.block => AutomationStrings.stepMustFix.tr(),
      AppStepProblem.warn => AutomationStrings.stepToConsider.tr(),
      AppStepProblem.none => '',
    };
    final String numberLabel = AutomationStrings.stepNumber.tr(args: <String>['$number']);
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rMd,
      semanticLabel: <String>[
        numberLabel,
        kind.word,
        summary,
        ?detail,
        if (problemWord.isNotEmpty) problemWord,
      ].join('. '),
      builder: (BuildContext context, PressState state) {
        final Color bg = selected
            ? c.primarySoft
            : state.hovered
            ? c.surfaceSunken
            : c.glassFill;
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            child: Container(
              decoration: edge == null
                  ? null
                  : BoxDecoration(
                      border: BorderDirectional(start: BorderSide(color: edge, width: 3)),
                    ),
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.s12,
                AppSizes.s8 + AppSizes.s2,
                AppSizes.s8,
                AppSizes.s8 + AppSizes.s2,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: AppSizes.s24,
                    height: AppSizes.s24,
                    alignment: AlignmentDirectional.center,
                    decoration: BoxDecoration(color: c.surfaceSunken, shape: BoxShape.circle),
                    child: Text(
                      '$number',
                      semanticsLabel: '',
                      textDirection: ui.TextDirection.ltr,
                      style: t.caption.copyWith(
                        color: c.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSizes.s8 + AppSizes.s2),
                  Container(
                    width: AppSizes.s32,
                    height: AppSizes.s32,
                    alignment: AlignmentDirectional.center,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(AppSizes.rMd),
                    ),
                    child: Icon(kind.icon, size: AppSizes.s16, color: iconFg),
                  ),
                  const SizedBox(width: AppSizes.s8 + AppSizes.s2),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            kind.word,
                            style: t.caption.copyWith(
                              color: c.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(summary, style: t.label.copyWith(color: c.textPrimary)),
                          if (detail != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: AppSizes.s2),
                              child: Text(detail!, style: t.caption.copyWith(color: c.textMuted)),
                            ),
                          if (chips.isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
                              child: Wrap(
                                spacing: AppSizes.s4 + AppSizes.s2,
                                runSpacing: AppSizes.s4,
                                children: chips,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (onMoveUp != null || onMoveDown != null) ...<Widget>[
                    AppIconButton(
                      icon: AppIcons.moveUp,
                      tooltip: AutomationStrings.stepMoveUp.tr(),
                      onPressed: onMoveUp,
                    ),
                    AppIconButton(
                      icon: AppIcons.moveDown,
                      tooltip: AutomationStrings.stepMoveDown.tr(),
                      onPressed: onMoveDown,
                    ),
                  ],
                  if (showDragHandle)
                    Tooltip(
                      message: AutomationStrings.stepDrag.tr(),
                      child: Icon(
                        AppIcons.dragHandle,
                        size: AppSizes.iconDesktop,
                        color: c.borderControl,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
