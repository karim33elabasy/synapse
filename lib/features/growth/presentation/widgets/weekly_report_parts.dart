import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_delta_chip.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_suggestion_card.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_suggestion_text.dart';

/// The frozen figures of a weekly report with the week before (ui-contract "Weekly reports"): earned with its
/// parts and since the start, then the tiles of FR-041. Money only reaches this widget for reports.money_ads (the
/// whole screen is theirs).
class WeeklyFiguresView extends StatelessWidget {
  const WeeklyFiguresView({required this.report, required this.currency, super.key});

  final WeeklyReport report;
  final String currency;

  Widget _tile(
    String key,
    String label,
    String help,
    WeeklyFigure f,
    String Function(int v) format, {
    bool? goodWhenUp,
    String? footer,
  }) {
    final int? now = f.thisWeek;
    return SizedBox(
      width: 248,
      child: AppKpiTile(
        key: ValueKey<String>('growth_weekly_$key'),
        label: label,
        help: help,
        value: now == null ? AppFormat.emptyValue : format(now),
        mark: now == null || f.before == null
            ? null
            : AppDeltaChip(
                current: now,
                previous: f.before!,
                goodWhenUp: goodWhenUp,
                format: format,
                help: GrowthStrings.weeklyBefore.tr(),
              ),
        footer: footer == null ? null : Text(footer),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String money(int v) => GrowthFormat.money(v, currency);
    String n(int v) => GrowthFormat.count(v);
    String parts() => <String>[
      for (final (String part, String label) in <(String, String)>[
        ('ads', GrowthStrings.partAds),
        ('flows_new', GrowthStrings.partFlows),
        ('brought_back', GrowthStrings.partBack),
      ])
        '${label.tr()} ${GrowthFormat.moneyOrDash(report.earnedPart(part).thisWeek, currency)}',
    ].join(' · ');
    final int? since = report.sinceStartMinor;
    final (String? q, String? qBefore) = report.waQuality;
    String quality(String? v) => switch (v) {
      'high' => GrowthStrings.qualityHigh,
      'medium' => GrowthStrings.qualityMedium,
      'low' => GrowthStrings.qualityLow,
      _ => GrowthStrings.qualityUnknown,
    }.tr();
    return Wrap(
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        _tile(
          'earned',
          GrowthStrings.cardTitle.tr(),
          GrowthStrings.cardSentence.tr(),
          report.earned,
          money,
          goodWhenUp: true,
          footer: since == null
              ? parts()
              : '${parts()}\n${GrowthStrings.cardSinceStart.tr()} ${money(since)}',
        ),
        _tile(
          'leads',
          GrowthStrings.tileLeads.tr(),
          GrowthStrings.tileLeadsHelp.tr(),
          report.figure('leads'),
          n,
          goodWhenUp: true,
        ),
        _tile(
          'bookings',
          GrowthStrings.tileBookings.tr(),
          GrowthStrings.tileBookingsHelp.tr(),
          report.figure('bookings'),
          n,
          goodWhenUp: true,
        ),
        _tile(
          'arrivals',
          GrowthStrings.tileArrivals.tr(),
          GrowthStrings.tileArrivalsHelp.tr(),
          report.figure('arrivals'),
          n,
          goodWhenUp: true,
        ),
        _tile(
          'revenue',
          GrowthStrings.tileRevenue.tr(),
          GrowthStrings.tileRevenueHelp.tr(),
          report.figure('revenue_minor'),
          money,
          goodWhenUp: true,
        ),
        _tile(
          'spend',
          GrowthStrings.tileSpend.tr(),
          GrowthStrings.tileSpendHelp.tr(),
          report.figure('spend_minor'),
          money,
          footer: report.adsConnected ? null : GrowthStrings.dashAdsNotConnected.tr(),
        ),
        _tile(
          'roas',
          GrowthStrings.tileRoas.tr(),
          GrowthStrings.tileRoasHelp.tr(),
          report.figure('roas_x1000'),
          GrowthFormat.roas,
          goodWhenUp: true,
        ),
        _tile(
          'message_cost',
          GrowthStrings.colCost.tr(),
          GrowthStrings.colHelp.tr(),
          report.figure('message_cost_minor'),
          money,
        ),
        _tile(
          'late',
          GrowthStrings.tileUnanswered.tr(),
          GrowthStrings.tileUnansweredHelp.tr(),
          report.figure('unanswered.late_share_permille'),
          GrowthFormat.permille,
          goodWhenUp: false,
          footer: GrowthStrings.tileLateShare.tr(),
        ),
        _tile(
          'noshow',
          GrowthStrings.weeklyNoShow.tr(),
          GrowthStrings.weeklyNoShowHelp.tr(),
          report.figure('noshow_permille'),
          GrowthFormat.permille,
          goodWhenUp: false,
        ),
        SizedBox(
          width: 248,
          child: AppKpiTile(
            key: const ValueKey<String>('growth_weekly_number'),
            label: GrowthStrings.tileWhatsApp.tr(),
            help: GrowthStrings.tileWhatsAppHelp.tr(),
            value: quality(q),
            footer: Text(<String>[GrowthStrings.weeklyBefore.tr(), quality(qBefore)].join(': ')),
          ),
        ),
      ],
    );
  }
}

/// The alerts open during the week and the top 3 suggestions at preparation. A suggestion's button re-checks its
/// rule when pressed ([onSuggestion]); the screen says "No longer needed" when it does not hold any more (FR-042).
class WeeklyListsView extends StatelessWidget {
  const WeeklyListsView({
    required this.report,
    required this.currency,
    required this.onSuggestion,
    super.key,
  });

  final WeeklyReport report;
  final String currency;
  final ValueChanged<Suggestion> onSuggestion;

  static String _alertKey(String kind) => switch (kind) {
    'ad_no_result' => GrowthStrings.alertAdAction,
    'late_messages' => GrowthStrings.alertLateAction,
    'noshow_rising' => GrowthStrings.alertNoShowAction,
    'tracking' => GrowthStrings.alertTrackingAction,
    _ => GrowthStrings.alertQualityAction,
  };

  Widget _title(BuildContext context, String title, String help) => Row(
    spacing: AppSizes.s4,
    children: <Widget>[
      Text(title, style: context.type.title),
      AppInfoTip(title: title, body: help),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        _title(context, GrowthStrings.weeklyAlerts.tr(), GrowthStrings.alertsHelp.tr()),
        if (report.alerts.isEmpty) Text(GrowthStrings.weeklyNoAlerts.tr()),
        for (final WeeklyAlert a in report.alerts)
          AppListTile(
            title: a.subjectLabel == null
                ? _alertKey(a.kind).tr()
                : '${_alertKey(a.kind).tr()} · ${a.subjectLabel}',
            description: a.openedDay == null ? null : AppFormat.date(a.openedDay!, lang),
          ),
        const SizedBox(height: AppSizes.s8),
        _title(context, GrowthStrings.weeklyTop.tr(), GrowthStrings.suggHelp.tr()),
        if (report.suggestions.isEmpty) Text(GrowthStrings.suggNothing.tr()),
        for (final Suggestion s in report.suggestions)
          AppSuggestionCard(
            key: ValueKey<String>('growth_weekly_suggestion_${s.rule.key}'),
            sentence: GrowthSuggestionText.sentence(s),
            money: s.moneyAtStakeMinor == null
                ? null
                : GrowthFormat.money(s.moneyAtStakeMinor!, currency),
            estimate: s.estimate,
            actionLabel: GrowthSuggestionText.action(s),
            askLine: s.button == SuggestionButton.askTeam ? GrowthStrings.suggAskTeam.tr() : null,
            onAction: s.button == SuggestionButton.askTeam ? null : () => onSuggestion(s),
          ),
      ],
    );
  }
}
