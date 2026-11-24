import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// Opens the flow's settings (ui-contract "Settings"); a new flow when [flow] is null. Returns the saved flow's id.
Future<String?> showFlowSettingsSheet(
  BuildContext context, {
  required Future<Either<Failure, String>> Function(FlowSettingsParams p) save,
  required bool enabled,
  FlowEntity? flow,
}) => showAppSideSheet<String>(
  context,
  width: AppSizes.sheetMedium,
  builder: (_) => FlowSettingsSheet(flow: flow, save: save, enabled: enabled),
);

class FlowSettingsSheet extends StatefulWidget {
  const FlowSettingsSheet({required this.save, required this.enabled, this.flow, super.key});

  final FlowEntity? flow;
  final Future<Either<Failure, String>> Function(FlowSettingsParams p) save;
  final bool enabled;

  @override
  State<FlowSettingsSheet> createState() => _FlowSettingsSheetState();
}

class _FlowSettingsSheetState extends State<FlowSettingsSheet> {
  late final TextEditingController _nameEn = TextEditingController(text: widget.flow?.nameEn ?? '');
  late final TextEditingController _nameAr = TextEditingController(text: widget.flow?.nameAr ?? '');
  late final TextEditingController _descEn = TextEditingController(
    text: widget.flow?.descriptionEn ?? '',
  );
  late final TextEditingController _descAr = TextEditingController(
    text: widget.flow?.descriptionAr ?? '',
  );
  late final TextEditingController _days = TextEditingController(
    text: '${widget.flow?.reentryDays ?? 90}',
  );
  late final TextEditingController _cap = TextEditingController(
    text: '${widget.flow?.dailyEntryCap ?? 200}',
  );
  late FlowKind _kind = widget.flow?.kind ?? FlowKind.sales;
  late int _priority = widget.flow?.priority ?? FlowRules.defaultPriority;
  late String? _goal = widget.flow?.goalEvent;
  late bool _replyStops = widget.flow?.replyStops ?? true;
  late FlowReentry _reentry = widget.flow?.reentry ?? FlowReentry.never;
  bool _busy = false;
  Failure? _error;

  static const String _noGoal = '';

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _nameEn,
      _nameAr,
      _descEn,
      _descAr,
      _days,
      _cap,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final Either<Failure, String> r = await widget.save(
      FlowSettingsParams(
        id: widget.flow?.id,
        nameEn: _nameEn.text,
        nameAr: _nameAr.text,
        descriptionEn: _descEn.text,
        descriptionAr: _descAr.text,
        kind: _kind,
        priority: _priority,
        goalEvent: _goal,
        replyStops: _replyStops,
        reentry: _reentry,
        reentryDays: int.tryParse(_days.text.trim()),
        dailyEntryCap: int.tryParse(_cap.text.trim()) ?? 0,
      ),
    );
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _error = f;
      }),
      (String id) => Navigator.of(context).pop(id),
    );
  }

  String? _errorFor(String field) {
    final Failure? f = _error;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.enabled && !_busy;
    return AppSideSheet(
      title: (widget.flow == null ? AutomationStrings.flowNew : AutomationStrings.flowSettings)
          .tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          AppButton(
            key: const ValueKey<String>('flow_settings_save'),
            label: AutomationStrings.flowSaveSettings.tr(),
            isLoading: _busy,
            onPressed: on ? _save : null,
            disabledReason: widget.enabled
                ? AutomationStrings.msgSaving.tr()
                : AutomationStrings.msgNoPermission.tr(),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('flow_name_en'),
            controller: _nameEn,
            label: AutomationStrings.flowNameEn.tr(),
            help: AutomationStrings.flowNameHelp.tr(),
            errorText: _errorFor('name'),
            maxLength: 120,
            enabled: on,
            autofocus: widget.flow == null,
            ltr: true,
          ),
          AppTextField(
            controller: _nameAr,
            label: AutomationStrings.flowNameAr.tr(),
            help: AutomationStrings.flowNameHelp.tr(),
            maxLength: 120,
            enabled: on,
          ),
          AppTextField(
            controller: _descEn,
            label: AutomationStrings.flowDescriptionEn.tr(),
            help: AutomationStrings.flowDescriptionHelp.tr(),
            kind: AppTextFieldKind.multiline,
            maxLength: 1000,
            enabled: on,
            ltr: true,
          ),
          AppTextField(
            controller: _descAr,
            label: AutomationStrings.flowDescriptionAr.tr(),
            help: AutomationStrings.flowDescriptionHelp.tr(),
            kind: AppTextFieldKind.multiline,
            maxLength: 1000,
            enabled: on,
          ),
          AppSegmented<FlowKind>(
            key: const ValueKey<String>('flow_kind'),
            label: AutomationStrings.flowKind.tr(),
            description: AutomationStrings.flowKindDesc.tr(),
            help: AutomationStrings.flowKindHelp.tr(),
            value: _kind,
            onChanged: (FlowKind k) {
              if (on) {
                setState(() => _kind = k);
              }
            },
            segments: <AppSegment<FlowKind>>[
              for (final FlowKind k in FlowKind.values)
                AppSegment<FlowKind>(value: k, label: FlowLabels.kind(k)),
            ],
          ),
          AppSelect<int>(
            key: const ValueKey<String>('flow_priority'),
            label: AutomationStrings.flowPriority.tr(),
            description: AutomationStrings.flowPriorityDesc.tr(),
            help: AutomationStrings.flowPriorityHelp.tr(),
            items: <int>[for (int i = 10; i >= 1; i--) i],
            labelOf: (int p) => '$p',
            value: _priority,
            placeholder: '${FlowRules.defaultPriority}',
            onChanged: (int p) {
              if (on) {
                setState(() => _priority = p);
              }
            },
          ),
          AppSelect<String>(
            key: const ValueKey<String>('flow_goal'),
            label: AutomationStrings.flowGoal.tr(),
            description: switch (EngineEvents.byKey(_goal)) {
              final CatalogueEntry e? =>
                '${AutomationStrings.flowGoalDesc.tr()} ${e.description.tr()}',
              null => AutomationStrings.flowGoalDesc.tr(),
            },
            help: AutomationStrings.flowGoalHelp.tr(),
            items: <String>[_noGoal, for (final CatalogueEntry e in EngineEvents.all) e.key],
            labelOf: (String k) =>
                k == _noGoal ? AutomationStrings.flowNoGoal.tr() : FlowLabels.event(k),
            value: _goal ?? _noGoal,
            placeholder: AutomationStrings.flowNoGoal.tr(),
            onChanged: (String k) {
              if (on) {
                setState(() => _goal = k == _noGoal ? null : k);
              }
            },
          ),
          AppCheckbox(
            key: const ValueKey<String>('flow_reply_stops'),
            value: _replyStops,
            label: AutomationStrings.flowReplyStops.tr(),
            description: AutomationStrings.flowReplyStopsDesc.tr(),
            help: AutomationStrings.flowReplyStopsHelp.tr(),
            onChanged: on ? (bool v) => setState(() => _replyStops = v) : null,
          ),
          AppSegmented<FlowReentry>(
            label: AutomationStrings.flowReentry.tr(),
            help: AutomationStrings.flowReentryHelp.tr(),
            value: _reentry,
            onChanged: (FlowReentry r) {
              if (on) {
                setState(() => _reentry = r);
              }
            },
            segments: <AppSegment<FlowReentry>>[
              AppSegment<FlowReentry>(
                value: FlowReentry.never,
                label: AutomationStrings.flowReentryNever.tr(),
              ),
              AppSegment<FlowReentry>(
                value: FlowReentry.afterDays,
                label: AutomationStrings.flowReentryAfterDays.tr(),
              ),
              AppSegment<FlowReentry>(
                value: FlowReentry.always,
                label: AutomationStrings.flowReentryAlways.tr(),
              ),
            ],
          ),
          if (_reentry == FlowReentry.afterDays)
            AppTextField(
              controller: _days,
              label: AutomationStrings.flowReentryDays.tr(),
              help: AutomationStrings.flowReentryDaysHelp.tr(),
              kind: AppTextFieldKind.number,
              errorText: _errorFor('reentry_days'),
              enabled: on,
            ),
          AppTextField(
            controller: _cap,
            label: AutomationStrings.flowDailyCap.tr(),
            help: AutomationStrings.flowDailyCapHelp.tr(),
            kind: AppTextFieldKind.number,
            errorText: _errorFor('daily_entry_cap'),
            enabled: on,
          ),
          if (_error != null && _error is! ValidationFailure)
            AppDescription(_error!.messageKey.tr()),
        ],
      ),
    );
  }
}
