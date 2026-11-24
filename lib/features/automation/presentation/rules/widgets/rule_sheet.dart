import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/presentation/rules/manager/rules_cubit.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/backfill_dialog.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_event_field.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_labels.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_preview_box.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_sheet_parts.dart';
import 'package:synapse/features/automation/presentation/widgets/condition_tree_editor.dart';

/// The rule editor (ui-contract "Rules", `AppSideSheet` 560): names, the event (and its service or diagnosis), the
/// conditions, one to five actions, the priority, **How many would this affect?**, then Save or Save and switch on.
/// A new rule when [rule] is null. Saving works offline; the server checks a rule switched on when it arrives.
class RuleSheet extends StatefulWidget {
  const RuleSheet({this.rule, this.eventKey, this.itemId, super.key});

  final RuleEntity? rule;

  /// A new rule prefilled from **Link to a flow** of the next-steps report: the event and its service or diagnosis.
  final String? eventKey;
  final String? itemId;

  @override
  State<RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<RuleSheet> {
  late final RuleEntity? _r = widget.rule;
  late final TextEditingController _nameEn = TextEditingController(text: _r?.nameEn ?? '');
  late final TextEditingController _nameAr = TextEditingController(text: _r?.nameAr ?? '');
  late final TextEditingController _descEn = TextEditingController(text: _r?.descriptionEn ?? '');
  late final TextEditingController _descAr = TextEditingController(text: _r?.descriptionAr ?? '');
  late String? _event = _r?.eventKey ?? widget.eventKey;
  late String? _item = _r?.eventItemId ?? widget.itemId;
  late Map<String, Object?> _conditions = _r?.conditions ?? <String, Object?>{'all': <Object?>[]};
  late List<RuleAction> _actions =
      _r?.actions ?? const <RuleAction>[RuleAction(type: 'enter_flow')];
  late int _priority = _r?.priority ?? RuleRules.defaultPriority;
  bool _busy = false;
  bool _counting = false;
  Failure? _error;
  EntryPreview? _preview;
  String? _previewError;

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _nameEn,
      _nameAr,
      _descEn,
      _descAr,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  SaveRuleParams _params({required bool activate, int? backfillDays}) => SaveRuleParams(
    id: _r?.id,
    nameEn: _nameEn.text,
    nameAr: _nameAr.text,
    descriptionEn: _descEn.text,
    descriptionAr: _descAr.text,
    eventKey: _event,
    eventItemId: _item,
    conditions: _conditions,
    actions: _actions,
    priority: _priority,
    activate: activate,
    backfillDays: backfillDays,
  );

  Future<void> _save({required bool activate}) async {
    // Decision 10: switching on a service or diagnosis rule asks about the earlier patients first (default No).
    final BackfillAnswer? answer = activate && _r?.state != RuleState.active
        ? await askBackfill(
            context,
            cubit: context.read<RulesCubit>(),
            eventKey: _event,
            itemId: _item,
            rule: _r,
          )
        : const BackfillAnswer(null);
    if (answer == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final Either<Failure, String> r = await context.read<RulesCubit>().save(
      _params(activate: activate, backfillDays: answer.days),
    );
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _error = f;
      }),
      (_) => _done(
        null,
        answer.days != null
            ? AutomationStrings.ruleActivatedBackfill
            : (activate ? AutomationStrings.ruleActivated : AutomationStrings.ruleSaved),
      ),
    );
  }

  Future<void> _pause() async {
    final RuleEntity? r = _r;
    if (r == null) {
      return;
    }
    _done(
      await context.read<RulesCubit>().setState(r, RuleState.paused),
      AutomationStrings.rulePaused,
    );
  }

  /// Tells the outcome; closes the editor when it worked.
  void _done(Failure? f, String okKey) {
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f?.messageKey.tr() ?? okKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete() async {
    final RuleEntity? r = _r;
    if (r == null) {
      return;
    }
    final bool yes = await showAppConfirm(
      context,
      title: AutomationStrings.ruleDeleteConfirm.tr(
        args: <String>[r.nameIn(context.locale.languageCode)],
      ),
      confirmLabel: AutomationStrings.ruleDelete.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (!yes || !mounted) {
      return;
    }
    _done(await context.read<RulesCubit>().delete(r), AutomationStrings.ruleDeleted);
  }

  Future<void> _count() async {
    setState(() => _counting = true);
    final Either<Failure, EntryPreview> r = await context.read<RulesCubit>().preview(
      RulePreviewParams(conditions: _conditions, ruleId: _r?.id),
    );
    if (mounted) {
      setState(() {
        _counting = false;
        _preview = r.fold((_) => null, (EntryPreview p) => p);
        _previewError = r.fold((Failure f) => f.messageKey.tr(), (_) => null);
      });
    }
  }

  String? _errorFor(String field) {
    final Failure? f = _error;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final RulesCubit cubit = context.read<RulesCubit>();
    final RulesState s = context.watch<RulesCubit>().state;
    final bool on = cubit.canManage && !_busy;
    final bool active = _r?.state == RuleState.active;
    final bool complete = RuleRules.validate(_params(activate: false)) == null;
    final String why = !cubit.canManage
        ? AutomationStrings.msgNoPermission.tr()
        : (_busy ? AutomationStrings.msgSaving.tr() : AutomationStrings.ruleFixFirst.tr());
    return AppSideSheet(
      title: (_r == null ? AutomationStrings.ruleNew : AutomationStrings.ruleEdit).tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: RuleSheetFooter(
        exists: _r != null,
        active: active,
        canManage: cubit.canManage,
        busy: _busy,
        ready: on && complete,
        why: why,
        onDelete: () => unawaited(_delete()),
        onPause: () => unawaited(_pause()),
        onSave: (bool activate) => unawaited(_save(activate: activate)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (_r?.activationProblem != null)
            AppDescription(RuleLabels.problem(_r!.activationProblem)),
          RuleNameFields(
            nameEn: _nameEn,
            nameAr: _nameAr,
            descriptionEn: _descEn,
            descriptionAr: _descAr,
            enabled: on,
            autofocus: _r == null,
            nameError: _errorFor('name'),
            onNameChanged: () => setState(() {}),
          ),
          RuleEventField(
            eventKey: _event,
            itemId: _item,
            items: s.options.items,
            enabled: on,
            errorText: _errorFor('event'),
            onEvent: (String k) => setState(() {
              _event = k;
              _item = null;
            }),
            onItem: (String? id) => setState(() => _item = id),
          ),
          AppSection(
            title: AutomationStrings.ruleConditions.tr(),
            help: AutomationStrings.ruleConditionsHelp.tr(),
            child: ConditionTreeEditor(
              tree: _conditions,
              fields: RuleRules.conditionFields,
              idPrefix: _r?.id ?? 'new',
              enabled: on,
              tags: s.options.tags,
              items: s.options.items,
              buttons: s.options.buttons,
              maxRows: RuleRules.maxConditions,
              onChanged: (Map<String, Object?> t) => setState(() {
                _conditions = t;
                _preview = null;
              }),
            ),
          ),
          RuleActionsSection(
            actions: _actions,
            options: s.options,
            eventKey: _event,
            enabled: on,
            disabledReason: why,
            error: _errorFor('actions'),
            onChanged: (List<RuleAction> x) => setState(() => _actions = x),
          ),
          AppSelect<int>(
            key: const ValueKey<String>('rule_priority'),
            label: AutomationStrings.rulePriority.tr(),
            help: AutomationStrings.rulePriorityHelp.tr(),
            items: <int>[for (int i = 10; i >= 1; i--) i],
            labelOf: (int p) => '$p',
            value: _priority,
            placeholder: '${RuleRules.defaultPriority}',
            onChanged: (int p) {
              if (on) {
                setState(() => _priority = p);
              }
            },
          ),
          RulePreviewBox(
            online: s.online,
            busy: _counting,
            result: _preview,
            error: _previewError,
            onPreview: () => unawaited(_count()),
          ),
          if (_error != null && _error is! ValidationFailure)
            AppDescription(_error!.messageKey.tr()),
        ],
      ),
    );
  }
}
