import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/presentation/manager/weekly_cubit.dart';
import 'package:synapse/features/growth/presentation/weekly_reports_screen.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_suggestion_text.dart';
import 'package:synapse/features/growth/presentation/widgets/weekly_report_parts.dart';

/// One weekly report (`/reports/growth/weekly/:week`, ui-contract "Weekly reports"; reports.money_ads only): the
/// frozen figures with the week before, earned with its parts, the alerts of the week, the top 3 suggestions whose
/// buttons re-check their rule ("No longer needed" when it no longer holds), "N late entries arrived after this report
/// was prepared" and "Prepared …". Opens offline; opening it closes the week's notice. Needs a [WeeklyReportCubit].
class WeeklyReportScreen extends StatelessWidget {
  const WeeklyReportScreen({
    required this.weekStart,
    required this.currency,
    required this.onOpen,
    super.key,
  });

  final DateTime weekStart;
  final String currency;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: GrowthStrings.weeklyWeekOf.tr(args: <String>[AppFormat.date(weekStart, lang)]),
          subtitle: GrowthStrings.weeklyTitle.tr(),
          help: GrowthStrings.entryWeeklyHelp.tr(),
        ),
        Expanded(
          child: BlocBuilder<WeeklyReportCubit, WeeklyReportState>(
            builder: (BuildContext context, WeeklyReportState s) {
              final WeeklyReport? w = s.report;
              if (s.failure is NotAllowedFailure) {
                return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
              }
              if (!s.loaded) {
                return Semantics(
                  label: GrowthStrings.loading.tr(),
                  child: const AppSkeleton(rows: 6),
                );
              }
              if (w == null) {
                return AppEmptyState(
                  key: const ValueKey<String>('growth_weekly_not_here'),
                  icon: AppIcons.syncOffline,
                  title: GrowthStrings.weeklyNotHere.tr(),
                  body: GrowthStrings.weeklyEmpty.tr(),
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: AppSizes.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[_head(context, w, lang), ..._body(context, w)],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _head(BuildContext context, WeeklyReport w, String lang) {
    final (String label, AppTone tone) = WeeklyReportsScreen.stateChip(w.state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AppStatusChip(label: label.tr(), tone: tone),
            Text(
              GrowthStrings.weeklyPrepared.tr(
                args: <String>[AppFormat.dateTime(w.preparedAt, lang)],
              ),
            ),
          ],
        ),
        if (w.lateEntries > 0)
          AppBanner(
            key: const ValueKey<String>('growth_weekly_late'),
            message:
                '${GrowthStrings.weeklyLate.tr(args: <String>['${w.lateEntries}'])} '
                '${GrowthStrings.weeklyLateHelp.tr()}',
            icon: AppIcons.info,
            fg: context.colors.info,
            bg: context.colors.infoSoft,
          ),
      ],
    );
  }

  List<Widget> _body(BuildContext context, WeeklyReport w) => switch (w.state) {
    WeeklyState.clinicOff => <Widget>[
      AppEmptyState(
        icon: AppIcons.info,
        title: GrowthStrings.weeklyClinicOff.tr(),
        body: GrowthStrings.weeklyClinicOffBody.tr(),
      ),
    ],
    WeeklyState.noActivity || WeeklyState.ready => <Widget>[
      if (w.state == WeeklyState.noActivity)
        AppEmptyState(
          icon: AppIcons.info,
          title: GrowthStrings.weeklyNoActivity.tr(),
          body: GrowthStrings.weeklyNoActivityBody.tr(),
        ),
      WeeklyFiguresView(report: w, currency: currency),
      WeeklyListsView(
        report: w,
        currency: currency,
        onSuggestion: (Suggestion x) => _press(context, x),
      ),
    ],
  };

  /// Re-checks the rule now (FR-042): gone → "No longer needed"; else the same button as on the dashboard.
  Future<void> _press(BuildContext context, Suggestion old) async {
    final WeeklyReportCubit cubit = context.read<WeeklyReportCubit>();
    final Suggestion? s = await cubit.now(old);
    if (!context.mounted) {
      return;
    }
    if (s == null) {
      AppToast.show(context, message: GrowthStrings.suggNoLonger.tr(), tone: AppTone.info);
      return;
    }
    if (s.button != SuggestionButton.makeCallTasks) {
      final String? route = GrowthSuggestionText.route(s);
      if (route != null) {
        onOpen(route);
      }
      return;
    }
    final bool yes = await showAppConfirm(
      context,
      title: GrowthStrings.callsAsk.tr(args: <String>['${s.count}']),
      body: GrowthStrings.callsAskBody.tr(),
      confirmLabel: GrowthStrings.callsMake.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Either<Failure, int> r = await cubit.calls(s);
    if (context.mounted) {
      AppToast.show(
        context,
        message: r.fold(
          (Failure _) => GrowthStrings.errorTitle.tr(),
          (int n) => n == 0
              ? GrowthStrings.callsNone.tr()
              : GrowthStrings.callsMade.tr(args: <String>['$n']),
        ),
      );
    }
  }
}
