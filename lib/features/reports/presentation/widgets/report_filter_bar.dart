import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/manager/report_cubit.dart';
import 'package:synapse/features/reports/presentation/report_labels.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// The filters every report page shares (contracts/ui-contract.md "/reports"): the dates (Today,
/// This week, This month, Last month or a range), and the branch, doctor, grouping, member and
/// action where the report offers them. Every choice has its hint.
class ReportFilterBar extends StatelessWidget {
  const ReportFilterBar({required this.spec, required this.state, required this.text, super.key});

  final ReportSpec<Object?> spec;
  final ReportState state;
  final ReportText text;

  static const double _selectWidth = 210;

  @override
  Widget build(BuildContext context) {
    final ReportCubit cubit = context.read<ReportCubit>();
    final ReportFilter f = state.filter;
    final ReportOptions o = state.options;
    final Set<ReportFilterKind> kinds = spec.filters;
    return Wrap(
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<ReportPeriodPreset>(
          key: const ValueKey<String>('report_period'),
          label: ReportStrings.filterDates.tr(),
          help: ReportStrings.filterDatesHelp.tr(),
          segments: <AppSegment<ReportPeriodPreset>>[
            for (final ReportPeriodPreset p in ReportPeriodPreset.values)
              AppSegment<ReportPeriodPreset>(value: p, label: presetLabel(p).tr()),
          ],
          value: f.period.preset,
          onChanged: (ReportPeriodPreset p) =>
              p == ReportPeriodPreset.custom ? _pickRange(context, cubit) : cubit.setPreset(p),
        ),
        if (f.period.preset == ReportPeriodPreset.custom)
          AppButton(
            key: const ValueKey<String>('report_range'),
            label: periodText(f.period, text),
            icon: AppIcons.calendar,
            variant: AppButtonVariant.secondary,
            help: ReportStrings.filterRangeHelp.tr(),
            onPressed: () => _pickRange(context, cubit),
          ),
        if (kinds.contains(ReportFilterKind.branch) && o.branches.length > 1)
          _choice(
            key: 'report_branch',
            label: ReportStrings.filterBranch.tr(),
            help: ReportStrings.filterBranchHelp.tr(),
            all: ReportStrings.filterAllBranches.tr(),
            items: o.branches,
            value: f.branchId,
            onChanged: cubit.setBranch,
          ),
        if (kinds.contains(ReportFilterKind.doctor) && o.doctors.isNotEmpty)
          _choice(
            key: 'report_doctor',
            label: ReportStrings.filterDoctor.tr(),
            help: ReportStrings.filterDoctorHelp.tr(),
            all: ReportStrings.filterAllDoctors.tr(),
            items: o.doctors,
            value: f.doctorId,
            onChanged: cubit.setDoctor,
          ),
        if (kinds.contains(ReportFilterKind.groupBy) && spec.groupBys.length > 1)
          SizedBox(
            width: _selectWidth,
            child: AppSelect<ReportGroupBy>(
              key: const ValueKey<String>('report_group'),
              label: ReportStrings.filterGroup.tr(),
              help: ReportStrings.filterGroupHelp.tr(),
              placeholder: groupLabel(spec.groupBys.first).tr(),
              items: spec.groupBys,
              labelOf: (ReportGroupBy g) => groupLabel(g).tr(),
              value: spec.groupOf(f),
              onChanged: (ReportGroupBy? g) => cubit.setGroupBy(g),
            ),
          ),
        if (kinds.contains(ReportFilterKind.member) && o.members.isNotEmpty)
          _choice(
            key: 'report_member',
            label: ReportStrings.filterMember.tr(),
            help: ReportStrings.filterMemberHelp.tr(),
            all: ReportStrings.filterEveryone.tr(),
            items: o.members,
            value: f.memberId,
            onChanged: cubit.setMember,
          ),
        if (kinds.contains(ReportFilterKind.action) && o.actions.isNotEmpty)
          _choice(
            key: 'report_action',
            label: ReportStrings.filterAction.tr(),
            help: ReportStrings.filterActionHelp.tr(),
            all: ReportStrings.filterAllActions.tr(),
            items: <ReportChoice>[
              for (final String a in o.actions)
                ReportChoice(
                  a,
                  AuditStrings.actionLabelKey(a) == null
                      ? ReportLabel.text(a)
                      : ReportLabel.key(AuditStrings.actionLabelKey(a)!),
                ),
            ],
            value: f.action,
            onChanged: cubit.setAction,
          ),
      ],
    );
  }

  /// A select whose first row is "All …" (null).
  Widget _choice({
    required String key,
    required String label,
    required String help,
    required String all,
    required List<ReportChoice> items,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    ReportChoice? current;
    for (final ReportChoice c in items) {
      if (c.id == value) {
        current = c;
      }
    }
    return SizedBox(
      width: _selectWidth,
      child: AppSelect<ReportChoice?>(
        key: ValueKey<String>(key),
        label: label,
        help: help,
        placeholder: all,
        items: <ReportChoice?>[null, ...items],
        labelOf: (ReportChoice? c) => c == null ? all : text.label(c.label),
        value: current,
        onChanged: (ReportChoice? c) => onChanged(c?.id),
      ),
    );
  }

  /// Asks for the first day, then the last day (not before the first, not after today).
  Future<void> _pickRange(BuildContext context, ReportCubit cubit) async {
    final DateTime today = cubit.today();
    final DateTime? from = await showAppDatePicker(
      context,
      initial: DateTime.tryParse(cubit.state.filter.fromDay),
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
    if (!context.mounted) {
      return;
    }
    cubit.setRange(from, to ?? from);
  }
}
