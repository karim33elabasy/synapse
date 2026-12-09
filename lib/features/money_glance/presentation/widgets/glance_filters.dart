import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/money_glance_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/money_glance/presentation/manager/money_glance_cubit.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_labels.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// The period (as segments, a range when [presets] holds `custom`) and the branch when there are several.
class GlanceFilters<T> extends StatelessWidget {
  const GlanceFilters({
    required this.cubit,
    required this.state,
    required this.text,
    required this.presets,
    super.key,
  });

  final GlanceCubit<T> cubit;
  final GlanceState<T> state;
  final ReportText text;
  final List<ReportPeriodPreset> presets;

  Future<void> _pickRange(BuildContext context) async {
    final DateTime today = cubit.today();
    final DateTime? from = await showAppDatePicker(
      context,
      initial: DateTime.tryParse(state.period.fromDay),
      lastDate: today,
      weekStart: cubit.weekStart,
    );
    if (from == null || !context.mounted) {
      return;
    }
    final DateTime? to = await showAppDatePicker(
      context,
      initial: today,
      firstDate: from,
      lastDate: today,
      weekStart: cubit.weekStart,
    );
    if (context.mounted) {
      cubit.setPeriod(ReportPeriod.custom(from, to ?? from));
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<ReportChoice> branches = state.options.branches;
    ReportChoice? branch;
    for (final ReportChoice b in branches) {
      if (b.id == state.branchId) {
        branch = b;
      }
    }
    final String all = MoneyGlanceStrings.allBranches.tr();
    return Wrap(
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<ReportPeriodPreset>(
          key: const ValueKey<String>('glance_period'),
          label: MoneyGlanceStrings.period.tr(),
          help: MoneyGlanceStrings.periodHelp.tr(),
          segments: <AppSegment<ReportPeriodPreset>>[
            for (final ReportPeriodPreset p in presets)
              AppSegment<ReportPeriodPreset>(value: p, label: presetLabel(p).tr()),
          ],
          value: state.period.preset,
          onChanged: (ReportPeriodPreset p) =>
              p == ReportPeriodPreset.custom ? unawaited(_pickRange(context)) : cubit.setPreset(p),
        ),
        if (state.period.preset == ReportPeriodPreset.custom)
          AppButton(
            key: const ValueKey<String>('glance_range'),
            label: periodText(state.period, text),
            icon: AppIcons.calendar,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(_pickRange(context)),
          ),
        if (branches.length > 1)
          SizedBox(
            width: 210,
            child: AppSelect<ReportChoice?>(
              key: const ValueKey<String>('glance_branch'),
              label: MoneyGlanceStrings.branch.tr(),
              help: MoneyGlanceStrings.branchHelp.tr(),
              placeholder: all,
              items: <ReportChoice?>[null, ...branches],
              labelOf: (ReportChoice? c) => c == null ? all : text.label(c.label),
              value: branch,
              onChanged: (ReportChoice? c) => cubit.setBranch(c?.id),
            ),
          ),
      ],
    );
  }
}
