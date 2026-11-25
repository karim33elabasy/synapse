import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// The flow's report group (specs/019 FR-024, ui-contract "Flow settings"): where its results count in the Growth
/// reports; the suggested value comes preselected. Written offline; the server records who set it.
class FlowReportGroupSelect extends StatelessWidget {
  const FlowReportGroupSelect({required this.value, required this.onChanged, super.key});

  final FlowReportGroup value;

  /// Null when the member may not change it.
  final ValueChanged<FlowReportGroup>? onChanged;

  @override
  Widget build(BuildContext context) => AppSelect<FlowReportGroup>(
    key: const ValueKey<String>('flow_report_group'),
    label: GrowthStrings.groupLabel.tr(),
    help: GrowthStrings.groupHelp.tr(),
    items: FlowReportGroup.values,
    labelOf: FlowLabels.reportGroup,
    value: value,
    placeholder: FlowLabels.reportGroup(FlowReportGroup.care),
    onChanged: (FlowReportGroup g) => onChanged?.call(g),
  );
}

/// Whether a person may enter the same flow again.
class FlowReentrySegments extends StatelessWidget {
  const FlowReentrySegments({required this.value, required this.onChanged, super.key});

  final FlowReentry value;
  final ValueChanged<FlowReentry> onChanged;

  @override
  Widget build(BuildContext context) => AppSegmented<FlowReentry>(
    label: AutomationStrings.flowReentry.tr(),
    help: AutomationStrings.flowReentryHelp.tr(),
    value: value,
    onChanged: onChanged,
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
  );
}
