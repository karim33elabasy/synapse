import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/strings/money_glance_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/reports/domain/report_catalogue.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/manager/reports_home_cubit.dart';
import 'package:synapse/features/reports/presentation/report_labels.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';
import 'package:synapse/features/reports/presentation/widgets/today_summary.dart';

/// The Reports tab (T054, contracts/ui-contract.md "/reports"): today's summary on the start side,
/// the reports grouped as Money, Patients and Control on the end side. Needs a [ReportsHomeCubit].
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({
    required this.currency,
    required this.onOpen,
    this.onOpenAdToCash,
    this.onOpenGrowth,
    this.onOpenFunnel,
    this.onOpenFlows,
    this.onOpenWeekly,
    this.onOpenMoneyGlance,
    this.onOpenNotInvoiced,
    this.onOpenInstalments,
    super.key,
  });

  final String currency;

  /// Opens Reports › Money at a glance (the owner's 30-second view, accounts round 2), listed first in Money.
  final VoidCallback? onOpenMoneyGlance;

  /// Opens Reports › Visits not invoiced (accounts round 2).
  final VoidCallback? onOpenNotInvoiced;

  /// "Instalments due" (specs/032 §D); null hides the entry.
  final VoidCallback? onOpenInstalments;

  /// Opens Reports › From ad to cash (specs/018); given only to `reports.money_ads`, so the entry is listed first
  /// in the Money section for the owner and the Synapse team only.
  final VoidCallback? onOpenAdToCash;

  /// Opens Reports › Growth (specs/019); given only to the members its routes let in. Then the Growth section is
  /// listed first, holding From ad to cash too (Money keeps a link to it).
  final VoidCallback? onOpenGrowth;

  /// Opens Growth › Funnel (specs/019 T026); given with [onOpenGrowth].
  final VoidCallback? onOpenFunnel;

  /// Growth › Flows and messages (reports.growth, specs/019 T029).
  final VoidCallback? onOpenFlows;

  /// Growth › Weekly reports (reports.money_ads only, specs/019 T039).
  final VoidCallback? onOpenWeekly;

  /// Opens a report by its id (the summary opens on its day and branch).
  final void Function(String reportId, {String? day, String? branchId}) onOpen;

  @override
  Widget build(BuildContext context) {
    final ReportText text = ReportText(
      languageCode: context.locale.languageCode,
      currency: currency,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: ReportStrings.title.tr(), help: ReportStrings.titleHelp.tr()),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final Widget today = _Today(text: text, onOpen: onOpen);
              final Widget list = _List(
                onOpen: onOpen,
                onOpenAdToCash: onOpenAdToCash,
                onOpenGrowth: onOpenGrowth,
                onOpenFunnel: onOpenFunnel,
                onOpenFlows: onOpenFlows,
                onOpenWeekly: onOpenWeekly,
                onOpenMoneyGlance: onOpenMoneyGlance,
                onOpenNotInvoiced: onOpenNotInvoiced,
                onOpenInstalments: onOpenInstalments,
              );
              if (box.maxWidth < 960) {
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.s24,
                    children: <Widget>[today, list],
                  ),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s24,
                children: <Widget>[
                  Expanded(flex: 3, child: SingleChildScrollView(child: today)),
                  Expanded(flex: 2, child: SingleChildScrollView(child: list)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Today extends StatelessWidget {
  const _Today({required this.text, required this.onOpen});

  final ReportText text;
  final void Function(String reportId, {String? day, String? branchId}) onOpen;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReportsHomeCubit, ReportsHomeState>(
      builder: (BuildContext context, ReportsHomeState s) {
        final ReportsHomeCubit cubit = context.read<ReportsHomeCubit>();
        final ReportOptions o = s.options;
        ReportChoice? branch;
        for (final ReportChoice b in o.branches) {
          if (b.id == s.branchId) {
            branch = b;
          }
        }
        final Widget body;
        if (s.summary != null) {
          body = TodaySummary(data: s.summary!, text: text);
        } else if (s.failure != null) {
          body = AppErrorState(
            message: ReportStrings.failed.tr(),
            retryLabel: ReportStrings.retry.tr(),
            onRetry: cubit.retry,
          );
        } else {
          body = const AppSkeleton(rows: 4);
        }
        return AppSection(
          key: const ValueKey<String>('reports_today'),
          title: ReportStrings.today.tr(),
          icon: AppIcons.today,
          help: ReportStrings.todayHelp.tr(),
          description: text.date(s.day),
          action: Wrap(
            spacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: <Widget>[
              if (o.branches.length > 1)
                SizedBox(
                  width: 200,
                  child: AppSelect<ReportChoice?>(
                    key: const ValueKey<String>('reports_today_branch'),
                    help: ReportStrings.filterBranchHelp.tr(),
                    placeholder: ReportStrings.filterAllBranches.tr(),
                    items: <ReportChoice?>[null, ...o.branches],
                    labelOf: (ReportChoice? c) =>
                        c == null ? ReportStrings.filterAllBranches.tr() : text.label(c.label),
                    value: branch,
                    onChanged: (ReportChoice? c) => cubit.setBranch(c?.id),
                  ),
                ),
              AppButton(
                key: const ValueKey<String>('reports_open_summary'),
                label: ReportStrings.openSummary.tr(),
                icon: AppIcons.printer,
                variant: AppButtonVariant.secondary,
                help: ReportStrings.openSummaryHelp.tr(),
                onPressed: () => onOpen('daily_summary', day: s.day, branchId: s.branchId),
              ),
            ],
          ),
          child: body,
        );
      },
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.onOpen,
    this.onOpenAdToCash,
    this.onOpenGrowth,
    this.onOpenFunnel,
    this.onOpenFlows,
    this.onOpenWeekly,
    this.onOpenMoneyGlance,
    this.onOpenNotInvoiced,
    this.onOpenInstalments,
  });

  final void Function(String reportId, {String? day, String? branchId}) onOpen;
  final VoidCallback? onOpenMoneyGlance;
  final VoidCallback? onOpenNotInvoiced;

  /// "Instalments due" (specs/032 §D); null hides the entry.
  final VoidCallback? onOpenInstalments;
  final VoidCallback? onOpenAdToCash;
  final VoidCallback? onOpenGrowth;
  final VoidCallback? onOpenFunnel;
  final VoidCallback? onOpenFlows;
  final VoidCallback? onOpenWeekly;

  Widget _entry(
    BuildContext context,
    String key,
    String title,
    String hint,
    IconData icon,
    VoidCallback onPressed,
  ) {
    final AppColors c = context.colors;
    return AppListTile(
      key: ValueKey<String>(key),
      title: title,
      description: hint,
      leading: Icon(icon, size: 20, color: c.primary),
      trailing: Icon(AppIcons.chevronEnd(context), size: 16, color: c.textMuted),
      onPressed: onPressed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        if (onOpenGrowth != null)
          AppSection(
            key: const ValueKey<String>('reports_section_growth'),
            title: GrowthStrings.section.tr(),
            icon: AppIcons.suggestion,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (String key, String title, String hint, IconData icon, VoidCallback? go)
                    in <(String, String, String, IconData, VoidCallback?)>[
                      (
                        'report_growth_dashboard',
                        GrowthStrings.entryDashboard,
                        GrowthStrings.entryDashboardHelp,
                        AppIcons.reports,
                        onOpenGrowth,
                      ),
                      (
                        'report_growth_funnel',
                        GrowthStrings.entryFunnel,
                        GrowthStrings.entryFunnelHelp,
                        AppIcons.reports,
                        onOpenFunnel,
                      ),
                      (
                        'report_growth_flows',
                        GrowthStrings.entryFlows,
                        GrowthStrings.entryFlowsHelp,
                        AppIcons.automation,
                        onOpenFlows,
                      ),
                      (
                        'report_growth_weekly',
                        GrowthStrings.entryWeekly,
                        GrowthStrings.entryWeeklyHelp,
                        AppIcons.reports,
                        onOpenWeekly,
                      ),
                      (
                        'report_ad_to_cash',
                        AdCashStrings.title,
                        AdCashStrings.reportsEntryHint,
                        AppIcons.megaphone,
                        onOpenAdToCash,
                      ),
                    ])
                  if (go != null) _entry(context, key, title.tr(), hint.tr(), icon, go),
              ],
            ),
          ),
        for (final ReportSection section in ReportSection.values)
          AppSection(
            key: ValueKey<String>('reports_section_${section.name}'),
            title: sectionLabel(section).tr(),
            icon: sectionIcon(section),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (section == ReportSection.money && onOpenMoneyGlance != null)
                  _entry(
                    context,
                    'report_money_glance',
                    MoneyGlanceStrings.title.tr(),
                    MoneyGlanceStrings.listHint.tr(),
                    AppIcons.money,
                    onOpenMoneyGlance!,
                  ),
                if (section == ReportSection.money && onOpenNotInvoiced != null)
                  _entry(
                    context,
                    'report_not_invoiced',
                    NotInvoicedStrings.title.tr(),
                    NotInvoicedStrings.help.tr(),
                    AppIcons.receipt,
                    onOpenNotInvoiced!,
                  ),
                if (section == ReportSection.money && onOpenInstalments != null)
                  _entry(
                    context,
                    'report_instalments',
                    InstalmentStrings.listTitle.tr(),
                    InstalmentStrings.listHelp.tr(),
                    AppIcons.calendar,
                    onOpenInstalments!,
                  ),
                if (section == ReportSection.money && onOpenAdToCash != null)
                  _entry(
                    context,
                    onOpenGrowth == null ? 'report_ad_to_cash' : 'report_ad_to_cash_moved',
                    AdCashStrings.title.tr(),
                    onOpenGrowth == null
                        ? AdCashStrings.reportsEntryHint.tr()
                        : GrowthStrings.entryAdCashMoved.tr(),
                    AppIcons.megaphone,
                    onOpenAdToCash!,
                  ),
                for (final ReportSpec<Object?> spec in ReportCatalogue.of(section))
                  if (spec.id != 'daily_summary')
                    AppListTile(
                      key: ValueKey<String>('report_${spec.id}'),
                      title: spec.titleKey.tr(),
                      description: spec.hintKey.tr(),
                      leading: Icon(reportIcon(spec.id), size: 20, color: c.primary),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 16, color: c.textMuted),
                      onPressed: () => onOpen(spec.id),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}
