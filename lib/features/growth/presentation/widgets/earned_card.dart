import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';
import 'package:synapse/features/growth/presentation/widgets/how_counted_sheet.dart';

/// The "Synapse earned you" card (specs/019 ui-contract, FR-009 to FR-017): the chosen period and since the start
/// with the people behind each, the three parts, "still counting", what was spent through Synapse and the figure
/// after it, the plain sentence, **How is this counted?** and "since the start, prepared on …". Built only for
/// `reports.money_ads`.
class EarnedCardView extends StatelessWidget {
  const EarnedCardView({
    required this.card,
    required this.periodLabel,
    required this.currency,
    required this.onOpenDetail,
    super.key,
  });

  final EarnedCard card;

  /// "October 2026", "1 Nov 2026 – 25 Nov 2026".
  final String periodLabel;
  final String currency;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    final EarnedSummary p = card.period;
    final EarnedSummary? since = card.sinceStart;
    String m(int v) => GrowthFormat.money(v, currency);
    String people(int n) => GrowthStrings.cardPeople.counted(n);
    Widget still(EarnedSummary s) => s.stillCounting
        ? AppValueMark(
            label: GrowthStrings.stillCounting.tr(),
            icon: AppIcons.stillCounting,
            tone: AppTone.info,
            help: GrowthStrings.stillCountingHelp.tr(),
          )
        : const SizedBox.shrink();
    return AppCard(
      key: const ValueKey<String>('growth_earned_card'),
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Text(GrowthStrings.cardTitle.tr(), style: t.title),
              Wrap(
                spacing: AppSizes.s8,
                children: <Widget>[
                  AppButton(
                    key: const ValueKey<String>('growth_how_counted_button'),
                    label: GrowthStrings.howCounted.tr(),
                    variant: AppButtonVariant.ghost,
                    icon: AppIcons.info,
                    onPressed: () => HowCountedSheet.show(context),
                  ),
                  AppButton(
                    key: const ValueKey<String>('growth_earned_open'),
                    label: GrowthStrings.earnedOpenDetail.tr(),
                    variant: AppButtonVariant.secondary,
                    help: GrowthStrings.earnedOpenDetailHelp.tr(),
                    onPressed: onOpenDetail,
                  ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              SizedBox(
                width: 280,
                child: AppKpiTile(
                  key: const ValueKey<String>('growth_earned_period'),
                  label: GrowthStrings.cardThisPeriod.tr(args: <String>[periodLabel]),
                  value: m(p.totalMinor),
                  help: GrowthStrings.cardSentence.tr(),
                  footer: Text(
                    people(p.totalPeople),
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                  mark: still(p),
                ),
              ),
              SizedBox(
                width: 280,
                child: since == null
                    ? AppKpiTile(
                        label: GrowthStrings.cardTitle.tr(),
                        value: AppFormat.emptyValue,
                        help: GrowthStrings.startsWhenConnected.tr(),
                      )
                    : AppKpiTile(
                        key: const ValueKey<String>('growth_earned_since'),
                        label: GrowthStrings.cardSinceStart.tr(
                          args: <String>[AppFormat.date(card.startDate!, lang)],
                        ),
                        value: m(since.totalMinor),
                        help: GrowthStrings.preparedHelp.tr(),
                        footer: Text(
                          people(since.totalPeople),
                          style: t.caption.copyWith(color: c.textSecondary),
                        ),
                        mark: still(since),
                      ),
              ),
            ],
          ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final (EarnedPart part, String label, String help)
                  in <(EarnedPart, String, String)>[
                    (EarnedPart.ads, GrowthStrings.partAds, GrowthStrings.partAdsHelp),
                    (EarnedPart.flowsNew, GrowthStrings.partFlows, GrowthStrings.partFlowsHelp),
                    (EarnedPart.broughtBack, GrowthStrings.partBack, GrowthStrings.partBackHelp),
                  ])
                SizedBox(
                  width: 220,
                  child: AppKpiTile(
                    key: ValueKey<String>('growth_part_${part.key}'),
                    label: label.tr(),
                    value: m(p.part(part).amountMinor),
                    help: help.tr(),
                    footer: Text(
                      people(p.part(part).people),
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                  ),
                ),
            ],
          ),
          _SpentLine(summary: p, currency: currency),
          Text(GrowthStrings.cardSentence.tr(), style: t.body.copyWith(color: c.textSecondary)),
          if (card.startDate == null)
            Text(
              GrowthStrings.startsWhenConnected.tr(),
              style: t.caption.copyWith(color: c.textSecondary),
            )
          else if (card.preparedAt != null)
            Row(
              spacing: AppSizes.s4,
              children: <Widget>[
                Flexible(
                  child: Text(
                    GrowthStrings.preparedOn.tr(
                      args: <String>[AppFormat.dateTime(card.preparedAt!, lang)],
                    ),
                    key: const ValueKey<String>('growth_prepared_on'),
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                ),
                AppInfoTip(body: GrowthStrings.preparedHelp.tr()),
              ],
            ),
        ],
      ),
    );
  }
}

/// "Spent through Synapse … → after it …" with the marks for last month's rate, no rate or no ad connection.
class _SpentLine extends StatelessWidget {
  const _SpentLine({required this.summary, required this.currency});

  final EarnedSummary summary;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final EarnedSummary s = summary;
    return Wrap(
      key: const ValueKey<String>('growth_spent_line'),
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          GrowthStrings.spentLine.tr(
            args: <String>[
              GrowthFormat.moneyOrDash(s.spentMinor, currency),
              GrowthFormat.moneyOrDash(s.afterSpendMinor, currency),
            ],
          ),
          style: context.type.bodyStrong,
        ),
        AppInfoTip(body: GrowthStrings.spentHelp.tr()),
        if (!s.adsConnected)
          Text(
            GrowthStrings.dashAdsNotConnected.tr(),
            style: context.type.caption.copyWith(color: c.textSecondary),
          ),
        if (s.messageRate == MessageRate.lastMonth)
          AppValueMark(
            label: GrowthStrings.lastMonthRate.tr(),
            icon: AppIcons.info,
            help: GrowthStrings.spentHelp.tr(),
          ),
        if (s.messageRate == MessageRate.missing || s.spendAdsMinor == null)
          AppValueMark(
            label: GrowthStrings.noRate.tr(),
            icon: AppIcons.info,
            tone: AppTone.warning,
            help: GrowthStrings.noRateHelp.tr(),
          ),
      ],
    );
  }
}
