import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_funnel.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/presentation/manager/funnel_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_filter_bar.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// Reports › Growth › Funnel (`/reports/growth/funnel`, specs/019 T026, FR-022, FR-023): the period's leads (a
/// cohort by first contact) through the six steps with skipped counts and the median first message → booking, a
/// source filter and, for `reports.money_ads` ([showCampaigns]), a campaign filter; the loss table whose rows open
/// their people. Needs a [GrowthFilterCubit] and a [FunnelCubit].
class FunnelScreen extends StatelessWidget {
  const FunnelScreen({
    required this.today,
    required this.showCampaigns,
    required this.onOpenPeople,
    this.branches = const <GrowthBranch>[],
    super.key,
  });

  final DateTime today;
  final bool showCampaigns;

  /// Opens the people of a loss reason (their ids, the reason's label).
  final void Function(String title, List<String> ids) onOpenPeople;
  final List<GrowthBranch> branches;

  static String step(FunnelStep s) => switch (s) {
    FunnelStep.lead => GrowthStrings.stepLead,
    FunnelStep.talked => GrowthStrings.stepTalked,
    FunnelStep.ready => GrowthStrings.stepReady,
    FunnelStep.booked => GrowthStrings.stepBooked,
    FunnelStep.arrived => GrowthStrings.stepArrived,
    FunnelStep.paid => GrowthStrings.stepPaid,
  }.tr();

  static String reason(LossReason r) => switch (r) {
    LossReason.price => GrowthStrings.lostPrice,
    LossReason.otherClinic => GrowthStrings.lostOtherClinic,
    LossReason.farOrTiming => GrowthStrings.lostFarOrTiming,
    LossReason.fear => GrowthStrings.lostFear,
    LossReason.later => GrowthStrings.lostLater,
    LossReason.noAnswer => GrowthStrings.lostNoAnswer,
    LossReason.wrongNumber => GrowthStrings.lostWrongNumber,
    LossReason.notInterested => GrowthStrings.lostNotInterested,
    LossReason.other => GrowthStrings.lostOther,
    LossReason.otherWritten => GrowthStrings.lostOtherWritten,
    LossReason.stop => GrowthStrings.lostStop,
    LossReason.cantReach => GrowthStrings.lostCantReach,
    LossReason.wentQuiet => GrowthStrings.lostWentQuiet,
    LossReason.aiConcern => GrowthStrings.lostAiConcern,
  }.tr();

  static String _source(LeadSource? s) => switch (s) {
    null => GrowthStrings.sourceAll,
    LeadSource.ad => GrowthStrings.sourceAds,
    LeadSource.post => GrowthStrings.sourcePost,
    LeadSource.direct => GrowthStrings.sourceDirect,
    LeadSource.unknown => GrowthStrings.sourceUnknown,
  }.tr();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: GrowthStrings.funnelTitle.tr(),
          subtitle: GrowthStrings.entryFunnelHelp.tr(),
          help: GrowthStrings.funnelHelp.tr(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSizes.s24),
            child: BlocBuilder<FunnelCubit, FunnelState>(
              builder: (BuildContext context, FunnelState s) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s16,
                children: <Widget>[
                  BlocBuilder<GrowthFilterCubit, GrowthFilter>(
                    builder: (BuildContext context, GrowthFilter f) => GrowthFilterBar(
                      filter: f,
                      today: today,
                      cubit: context.read<GrowthFilterCubit>(),
                      branches: branches,
                    ),
                  ),
                  _filters(context, s),
                  _body(context, s),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _filters(BuildContext context, FunnelState s) {
    final FunnelCubit cubit = context.read<FunnelCubit>();
    final List<({String id, String name})?> campaigns = <({String id, String name})?>[
      null,
      ...s.campaigns,
    ];
    return Wrap(
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        SizedBox(
          width: 240,
          child: AppSelect<LeadSource?>(
            key: const ValueKey<String>('growth_funnel_source'),
            label: GrowthStrings.funnelSource.tr(),
            help: GrowthStrings.funnelSourceHelp.tr(),
            items: const <LeadSource?>[null, ...LeadSource.values],
            labelOf: _source,
            value: s.funnel.source,
            placeholder: GrowthStrings.sourceAll.tr(),
            onChanged: cubit.source,
          ),
        ),
        if (showCampaigns)
          SizedBox(
            width: 280,
            child: AppSelect<({String id, String name})?>(
              key: const ValueKey<String>('growth_funnel_campaign'),
              label: GrowthStrings.funnelCampaign.tr(),
              help: GrowthStrings.funnelCampaignHelp.tr(),
              items: campaigns,
              labelOf: (({String id, String name})? c) => c?.name ?? GrowthStrings.campaignAll.tr(),
              value: campaigns.firstWhere(
                (({String id, String name})? c) => c?.id == s.funnel.campaignId,
                orElse: () => null,
              ),
              placeholder: GrowthStrings.campaignAll.tr(),
              onChanged: (({String id, String name})? c) => cubit.campaign(c?.id),
            ),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, FunnelState s) {
    final Failure? f = s.failure;
    final FunnelResult? r = s.result;
    if (f is NotAllowedFailure) {
      return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
    }
    if (f != null) {
      return AppErrorState(
        message: GrowthStrings.errorTitle.tr(),
        retryLabel: GrowthStrings.errorRetry.tr(),
        onRetry: context.read<FunnelCubit>().retry,
      );
    }
    if (r == null) {
      return Semantics(label: GrowthStrings.loading.tr(), child: const AppSkeleton(rows: 6));
    }
    if (r.count(FunnelStep.lead) == 0) {
      return AppEmptyState(
        icon: AppIcons.info,
        figure: HairlineFigureKind.plot,
        title: GrowthStrings.funnelEmpty.tr(),
      );
    }
    final int? median = r.medianMinutesToBooking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppCard(
          child: AppFunnel(
            key: const ValueKey<String>('growth_funnel'),
            steps: <AppFunnelBar>[
              for (final FunnelStep x in FunnelStep.values)
                AppFunnelBar(label: step(x), count: r.count(x), skipped: r.skipped[x] ?? 0),
            ],
            footer: GrowthStrings.funnelMedian.tr(
              args: <String>[median == null ? AppFormat.emptyValue : GrowthFormat.minutes(median)],
            ),
          ),
        ),
        _loss(context, r),
      ],
    );
  }

  Widget _loss(BuildContext context, FunnelResult r) {
    final List<MapEntry<LossReason, int>> rows = r.loss.entries.toList()
      ..sort((MapEntry<LossReason, int> a, MapEntry<LossReason, int> b) {
        final int c = b.value.compareTo(a.value);
        return c != 0 ? c : a.key.index.compareTo(b.key.index);
      });
    return Column(
      key: const ValueKey<String>('growth_loss_table'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(GrowthStrings.lossTitle.tr(), style: context.type.title),
            AppInfoTip(title: GrowthStrings.lossTitle.tr(), body: GrowthStrings.lossHelp.tr()),
          ],
        ),
        if (rows.isEmpty)
          AppEmptyState(icon: AppIcons.info, title: GrowthStrings.lossEmpty.tr())
        else
          SizedBox(
            height: 40 + AppDensity.rowHeight(context) * rows.length + AppSizes.s8,
            child: AppTable<MapEntry<LossReason, int>>(
              columns: <AppTableColumn<MapEntry<LossReason, int>>>[
                AppTableColumn<MapEntry<LossReason, int>>(
                  label: GrowthStrings.lossReason.tr(),
                  flex: 3,
                  cell: (_, MapEntry<LossReason, int> e) => Text(
                    e.key == LossReason.aiConcern
                        ? '${reason(e.key)} · ${GrowthStrings.lossAiApart.tr()}'
                        : reason(e.key),
                  ),
                ),
                AppTableColumn<MapEntry<LossReason, int>>(
                  label: GrowthStrings.lossPeople.tr(),
                  endAligned: true,
                  cell: (_, MapEntry<LossReason, int> e) => Text(GrowthFormat.count(e.value)),
                ),
              ],
              items: rows,
              idOf: (MapEntry<LossReason, int> e) => e.key.key,
              onOpen: (MapEntry<LossReason, int> e) =>
                  onOpenPeople(reason(e.key), r.lossPeople[e.key] ?? const <String>[]),
            ),
          ),
      ],
    );
  }
}
