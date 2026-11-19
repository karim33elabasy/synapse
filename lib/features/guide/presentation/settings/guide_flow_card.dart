import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/presentation/settings/guide_samples.dart';

/// One flow on Settings › Guided steps: its plain description, its switch (only when it can be
/// turned off) and a switch per step. Required steps show a lock and why they stay on.
class GuideFlowCard extends StatelessWidget {
  const GuideFlowCard({
    required this.flow,
    required this.settings,
    required this.values,
    required this.onFlow,
    required this.onStep,
    super.key,
  });

  final FlowDef flow;
  final GuideSettings settings;

  /// Pretend values for the step texts.
  final Map<String, String> values;

  /// Null when the page is read-only.
  final ValueChanged<bool>? onFlow;
  final void Function(StepDef step, bool on)? onStep;

  @override
  Widget build(BuildContext context) {
    final bool flowOn = !flow.canTurnOff || !settings.flowOff(flow.key);
    final String? desc = flow.descKey?.tr();
    return AppSection(
      key: ValueKey<String>('guide_flow_${flow.key}'),
      title: GuideSamples.flowName(flow),
      description: desc,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (flow.canTurnOff)
            AppCheckbox(
              key: ValueKey<String>('guide_flow_on_${flow.key}'),
              value: flowOn,
              label: GuideStrings.settingsFlowOn.tr(),
              onChanged: onFlow,
            )
          else
            AppDescription(GuideStrings.settingsCardAlwaysOn.tr()),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSizes.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                for (final StepDef s in flow.steps)
                  if (s.required)
                    _LockedStep(
                      text: GuideSamples.stepText(s, values),
                      reason: GuideSamples.reasonOf(flow),
                    )
                  else
                    AppCheckbox(
                      key: ValueKey<String>('guide_step_${flow.key}.${s.key}'),
                      value: flowOn && !settings.stepOff(flow.key, s.key),
                      label: GuideSamples.stepText(s, values),
                      onChanged: onStep == null || !flowOn ? null : (bool v) => onStep!(s, v),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LockedStep extends StatelessWidget {
  const _LockedStep({required this.text, required this.reason});

  final String text;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 2),
          child: Icon(AppIcons.lock, size: 18, color: c.textMuted),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(text, style: context.type.body.copyWith(color: c.textPrimary)),
              AppDescription(GuideStrings.settingsAlwaysOn.tr(args: <String>[reason])),
            ],
          ),
        ),
      ],
    );
  }
}
