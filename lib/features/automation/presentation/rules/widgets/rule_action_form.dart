import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/automation/domain/catalogue/actions.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_fields.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_labels.dart';
import 'package:synapse/features/automation/presentation/widgets/condition_tree_editor.dart';

/// One action of a rule (ui-contract "Rules": up to five): what it does, with its explanation, and its fields.
class RuleActionForm extends StatelessWidget {
  const RuleActionForm({
    required this.index,
    required this.action,
    required this.options,
    required this.eventKey,
    required this.onChanged,
    required this.onRemove,
    required this.enabled,
    super.key,
  });

  final int index;
  final RuleAction action;
  final RuleOptions options;
  final String? eventKey;
  final ValueChanged<RuleAction> onChanged;
  final VoidCallback onRemove;
  final bool enabled;

  void _set(String key, Object? v) {
    if (enabled) {
      onChanged(action.withParam(key, v));
    }
  }

  static String? _text(String v) => v.trim().isEmpty ? null : v.trim();

  Widget _text2(String key, String label, String help, {bool ltr = false, int max = 120}) =>
      StepTextField(
        key: ValueKey<String>('rule_action_${index}_${action.type}_$key'),
        label: label,
        help: help,
        value: action.text(key),
        maxLength: max,
        ltr: ltr,
        multiline: max > 120,
        enabled: enabled,
        onChanged: (String v) => _set(key, _text(v)),
      );

  List<Widget> _fields(BuildContext context) {
    final String lang = context.locale.languageCode;
    OptionSelect pick(
      String key,
      String label,
      String help,
      List<EditorOption> all, {
      String? none,
    }) => OptionSelect(
      label: label,
      help: help,
      options: all,
      value: action.text(key),
      noneLabel: none,
      enabled: enabled,
      onChanged: (String? id) => _set(key, id),
    );
    return switch (action.type) {
      'tag' || 'untag' => <Widget>[
        pick(
          'tag_id',
          AutomationStrings.flowTag.tr(),
          AutomationStrings.flowTagHelp.tr(),
          options.tags,
        ),
        if (action.type == 'tag')
          StepTextField(
            key: ValueKey<String>('rule_action_${index}_days'),
            label: AutomationStrings.flowTagDays.tr(),
            help: AutomationStrings.flowTagDaysHelp.tr(),
            value: action.number('days')?.toString(),
            number: true,
            enabled: enabled,
            onChanged: (String v) => _set('days', int.tryParse(v.trim())),
          ),
      ],
      'enter_flow' || 'leave_flow' => <Widget>[
        AppSelect<String>(
          label: AutomationStrings.ruleFlow.tr(),
          help: AutomationStrings.ruleFlowHelp.tr(),
          items: <String>[for (final EditorOption f in options.flows) f.id],
          labelOf: (String id) {
            final EditorOption? f = options.flows.where((EditorOption x) => x.id == id).firstOrNull;
            return f == null ? id : RuleLabels.flow(f, lang);
          },
          value: action.text('flow_id'),
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String id) => _set('flow_id', id),
        ),
      ],
      'set_score' => <Widget>[
        AppSelect<String>(
          label: AutomationStrings.ruleGrade.tr(),
          help: AutomationStrings.ruleGradeHelp.tr(),
          items: RuleRules.grades,
          labelOf: ConditionTreeEditor.codeWord,
          value: action.text('grade'),
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String g) => _set('grade', g),
        ),
      ],
      'journey' => <Widget>[
        pick(
          'item_id',
          AutomationStrings.ruleJourneyItem.tr(),
          AutomationStrings.ruleJourneyItemHelp.tr(),
          <EditorOption>[
            for (final EditorOption i in options.items)
              if (i.detail == 'service') i,
          ],
          none: RuleRules.isTreatment(eventKey)
              ? AutomationStrings.ruleJourneyFromEvent.tr()
              : null,
        ),
        AppSelect<String>(
          label: AutomationStrings.flowStage.tr(),
          help: AutomationStrings.flowStageHelp.tr(),
          items: FlowLabels.stages,
          labelOf: FlowLabels.stage,
          value: action.text('stage') ?? 'plan',
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String s) => _set('stage', s),
        ),
      ],
      'task' => <Widget>[
        _text2(
          'title_en',
          AutomationStrings.flowTaskTitleEn.tr(),
          AutomationStrings.flowTaskTitleHelp.tr(),
          ltr: true,
        ),
        _text2(
          'title_ar',
          AutomationStrings.flowTaskTitleAr.tr(),
          AutomationStrings.flowTaskTitleHelp.tr(),
        ),
        pick(
          'role_id',
          AutomationStrings.flowTaskRole.tr(),
          AutomationStrings.flowTaskRoleHelp.tr(),
          options.roles,
          none: AutomationStrings.flowAnyRole.tr(),
        ),
      ],
      'notify' => <Widget>[
        pick(
          'role_id',
          AutomationStrings.flowNotifyRole.tr(),
          AutomationStrings.flowNotifyRoleHelp.tr(),
          options.roles,
          none: AutomationStrings.ruleNobody.tr(),
        ),
        pick(
          'member_id',
          AutomationStrings.ruleNotifyMember.tr(),
          AutomationStrings.ruleNotifyMemberHelp.tr(),
          options.members,
          none: AutomationStrings.ruleNobody.tr(),
        ),
        _text2(
          'text_en',
          AutomationStrings.flowNotifyTextEn.tr(),
          AutomationStrings.flowNotifyTextHelp.tr(),
          ltr: true,
          max: 300,
        ),
        _text2(
          'text_ar',
          AutomationStrings.flowNotifyTextAr.tr(),
          AutomationStrings.flowNotifyTextHelp.tr(),
          max: 300,
        ),
      ],
      _ => const <Widget>[],
    };
  }

  @override
  Widget build(BuildContext context) {
    final CatalogueEntry? e = RuleActions.byKey(action.type);
    final bool complete = RuleRules.actionComplete(action, eventKey: eventKey);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: AppSelect<String>(
                  key: ValueKey<String>('rule_action_type_$index'),
                  label: AutomationStrings.ruleActionType.tr(args: <String>['${index + 1}']),
                  help: AutomationStrings.ruleActionTypeHelp.tr(),
                  items: <String>[for (final CatalogueEntry a in RuleActions.all) a.key],
                  labelOf: (String k) => RuleActions.byKey(k)?.name.tr() ?? k,
                  value: action.type,
                  placeholder: AutomationStrings.flowChoose.tr(),
                  onChanged: (String k) {
                    if (enabled && k != action.type) {
                      onChanged(RuleAction(type: k));
                    }
                  },
                ),
              ),
              AppIconButton(
                icon: AppIcons.close,
                tooltip: AutomationStrings.ruleActionRemove.tr(),
                onPressed: enabled ? onRemove : null,
              ),
            ],
          ),
          if (e != null) AppDescription(e.description.tr()),
          ..._fields(context),
          if (!complete)
            Text(
              AutomationStrings.ruleActionIncomplete.tr(),
              style: context.type.caption.copyWith(color: context.colors.warning),
            ),
        ],
      ),
    );
  }
}
