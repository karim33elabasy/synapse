import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_fields.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// A wait (ui-contract "Step editors · Wait"): a duration (optionally then until a time of day), until a time of day,
/// until something happens with a maximum, or relative to the subject ("24 hours before the appointment").
class WaitStepForm extends StatelessWidget {
  const WaitStepForm({
    required this.step,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final StepDraft step;
  final ValueChanged<StepDraft> onChanged;
  final bool enabled;

  void _set(Map<String, Object?> v) {
    if (enabled) {
      onChanged(step.withFields(v));
    }
  }

  @override
  Widget build(BuildContext context) {
    final String kind = step.text(FlowStepsCols.waitKind) ?? 'duration';
    final int? minutes = step.number(FlowStepsCols.waitMinutes);
    final int? at = step.number(FlowStepsCols.waitAtMinute);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppSegmented<String>(
          key: const ValueKey<String>('wait_kind'),
          label: AutomationStrings.flowWaitKind.tr(),
          help: AutomationStrings.flowWaitKindHelp.tr(),
          value: kind,
          onChanged: (String k) => _set(<String, Object?>{
            FlowStepsCols.waitKind: k,
            FlowStepsCols.waitAtMinute: k == 'until_time'
                ? (at ?? 600)
                : (k == 'duration' ? at : null),
            FlowStepsCols.waitMinutes: k == 'until_time' || k == 'until_event'
                ? null
                : (minutes ?? 1440),
            FlowStepsCols.waitEvent: k == 'until_event' ? step.text(FlowStepsCols.waitEvent) : null,
            FlowStepsCols.waitMaxMinutes: k == 'until_event'
                ? (step.number(FlowStepsCols.waitMaxMinutes) ?? 10080)
                : null,
          }),
          segments: <AppSegment<String>>[
            AppSegment<String>(value: 'duration', label: AutomationStrings.flowWaitDuration.tr()),
            AppSegment<String>(
              value: 'until_time',
              label: AutomationStrings.flowWaitUntilTime.tr(),
            ),
            AppSegment<String>(
              value: 'until_event',
              label: AutomationStrings.flowWaitUntilEvent.tr(),
            ),
            AppSegment<String>(
              value: 'relative_to_subject',
              label: AutomationStrings.flowWaitRelative.tr(),
            ),
          ],
        ),
        if (kind == 'duration' || kind == 'relative_to_subject')
          DurationField(
            key: ValueKey<String>('wait_minutes_${step.id}_$kind'),
            label: AutomationStrings.flowWaitFor.tr(),
            help: AutomationStrings.flowWaitForHelp.tr(),
            minutes: minutes?.abs(),
            enabled: enabled,
            onChanged: (int? m) => _set(<String, Object?>{
              FlowStepsCols.waitMinutes: m == null ? null : ((minutes ?? 0) < 0 ? -m : m),
            }),
          ),
        if (kind == 'relative_to_subject')
          AppSegmented<bool>(
            label: AutomationStrings.flowWaitSide.tr(),
            help: AutomationStrings.flowWaitSideHelp.tr(),
            value: (minutes ?? 0) < 0,
            onChanged: (bool before) => _set(<String, Object?>{
              FlowStepsCols.waitMinutes: (minutes ?? 1440).abs() * (before ? -1 : 1),
            }),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: true, label: AutomationStrings.flowWaitBefore.tr()),
              AppSegment<bool>(value: false, label: AutomationStrings.flowWaitAfter.tr()),
            ],
          ),
        if (kind == 'duration')
          AppCheckbox(
            value: at != null,
            label: AutomationStrings.flowWaitThenTime.tr(),
            help: AutomationStrings.flowWaitThenTimeHelp.tr(),
            onChanged: enabled
                ? (bool v) => _set(<String, Object?>{FlowStepsCols.waitAtMinute: v ? 600 : null})
                : null,
          ),
        if (kind == 'until_time' || (kind == 'duration' && at != null))
          AppTimeField(
            key: ValueKey<String>('wait_at_${step.id}'),
            label: AutomationStrings.flowWaitAt.tr(),
            help: AutomationStrings.flowWaitAtHelp.tr(),
            value: at,
            onChanged: (int? m) => _set(<String, Object?>{FlowStepsCols.waitAtMinute: m}),
          ),
        if (kind == 'until_event') ...<Widget>[
          AppSelect<String>(
            key: const ValueKey<String>('wait_event'),
            label: AutomationStrings.flowWaitEvent.tr(),
            help: AutomationStrings.flowWaitEventHelp.tr(),
            // The chosen event's explanation from the catalogue (FR-039).
            description: EngineEvents.byKey(step.text(FlowStepsCols.waitEvent))?.description.tr(),
            items: <String>[for (final CatalogueEntry e in EngineEvents.all) e.key],
            labelOf: FlowLabels.event,
            value: step.text(FlowStepsCols.waitEvent),
            placeholder: AutomationStrings.flowChoose.tr(),
            onChanged: (String e) => _set(<String, Object?>{FlowStepsCols.waitEvent: e}),
          ),
          DurationField(
            key: ValueKey<String>('wait_max_${step.id}'),
            label: AutomationStrings.flowWaitMax.tr(),
            help: AutomationStrings.flowWaitMaxHelp.tr(),
            minutes: step.number(FlowStepsCols.waitMaxMinutes),
            enabled: enabled,
            onChanged: (int? m) => _set(<String, Object?>{FlowStepsCols.waitMaxMinutes: m}),
          ),
        ],
      ],
    );
  }
}
