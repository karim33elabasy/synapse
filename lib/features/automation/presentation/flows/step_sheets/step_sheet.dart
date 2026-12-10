import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/steps.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/branch_step_form.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/message_step_form.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/other_step_forms.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/wait_step_form.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// What the step sheet asks the editor to do when it closes.
sealed class StepSheetResult {
  const StepSheetResult();
}

class StepChanged extends StepSheetResult {
  const StepChanged(this.step);

  final StepDraft step;
}

class StepDeleted extends StepSheetResult {
  const StepDeleted(this.id);

  final String id;
}

/// Opens a step's editor (`AppSideSheet` 480): its explanation, its form, **Delete** (asks once and names the step),
/// **Done**. Changes stay in the editor until the flow is saved.
Future<StepSheetResult?> showStepSheet(
  BuildContext context, {
  required StepDraft step,
  required int number,
  required FlowEditorData data,
  required bool canEdit,
  required int removes,
}) => showAppSideSheet<StepSheetResult>(
  context,
  builder: (_) =>
      StepSheet(step: step, number: number, data: data, canEdit: canEdit, removes: removes),
);

class StepSheet extends StatefulWidget {
  const StepSheet({
    required this.step,
    required this.number,
    required this.data,
    required this.canEdit,
    required this.removes,
    super.key,
  });

  final StepDraft step;
  final int number;
  final FlowEditorData data;
  final bool canEdit;

  /// How many steps a delete takes away (a branch takes its lanes).
  final int removes;

  @override
  State<StepSheet> createState() => _StepSheetState();
}

class _StepSheetState extends State<StepSheet> {
  late StepDraft _s = widget.step;

  Future<void> _delete() async {
    final String summary = FlowLabels.summary(
      widget.step,
      widget.data,
      context.locale.languageCode,
    );
    final bool yes = await showAppConfirm(
      context,
      title: AutomationStrings.flowDeleteStepTitle.tr(args: <String>['${widget.number}', summary]),
      body: widget.removes > 1
          ? AutomationStrings.flowDeleteStepLanes.counted(widget.removes - 1)
          : AutomationStrings.flowDeleteStepBody.tr(),
      confirmLabel: AutomationStrings.flowDeleteStep.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (yes && mounted) {
      Navigator.of(context).pop(StepDeleted(widget.step.id));
    }
  }

  Widget _form() {
    void changed(StepDraft s) => setState(() => _s = s);
    return switch (_s.kind) {
      'message' => MessageStepForm(
        step: _s,
        data: widget.data,
        onChanged: changed,
        enabled: widget.canEdit,
      ),
      'wait' => WaitStepForm(step: _s, onChanged: changed, enabled: widget.canEdit),
      'branch' => BranchStepForm(
        step: _s,
        data: widget.data,
        onChanged: changed,
        enabled: widget.canEdit,
      ),
      _ => OtherStepForm(step: _s, data: widget.data, onChanged: changed, enabled: widget.canEdit),
    };
  }

  @override
  Widget build(BuildContext context) {
    final CatalogueEntry? e = FlowStepKinds.byKey(_s.kind);
    final bool changed = _s != widget.step;
    return AppSideSheet(
      title: AutomationStrings.flowStepTitle.tr(
        args: <String>['${widget.number}', AppStepKind.fromCode(_s.kind).word],
      ),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        children: <Widget>[
          if (widget.canEdit)
            AppButton(
              key: const ValueKey<String>('step_delete'),
              label: AutomationStrings.flowDeleteStep.tr(),
              variant: AppButtonVariant.danger,
              onPressed: _delete,
            ),
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(context).pop(),
          ),
          AppButton(
            key: const ValueKey<String>('step_done'),
            label: AutomationStrings.flowStepDone.tr(),
            onPressed: widget.canEdit && changed
                ? () => Navigator.of(context).pop(StepChanged(_s))
                : null,
            disabledReason: widget.canEdit
                ? AutomationStrings.msgNothingChanged.tr()
                : AutomationStrings.msgNoPermission.tr(),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (e != null) ...<Widget>[
            AppDescription(e.description.tr()),
            AppDescription('${AutomationStrings.coachExample.tr()} ${e.example.tr()}'),
          ],
          _form(),
        ],
      ),
    );
  }
}
