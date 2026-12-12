import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/presentation/entry/flow_entry_cubit.dart';

/// **Enter into a flow…** for the people of the patients list (specs/017 T035): everyone listed is ticked, anyone
/// can be unticked; more than 20 people need a reason (kept in the audit log). Online only. Shows nothing where the
/// route gives no [FlowEntryCubit] (a member who may not enter people, or automation not set up).
class EnterManyButton extends StatelessWidget {
  const EnterManyButton({required this.people, super.key});

  /// The people listed (id, name, phone as the detail).
  final List<EditorOption> people;

  static FlowEntryCubit? _cubit(BuildContext context) {
    try {
      return BlocProvider.of<FlowEntryCubit>(context);
    } on Object {
      return null;
    }
  }

  Future<void> _open(BuildContext context, FlowEntryCubit cubit) async {
    final List<EditorOption> flows = await cubit.activeFlows();
    if (!context.mounted) {
      return;
    }
    final Either<Failure, EnterManyResult>? r =
        await showAppDialog<Either<Failure, EnterManyResult>>(
          context,
          builder: (_) => _EnterManyDialog(cubit: cubit, flows: flows, people: people),
        );
    if (r == null || !context.mounted) {
      return;
    }
    r.fold(
      (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (EnterManyResult x) => AppToast.show(
        context,
        message: AutomationStrings.ruleEnterManyDone.tr(
          args: <String>['${x.entered}', '${x.waiting}', '${x.skipped}'],
        ),
        tone: x.skipped > 0 ? AppTone.warning : AppTone.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final FlowEntryCubit? cubit = _cubit(context);
    if (cubit == null || !cubit.canEnter || people.isEmpty) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<FlowEntryCubit, bool>(
      bloc: cubit,
      builder: (BuildContext context, bool online) => AppButton(
        key: const ValueKey<String>('patients_enter_flow'),
        label: AutomationStrings.ruleEnterManyButton.tr(),
        icon: AppIcons.automation,
        variant: AppButtonVariant.secondary,
        help: AutomationStrings.ruleEnterManyButtonHelp.tr(),
        onPressed: online ? () => unawaited(_open(context, cubit)) : null,
        disabledReason: AutomationStrings.msgNeedsInternet.tr(),
      ),
    );
  }
}

class _EnterManyDialog extends StatefulWidget {
  const _EnterManyDialog({required this.cubit, required this.flows, required this.people});

  final FlowEntryCubit cubit;
  final List<EditorOption> flows;
  final List<EditorOption> people;

  @override
  State<_EnterManyDialog> createState() => _EnterManyDialogState();
}

class _EnterManyDialogState extends State<_EnterManyDialog> {
  late final Set<String> _ticked = <String>{
    for (final EditorOption p in widget.people.take(EnterFlowManyParams.max)) p.id,
  };
  final TextEditingController _reason = TextEditingController();
  String? _flow;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  EnterFlowManyParams get _params =>
      EnterFlowManyParams(flowId: _flow ?? '', contactIds: _ticked.toList(), reason: _reason.text);

  String? get _why {
    if (_flow == null) {
      return AutomationStrings.flowEnterPick.tr();
    }
    if (_ticked.isEmpty || _ticked.length > EnterFlowManyParams.max) {
      return AutomationStrings.ruleEnterManyCount.tr();
    }
    if (_params.needsReason && _reason.text.trim().length < 3) {
      return AutomationStrings.ruleEnterManyReasonNeeded.tr();
    }
    return _busy ? AutomationStrings.msgSaving.tr() : null;
  }

  Future<void> _enter() async {
    setState(() => _busy = true);
    final Either<Failure, EnterManyResult> r = await widget.cubit.enter(_params);
    if (mounted) {
      Navigator.of(context).pop(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final String? why = _why;
    return AppDialog(
      title: AutomationStrings.ruleEnterManyTitle.counted(_ticked.length),
      body: SizedBox(
        width: AppSizes.sheetNarrow,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppSelect<String>(
              key: const ValueKey<String>('enter_many_flow'),
              label: AutomationStrings.flowEnterField.tr(),
              help: AutomationStrings.flowEnterHelp.tr(),
              items: <String>[for (final EditorOption f in widget.flows) f.id],
              labelOf: (String x) =>
                  widget.flows.firstWhere((EditorOption f) => f.id == x).nameIn(lang),
              value: _flow,
              placeholder: widget.flows.isEmpty
                  ? AutomationStrings.flowEnterNone.tr()
                  : AutomationStrings.flowChoose.tr(),
              onChanged: (String x) => setState(() => _flow = x),
            ),
            AppDescription(AutomationStrings.ruleEnterManyPeopleHelp.tr()),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: AppSizes.sheetNarrow / 2),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final EditorOption p in widget.people.take(EnterFlowManyParams.max))
                      AppCheckbox(
                        key: ValueKey<String>('enter_many_${p.id}'),
                        value: _ticked.contains(p.id),
                        label: p.detail == null
                            ? p.nameIn(lang)
                            : '${p.nameIn(lang)} · ${p.detail}',
                        onChanged: _busy
                            ? null
                            : (bool v) =>
                                  setState(() => v ? _ticked.add(p.id) : _ticked.remove(p.id)),
                      ),
                  ],
                ),
              ),
            ),
            if (_params.needsReason)
              AppTextField(
                key: const ValueKey<String>('enter_many_reason'),
                controller: _reason,
                label: AutomationStrings.ruleEnterManyReason.tr(),
                help: AutomationStrings.ruleEnterManyReasonHelp.tr(),
                maxLength: 300,
                enabled: !_busy,
                onChanged: (_) => setState(() {}),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('enter_many_confirm'),
          label: AutomationStrings.flowEnter.tr(),
          isLoading: _busy,
          onPressed: why == null ? () => unawaited(_enter()) : null,
          disabledReason: why ?? '',
        ),
      ],
    );
  }
}
