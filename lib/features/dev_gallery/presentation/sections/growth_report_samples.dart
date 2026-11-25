import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_delta_chip.dart';
import 'package:synapse/core/widgets/app_funnel.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_suggestion_card.dart';

/// Sample content of the specs/019 components, with the growth sample's figures (specs/019-reports/fixtures/
/// expected_growth.json: October 2026 against September). Shared by the gallery and the golden tests.
abstract final class GrowthReportSamples {
  static final NumberFormat _n = NumberFormat.decimalPattern('en');

  static String money(int minor) => _n.format((minor / 100).round());

  /// Up and good, down and bad, neutral, the same, and nothing before.
  static Widget deltas() => Wrap(
    spacing: AppSizes.s8,
    runSpacing: AppSizes.s8,
    children: <Widget>[
      const AppDeltaChip(current: 37, previous: 33, goodWhenUp: true),
      const AppDeltaChip(current: 24, previous: 30, goodWhenUp: true),
      AppDeltaChip(current: 1348550, previous: 1200000, format: money),
      const AppDeltaChip(current: 5, previous: 5, goodWhenUp: false),
      const AppDeltaChip(current: 26, previous: 0, goodWhenUp: true),
    ],
  );

  /// October's funnel of the sample (all sources).
  static Widget funnel() => AppFunnel(
    steps: <AppFunnelBar>[
      AppFunnelBar(label: GrowthStrings.stepLead.tr(), count: 37),
      AppFunnelBar(label: GrowthStrings.stepTalked.tr(), count: 20, skipped: 11),
      AppFunnelBar(label: GrowthStrings.stepReady.tr(), count: 12, skipped: 16),
      AppFunnelBar(label: GrowthStrings.stepBooked.tr(), count: 24),
      AppFunnelBar(label: GrowthStrings.stepArrived.tr(), count: 20),
      AppFunnelBar(label: GrowthStrings.stepPaid.tr(), count: 19),
    ],
    footer: GrowthStrings.funnelMedian.tr(args: <String>['1h']),
    onOpen: (_) {},
  );

  /// Three suggestions (money with "estimate", no money, the "ask" line) and a loading one.
  static Widget suggestions({bool loading = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSizes.s12,
    children: <Widget>[
      AppSuggestionCard(
        icon: AppIcons.phone,
        sentence: GrowthStrings.suggRecallNotBooked.tr(args: <String>['5']),
        money: '${money(400000)} EGP',
        estimate: true,
        actionLabel: GrowthStrings.suggRecallNotBookedAction.tr(),
        onAction: () {},
        onMark: (_) {},
        loading: loading,
      ),
      AppSuggestionCard(
        icon: AppIcons.chat,
        sentence: GrowthStrings.suggChangeMessage.tr(args: <String>['2']),
        actionLabel: GrowthStrings.suggChangeMessageAction.tr(),
        onAction: () {},
        onMark: (_) {},
        loading: loading,
      ),
      AppSuggestionCard(
        icon: AppIcons.clock,
        sentence: GrowthStrings.suggTurnOnReminders.tr(args: <String>['12%']),
        askLine: GrowthStrings.suggAskTeam.tr(),
        onMark: (_) {},
        loading: loading,
      ),
    ],
  );
}
