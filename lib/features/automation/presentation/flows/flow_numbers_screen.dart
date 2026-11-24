import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/core/widgets/app_step_funnel.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/rules/flow_suggestions.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_numbers_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_coach.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_numbers_parts.dart';

/// The flow screen (`/automation/flows/:id/numbers`, ui-contract "Flow screen"): key figures over 7, 30 or 90 days
/// (money "after the flow" = payments within 120 days of entering), the funnel by step with skipped and expired by
/// reason, the people inside (50 a page, **Stop for this person**) and the A/B block.
class FlowNumbersScreen extends StatelessWidget {
  const FlowNumbersScreen({required this.flowId, super.key});

  final String flowId;

  static String _skipped(Map<String, int> by) => by.entries
      .map((MapEntry<String, int> e) => '${e.value} ${FlowLabels.reason(e.key)}')
      .join(' · ');

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FlowNumbersCubit, FlowNumbersState>(
      builder: (BuildContext context, FlowNumbersState s) {
        final FlowNumbers? n = s.numbers;
        final String lang = context.locale.languageCode;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_from_numbers'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.automationFlow(flowId)),
              ),
              title: AutomationStrings.flowNumbersTitle.tr(args: <String>[n?.flowName(lang) ?? '']),
              help: AutomationStrings.flowNumbersHelp.tr(),
            ),
            AppSegmented<int>(
              key: const ValueKey<String>('numbers_period'),
              segments: <AppSegment<int>>[
                for (final int d in const <int>[7, 30, 90])
                  AppSegment<int>(
                    value: d,
                    label: AutomationStrings.flowLastDays.tr(args: <String>['$d']),
                  ),
              ],
              value: s.days,
              onChanged: context.read<FlowNumbersCubit>().period,
            ),
            const SizedBox(height: AppSizes.s16),
            Expanded(
              child: n == null
                  ? const AppSkeleton(rows: 4)
                  : SingleChildScrollView(child: _body(context, n, s.page)),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, FlowNumbers n, int page) {
    final String money = MoneyFormat.amount(Money(n.paidMinor, CurrencyCode.of(n.currency)));
    final String flow = n.flowName(context.locale.languageCode);
    final List<StepNumbers> messages = <StepNumbers>[
      for (final StepNumbers x in n.steps)
        if (x.kind == 'message') x,
    ];
    final List<StepNumbers> withSkips = <StepNumbers>[
      for (final StepNumbers x in n.steps)
        if (x.skippedTotal > 0 || x.expired > 0) x,
    ];
    final List<FlowSuggestion> suggestions = FlowSuggestions.of(n.steps, n.sides);
    String label(StepNumbers x) =>
        '${x.number == 0 ? '–' : x.number} · ${AppStepKind.fromCode(x.kind).word}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            FlowFigure(label: AutomationStrings.flowFigEntered.tr(), value: '${n.entered}'),
            FlowFigure(label: AutomationStrings.flowFigGoal.tr(), value: '${n.goal}'),
            FlowFigure(label: AutomationStrings.flowFigBooked.tr(), value: '${n.booked}'),
            FlowFigure(
              label: AutomationStrings.flowFigMoney.tr(),
              value: money,
              tip: AutomationStrings.flowFigMoneyTip.tr(),
            ),
            // Spend never shows on clinic screens (owner decision 2): only the owner's line in
            // Settings › Messaging rules and the Synapse team's admin console.
          ],
        ),
        if (suggestions.isNotEmpty)
          AppSection(
            title: AutomationStrings.coachSuggestionsTitle.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final FlowSuggestion x in suggestions)
                  AppDescription(
                    FlowCoach.suggestion(x, <String, int>{
                      for (final StepNumbers st in n.steps)
                        if (st.number > 0) st.stepKey: st.number,
                    }),
                  ),
              ],
            ),
          ),
        AppSection(
          title: AutomationStrings.funnelTitle.tr(),
          child: messages.isEmpty
              ? AppDescription(AutomationStrings.flowNoNumbers.tr())
              : AppStepFunnel(
                  steps: <AppFunnelStep>[
                    for (final StepNumbers x in messages)
                      AppFunnelStep(
                        label: label(x),
                        sent: x.sent,
                        delivered: x.delivered,
                        read: x.read,
                        replied: x.replied,
                        skipped: x.skippedTotal == 0 ? null : _skipped(x.skipped),
                      ),
                  ],
                ),
        ),
        if (withSkips.isNotEmpty)
          AppSection(
            title: AutomationStrings.flowSkippedTitle.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final StepNumbers x in withSkips)
                  AppDescription(
                    AutomationStrings.flowSkippedLine.tr(
                      args: <String>[
                        label(x),
                        <String>[
                          if (x.skippedTotal > 0) _skipped(x.skipped),
                          if (x.expired > 0)
                            AutomationStrings.funnelExpired.tr(args: <String>['${x.expired}']),
                        ].join(' · '),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (n.sides.isNotEmpty)
          AppSection(
            title: AutomationStrings.flowAbTitle.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final SplitSide side in n.sides)
                  AppDescription(
                    AutomationStrings.flowAbLine.tr(
                      args: <String>[
                        (side.side == 'a' ? AutomationStrings.laneA : AutomationStrings.laneB).tr(),
                        '${side.entered}',
                        '${side.replied}',
                        '${side.booked}',
                      ],
                    ),
                  ),
              ],
            ),
          ),
        AppSection(
          title: AutomationStrings.flowInsideTitle.tr(args: <String>['${n.insideTotal}']),
          child: PeopleInsideTable(numbers: n, page: page, flow: flow),
        ),
      ],
    );
  }
}
