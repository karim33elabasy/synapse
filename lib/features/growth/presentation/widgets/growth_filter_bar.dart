import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

/// A branch the Growth figures can be filtered by (null id = all branches).
class GrowthBranch {
  const GrowthBranch(this.id, this.label);

  final String? id;
  final String label;
}

/// The period (today, this week, last week, this month, last month, or two dates of at most 400 days) and the
/// branch of every Growth screen (specs/019 ui-contract "Period", "branch"). Changes go to the [GrowthFilterCubit].
class GrowthFilterBar extends StatefulWidget {
  const GrowthFilterBar({
    required this.filter,
    required this.today,
    required this.cubit,
    this.branches = const <GrowthBranch>[],
    super.key,
  });

  final GrowthFilter filter;
  final DateTime today;
  final GrowthFilterCubit cubit;

  /// The clinic's branches; the choice is left out with one branch.
  final List<GrowthBranch> branches;

  @override
  State<GrowthFilterBar> createState() => _GrowthFilterBarState();
}

class _GrowthFilterBarState extends State<GrowthFilterBar> {
  late final TextEditingController _from = TextEditingController(
    text: DateInput.format(widget.filter.period.from),
  );
  late final TextEditingController _to = TextEditingController(
    text: DateInput.format(widget.filter.period.to),
  );

  @override
  void didUpdateWidget(GrowthFilterBar old) {
    super.didUpdateWidget(old);
    final GrowthPeriod p = widget.filter.period;
    if (old.filter.period.from != p.from && DateInput.parse(_from.text) != p.from) {
      _from.text = DateInput.format(p.from);
    }
    if (old.filter.period.to != p.to && DateInput.parse(_to.text) != p.to) {
      _to.text = DateInput.format(p.to);
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _custom({DateTime? from, DateTime? to}) =>
      widget.cubit.custom(from ?? widget.filter.period.from, to ?? widget.filter.period.to);

  @override
  Widget build(BuildContext context) {
    final GrowthFilter f = widget.filter;
    final List<GrowthBranch> all = <GrowthBranch>[
      GrowthBranch(null, GrowthStrings.branchAll.tr()),
      ...widget.branches,
    ];
    return Wrap(
      key: const ValueKey<String>('growth_filter_bar'),
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<GrowthPreset>(
          key: const ValueKey<String>('growth_period'),
          label: GrowthStrings.periodLabel.tr(),
          help: GrowthStrings.periodHelp.tr(),
          segments: <AppSegment<GrowthPreset>>[
            AppSegment<GrowthPreset>(
              value: GrowthPreset.today,
              label: GrowthStrings.periodToday.tr(),
            ),
            AppSegment<GrowthPreset>(
              value: GrowthPreset.thisWeek,
              label: GrowthStrings.periodThisWeek.tr(),
            ),
            AppSegment<GrowthPreset>(
              value: GrowthPreset.lastWeek,
              label: GrowthStrings.periodLastWeek.tr(),
            ),
            AppSegment<GrowthPreset>(
              value: GrowthPreset.thisMonth,
              label: GrowthStrings.periodThisMonth.tr(),
            ),
            AppSegment<GrowthPreset>(
              value: GrowthPreset.lastMonth,
              label: GrowthStrings.periodLastMonth.tr(),
            ),
            AppSegment<GrowthPreset>(
              value: GrowthPreset.custom,
              label: GrowthStrings.periodCustom.tr(),
            ),
          ],
          value: f.period.preset,
          onChanged: widget.cubit.choose,
        ),
        SizedBox(
          width: 184,
          child: AppDateField(
            key: const ValueKey<String>('growth_from'),
            controller: _from,
            label: GrowthStrings.periodFrom.tr(),
            help: GrowthStrings.periodFromHelp.tr(),
            lastDate: widget.today,
            onDateParsed: (DateTime? d) => d == null ? null : _custom(from: d),
          ),
        ),
        SizedBox(
          width: 184,
          child: AppDateField(
            key: const ValueKey<String>('growth_to'),
            controller: _to,
            label: GrowthStrings.periodTo.tr(),
            help: GrowthStrings.periodToHelp.tr(),
            lastDate: widget.today,
            onDateParsed: (DateTime? d) => d == null ? null : _custom(to: d),
          ),
        ),
        if (widget.branches.length > 1)
          SizedBox(
            width: 220,
            child: AppSelect<GrowthBranch>(
              key: const ValueKey<String>('growth_branch'),
              label: GrowthStrings.branchLabel.tr(),
              help: GrowthStrings.branchHelp.tr(),
              placeholder: GrowthStrings.branchAll.tr(),
              items: all,
              labelOf: (GrowthBranch b) => b.label,
              value: all.firstWhere(
                (GrowthBranch b) => b.id == f.branchId,
                orElse: () => all.first,
              ),
              onChanged: (GrowthBranch b) => widget.cubit.branch(b.id),
            ),
          ),
        if (f.invalid)
          Text(
            GrowthStrings.periodTooLong.tr(),
            key: const ValueKey<String>('growth_period_invalid'),
            style: context.type.caption.copyWith(color: context.colors.danger),
          ),
      ],
    );
  }
}
