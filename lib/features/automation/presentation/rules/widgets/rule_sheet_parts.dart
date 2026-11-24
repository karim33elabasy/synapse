import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/catalogue/actions.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_action_form.dart';

/// The rule's names and descriptions in English and Arabic (at least one name).
class RuleNameFields extends StatelessWidget {
  const RuleNameFields({
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.enabled,
    required this.autofocus,
    required this.onNameChanged,
    this.nameError,
    super.key,
  });

  final TextEditingController nameEn;
  final TextEditingController nameAr;
  final TextEditingController descriptionEn;
  final TextEditingController descriptionAr;
  final bool enabled;
  final bool autofocus;
  final VoidCallback onNameChanged;
  final String? nameError;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSizes.s16,
    children: <Widget>[
      AppTextField(
        key: const ValueKey<String>('rule_name_en'),
        controller: nameEn,
        label: AutomationStrings.ruleNameEn.tr(),
        help: AutomationStrings.ruleNameHelp.tr(),
        errorText: nameError,
        maxLength: 120,
        enabled: enabled,
        autofocus: autofocus,
        ltr: true,
        onChanged: (_) => onNameChanged(),
      ),
      AppTextField(
        controller: nameAr,
        label: AutomationStrings.ruleNameAr.tr(),
        help: AutomationStrings.ruleNameHelp.tr(),
        maxLength: 120,
        enabled: enabled,
        onChanged: (_) => onNameChanged(),
      ),
      AppTextField(
        controller: descriptionEn,
        label: AutomationStrings.ruleDescriptionEn.tr(),
        help: AutomationStrings.ruleDescriptionHelp.tr(),
        kind: AppTextFieldKind.multiline,
        maxLength: 1000,
        enabled: enabled,
        ltr: true,
      ),
      AppTextField(
        controller: descriptionAr,
        label: AutomationStrings.ruleDescriptionAr.tr(),
        help: AutomationStrings.ruleDescriptionHelp.tr(),
        kind: AppTextFieldKind.multiline,
        maxLength: 1000,
        enabled: enabled,
      ),
    ],
  );
}

/// "Do this": one to five actions, each with its own form, and **Add an action**.
class RuleActionsSection extends StatelessWidget {
  const RuleActionsSection({
    required this.actions,
    required this.options,
    required this.eventKey,
    required this.enabled,
    required this.disabledReason,
    required this.onChanged,
    this.error,
    super.key,
  });

  final List<RuleAction> actions;
  final RuleOptions options;
  final String? eventKey;
  final bool enabled;

  /// Why the editor is off (no permission, saving).
  final String disabledReason;
  final ValueChanged<List<RuleAction>> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => AppSection(
    title: AutomationStrings.ruleActions.tr(),
    help: AutomationStrings.ruleActionsHelp.tr(),
    action: AppButton(
      key: const ValueKey<String>('rule_action_add'),
      label: AutomationStrings.ruleActionAdd.tr(),
      icon: AppIcons.add,
      variant: AppButtonVariant.secondary,
      onPressed: enabled && actions.length < RuleActions.maxPerRule
          ? () => onChanged(<RuleAction>[...actions, const RuleAction(type: 'tag')])
          : null,
      disabledReason: enabled ? AutomationStrings.ruleActionsFull.tr() : disabledReason,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        if (error != null) AppDescription(error!),
        for (final (int i, RuleAction a) in actions.indexed)
          RuleActionForm(
            key: ValueKey<String>('rule_action_${i}_${a.type}'),
            index: i,
            action: a,
            options: options,
            eventKey: eventKey,
            enabled: enabled,
            onChanged: (RuleAction x) => onChanged(<RuleAction>[...actions]..[i] = x),
            onRemove: () => onChanged(<RuleAction>[...actions]..removeAt(i)),
          ),
      ],
    ),
  );
}

/// The editor's buttons: Delete (an existing rule), Pause (an active one), Save, and Save and switch on (a rule
/// that is not on). Save keeps an active rule on.
class RuleSheetFooter extends StatelessWidget {
  const RuleSheetFooter({
    required this.exists,
    required this.active,
    required this.canManage,
    required this.busy,
    required this.ready,
    required this.why,
    required this.onDelete,
    required this.onPause,
    required this.onSave,
    super.key,
  });

  final bool exists;
  final bool active;
  final bool canManage;
  final bool busy;

  /// Everything is filled in and the member may save.
  final bool ready;

  /// Why Save is off.
  final String why;
  final VoidCallback onDelete;
  final VoidCallback onPause;
  final ValueChanged<bool> onSave;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.end,
    spacing: AppSizes.s8,
    runSpacing: AppSizes.s8,
    children: <Widget>[
      if (exists && canManage)
        AppButton(
          key: const ValueKey<String>('rule_delete'),
          label: AutomationStrings.ruleDelete.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: busy ? null : onDelete,
          disabledReason: AutomationStrings.msgSaving.tr(),
        ),
      if (active && canManage)
        AppButton(
          key: const ValueKey<String>('rule_pause'),
          label: AutomationStrings.rulePause.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: busy ? null : onPause,
          disabledReason: AutomationStrings.msgSaving.tr(),
        ),
      AppButton(
        key: const ValueKey<String>('rule_save'),
        label: AutomationStrings.ruleSave.tr(),
        variant: active ? AppButtonVariant.primary : AppButtonVariant.secondary,
        isLoading: busy,
        onPressed: ready ? () => onSave(active) : null,
        disabledReason: why,
      ),
      if (!active)
        AppButton(
          key: const ValueKey<String>('rule_activate'),
          label: AutomationStrings.ruleActivate.tr(),
          onPressed: ready ? () => onSave(true) : null,
          disabledReason: why,
        ),
    ],
  );
}
