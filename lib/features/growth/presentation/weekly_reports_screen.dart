import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/presentation/manager/weekly_cubit.dart';

/// Reports › Growth › Weekly reports (`/reports/growth/weekly`, ui-contract "Weekly reports"; reports.money_ads
/// only): the weeks on this PC newest first (the last 52), each with its state chip (Ready, No activity, Clinic off),
/// when it was prepared and its late entries. Opens offline. Needs a [WeeklyListCubit].
class WeeklyReportsScreen extends StatelessWidget {
  const WeeklyReportsScreen({required this.onOpenWeek, super.key});

  final ValueChanged<DateTime> onOpenWeek;

  static (String, AppTone) stateChip(WeeklyState s) => switch (s) {
    WeeklyState.ready => (GrowthStrings.weeklyReady, AppTone.success),
    WeeklyState.noActivity => (GrowthStrings.weeklyNoActivity, AppTone.neutral),
    WeeklyState.clinicOff => (GrowthStrings.weeklyClinicOff, AppTone.warning),
  };

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: GrowthStrings.weeklyTitle.tr(),
          subtitle: GrowthStrings.entryWeeklyHelp.tr(),
          help: GrowthStrings.weeklyLateHelp.tr(),
        ),
        Expanded(
          child: BlocBuilder<WeeklyListCubit, WeeklyListState>(
            builder: (BuildContext context, WeeklyListState s) {
              final List<WeeklyReport>? list = s.reports;
              if (s.failure is NotAllowedFailure) {
                return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
              }
              if (s.failure != null) {
                return AppEmptyState(icon: AppIcons.warning, title: GrowthStrings.errorTitle.tr());
              }
              if (list == null) {
                return Semantics(
                  label: GrowthStrings.loading.tr(),
                  child: const AppSkeleton(rows: 6),
                );
              }
              if (list.isEmpty) {
                return AppEmptyState(
                  key: const ValueKey<String>('growth_weekly_empty'),
                  icon: AppIcons.reports,
                  title: GrowthStrings.weeklyTitle.tr(),
                  body: GrowthStrings.weeklyEmpty.tr(),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: AppSizes.s24),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s4),
                itemBuilder: (BuildContext context, int i) => _row(context, list[i], lang),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, WeeklyReport w, String lang) {
    final (String label, AppTone tone) = stateChip(w.state);
    final String prepared = GrowthStrings.weeklyPrepared.tr(
      args: <String>[AppFormat.dateTime(w.preparedAt, lang)],
    );
    return AppListTile(
      key: ValueKey<String>('growth_week_${w.id}'),
      title: GrowthStrings.weeklyWeekOf.tr(args: <String>[AppFormat.date(w.weekStart, lang)]),
      description: w.lateEntries == 0
          ? prepared
          : '$prepared · ${GrowthStrings.weeklyLate.counted(w.lateEntries)}',
      leading: Icon(AppIcons.reports, size: AppSizes.s20, color: context.colors.primary),
      trailing: Wrap(
        spacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (w.lateEntries > 0)
            AppStatusChip(label: '${w.lateEntries}', tone: AppTone.info, icon: AppIcons.info),
          AppStatusChip(label: label.tr(), tone: tone),
        ],
      ),
      onPressed: () => onOpenWeek(w.weekStart),
    );
  }
}
