import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/presentation/manager/flows_report_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/flows_report_tables.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_filter_bar.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// Reports › Growth › Flows and messages (`/reports/growth/flows`, specs/019 T029, FR-024 to FR-027): "Synapse
/// brought you back X" on top (the amount for reports.money_ads), the flows by report group with their totals
/// (each flow opens 017's flow screen) and the messages table, sortable, with its warnings. Needs a
/// [GrowthFilterCubit] and a [FlowsReportCubit].
class FlowsReportScreen extends StatelessWidget {
  const FlowsReportScreen({
    required this.today,
    required this.currency,
    required this.onOpenFlow,
    this.branches = const <GrowthBranch>[],
    super.key,
  });

  final DateTime today;
  final String currency;
  final ValueChanged<String> onOpenFlow;
  final List<GrowthBranch> branches;

  static String _sort(MessagesSort s) => switch (s) {
    MessagesSort.flow => GrowthStrings.sortFlow,
    MessagesSort.stops => GrowthStrings.sortStops,
    MessagesSort.read => GrowthStrings.sortRead,
    MessagesSort.replied => GrowthStrings.sortReplied,
  }.tr();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      AppPageHeader(
        title: GrowthStrings.flowsTitle.tr(),
        subtitle: GrowthStrings.entryFlowsHelp.tr(),
        help: GrowthStrings.colHelp.tr(),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSizes.s24),
          child: BlocBuilder<FlowsReportCubit, FlowsReportState>(
            builder: (BuildContext context, FlowsReportState s) => Column(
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
                _body(context, s),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _body(BuildContext context, FlowsReportState s) {
    final Failure? f = s.failure;
    final FlowsReport? r = s.report;
    if (f is NotAllowedFailure) {
      return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
    }
    if (f != null) {
      return AppErrorState(
        message: GrowthStrings.errorTitle.tr(),
        retryLabel: GrowthStrings.errorRetry.tr(),
        onRetry: context.read<FlowsReportCubit>().retry,
      );
    }
    if (r == null) {
      return Semantics(label: GrowthStrings.loading.tr(), child: const AppSkeleton(rows: 6));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        _broughtBack(context, r.broughtBack),
        if (r.online) AppDescription(GrowthStrings.flowsOnline.tr()),
        if (r.isEmpty)
          AppEmptyState(icon: AppIcons.info, title: GrowthStrings.flowsEmpty.tr())
        else ...<Widget>[
          FlowsGroupsTable(report: r, currency: currency, onOpenFlow: onOpenFlow),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: FlowsTableTitle(
                  title: GrowthStrings.messagesTitle.tr(),
                  help: GrowthStrings.messagesHelp.tr(args: <String>['${r.minSent}']),
                ),
              ),
              SizedBox(
                width: 240,
                child: AppSelect<MessagesSort>(
                  key: const ValueKey<String>('growth_messages_sort'),
                  label: GrowthStrings.messagesSort.tr(),
                  help: GrowthStrings.messagesSortHelp.tr(),
                  items: MessagesSort.values,
                  labelOf: _sort,
                  value: s.sort,
                  placeholder: _sort(MessagesSort.flow),
                  onChanged: context.read<FlowsReportCubit>().sort,
                ),
              ),
            ],
          ),
          MessagesTable(messages: s.messages, onOpenFlow: onOpenFlow),
        ],
      ],
    );
  }

  Widget _broughtBack(BuildContext context, BroughtBack b) {
    final AppTypography t = context.type;
    final int? amount = b.amountMinor;
    return AppCard(
      key: const ValueKey<String>('growth_brought_back'),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: GrowthStrings.flowsBroughtBack.counted(
                      (int.tryParse(GrowthFormat.count(b.people)) ?? 0),
                      args: <String>[
                        GrowthFormat.count(b.people),
                        b.sinceStart == null
                            ? AppFormat.emptyValue
                            : GrowthFormat.count(b.sinceStart!),
                      ],
                    ),
                  ),
                  if (amount != null)
                    TextSpan(
                      text:
                          ' ${GrowthStrings.flowsBroughtBackMoney.tr(args: <String>[GrowthFormat.money(amount, currency)])}',
                      style: t.bodyStrong,
                    ),
                ],
              ),
              style: t.body,
            ),
          ),
          AppInfoTip(
            title: GrowthStrings.flowsTitle.tr(),
            body: GrowthStrings.flowsBroughtBackHelp.tr(),
          ),
        ],
      ),
    );
  }
}
