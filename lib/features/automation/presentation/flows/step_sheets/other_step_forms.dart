import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_fields.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// The small forms of tag, stage, task, notify, A/B split and go-to-flow steps (ui-contract "Step editors").
/// An end step has nothing to set.
class OtherStepForm extends StatelessWidget {
  const OtherStepForm({
    required this.step,
    required this.data,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final StepDraft step;
  final FlowEditorData data;
  final ValueChanged<StepDraft> onChanged;
  final bool enabled;

  void _set(String col, Object? v) {
    if (enabled) {
      onChanged(step.withField(col, v));
    }
  }

  String? _text(String v) => v.trim().isEmpty ? null : v.trim();

  @override
  Widget build(BuildContext context) {
    final List<Widget> fields = switch (step.kind) {
      'tag' => <Widget>[
        OptionSelect(
          label: AutomationStrings.flowTag.tr(),
          help: AutomationStrings.flowTagHelp.tr(),
          options: data.tags,
          value: step.text(FlowStepsCols.tagId),
          enabled: enabled,
          onChanged: (String? id) => _set(FlowStepsCols.tagId, id),
        ),
        AppSegmented<String>(
          label: AutomationStrings.flowTagAction.tr(),
          help: AutomationStrings.flowTagActionHelp.tr(),
          value: step.text(FlowStepsCols.tagAction) ?? 'add',
          onChanged: (String a) => _set(FlowStepsCols.tagAction, a),
          segments: <AppSegment<String>>[
            AppSegment<String>(value: 'add', label: AutomationStrings.flowTagAdd.tr()),
            AppSegment<String>(value: 'remove', label: AutomationStrings.flowTagRemove.tr()),
          ],
        ),
        if (step.text(FlowStepsCols.tagAction) != 'remove')
          StepTextField(
            key: ValueKey<String>('tag_days_${step.id}'),
            label: AutomationStrings.flowTagDays.tr(),
            help: AutomationStrings.flowTagDaysHelp.tr(),
            value: step.number(FlowStepsCols.tagDays)?.toString(),
            number: true,
            enabled: enabled,
            onChanged: (String v) => _set(FlowStepsCols.tagDays, int.tryParse(v.trim())),
          ),
      ],
      'stage' => <Widget>[
        AppSelect<String>(
          label: AutomationStrings.flowStage.tr(),
          help: AutomationStrings.flowStageHelp.tr(),
          items: FlowLabels.stages,
          labelOf: FlowLabels.stage,
          value: step.text(FlowStepsCols.stage),
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String s) => _set(FlowStepsCols.stage, s),
        ),
      ],
      'task' => <Widget>[
        StepTextField(
          key: ValueKey<String>('task_en_${step.id}'),
          label: AutomationStrings.flowTaskTitleEn.tr(),
          help: AutomationStrings.flowTaskTitleHelp.tr(),
          value: step.text(FlowStepsCols.taskTitleEn),
          maxLength: 120,
          ltr: true,
          enabled: enabled,
          onChanged: (String v) => _set(FlowStepsCols.taskTitleEn, _text(v)),
        ),
        StepTextField(
          key: ValueKey<String>('task_ar_${step.id}'),
          label: AutomationStrings.flowTaskTitleAr.tr(),
          help: AutomationStrings.flowTaskTitleHelp.tr(),
          value: step.text(FlowStepsCols.taskTitleAr),
          maxLength: 120,
          enabled: enabled,
          onChanged: (String v) => _set(FlowStepsCols.taskTitleAr, _text(v)),
        ),
        OptionSelect(
          label: AutomationStrings.flowTaskRole.tr(),
          help: AutomationStrings.flowTaskRoleHelp.tr(),
          options: data.roles,
          value: step.text(FlowStepsCols.taskRoleId),
          noneLabel: AutomationStrings.flowAnyRole.tr(),
          enabled: enabled,
          onChanged: (String? id) => _set(FlowStepsCols.taskRoleId, id),
        ),
      ],
      'notify' => <Widget>[
        OptionSelect(
          label: AutomationStrings.flowNotifyRole.tr(),
          help: AutomationStrings.flowNotifyRoleHelp.tr(),
          options: data.roles,
          value: step.text(FlowStepsCols.notifyRoleId),
          enabled: enabled,
          onChanged: (String? id) => _set(FlowStepsCols.notifyRoleId, id),
        ),
        StepTextField(
          key: ValueKey<String>('notify_en_${step.id}'),
          label: AutomationStrings.flowNotifyTextEn.tr(),
          help: AutomationStrings.flowNotifyTextHelp.tr(),
          value: step.text(FlowStepsCols.notifyTextEn),
          maxLength: 300,
          multiline: true,
          ltr: true,
          enabled: enabled,
          onChanged: (String v) => _set(FlowStepsCols.notifyTextEn, _text(v)),
        ),
        StepTextField(
          key: ValueKey<String>('notify_ar_${step.id}'),
          label: AutomationStrings.flowNotifyTextAr.tr(),
          help: AutomationStrings.flowNotifyTextHelp.tr(),
          value: step.text(FlowStepsCols.notifyTextAr),
          maxLength: 300,
          multiline: true,
          enabled: enabled,
          onChanged: (String v) => _set(FlowStepsCols.notifyTextAr, _text(v)),
        ),
      ],
      'split' => <Widget>[
        StepTextField(
          key: ValueKey<String>('split_${step.id}'),
          label: AutomationStrings.flowSplitPercent.tr(),
          help: AutomationStrings.flowSplitPercentHelp.tr(),
          value: '${step.number(FlowStepsCols.splitPercent) ?? 50}',
          number: true,
          enabled: enabled,
          onChanged: (String v) {
            final int? p = int.tryParse(v.trim());
            _set(FlowStepsCols.splitPercent, p == null || p < 1 || p > 99 ? null : p);
          },
        ),
      ],
      'goto_flow' => <Widget>[
        OptionSelect(
          label: AutomationStrings.flowGotoTarget.tr(),
          help: AutomationStrings.flowGotoTargetHelp.tr(),
          options: data.flows,
          value: step.text(FlowStepsCols.targetFlowId),
          enabled: enabled,
          onChanged: (String? id) => _set(FlowStepsCols.targetFlowId, id),
        ),
      ],
      _ => const <Widget>[],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: fields,
    );
  }
}
