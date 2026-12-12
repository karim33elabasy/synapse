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
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/growth/domain/entities/roas_card.dart';
import 'package:synapse/features/growth/domain/rules/roas_rules.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// The plain ROAS card (specs/023 US4): "Every 1 pound you spent on ads brought you back X pounds" for the period, the
/// spend against what new patients from ads paid, and the campaigns best first; or why it cannot be said yet (Meta not
/// connected, no spend, no rate). Built only for `reports.money_ads`.
class RoasCardView extends StatelessWidget {
  const RoasCardView({
    required this.card,
    required this.periodLabel,
    required this.currency,
    this.onOpenDetail,
    super.key,
  });

  final RoasCard card;
  final String periodLabel;
  final String currency;

  /// Opens From ad to cash; null hides the button.
  final VoidCallback? onOpenDetail;

  /// The currency's everyday word in Arabic ("جنيه"); its code in English ("EGP", which needs no plural) and when the
  /// clinic's currency has no word.
  static String currencyWord(String code, {required bool english}) => english
      ? code.toUpperCase()
      : switch (code.toUpperCase()) {
          'EGP' => GrowthStrings.roasCurrencyEgp.tr(),
          'SAR' => GrowthStrings.roasCurrencySar.tr(),
          'AED' => GrowthStrings.roasCurrencyAed.tr(),
          'QAR' => GrowthStrings.roasCurrencyQar.tr(),
          'OMR' => GrowthStrings.roasCurrencyOmr.tr(),
          'KWD' || 'BHD' || 'JOD' => GrowthStrings.roasCurrencyDinar.tr(),
          'USD' => GrowthStrings.roasCurrencyUsd.tr(),
          _ => code,
        };

  /// ROAS × 1000 as the money one unit brought back, "3.40" (Western digits, as every amount in Growth).
  static String backPerUnit(int roasX1000) {
    final int h = RoasRules.backPerUnitHundredths(roasX1000);
    final String sign = h < 0 ? '-' : '';
    final int a = h.abs();
    return '$sign${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    if (card.state == RoasState.notConnected) {
      return AppCard(
        key: const ValueKey<String>('growth_roas_card'),
        child: AppEmptyState(
          key: const ValueKey<String>('growth_roas_not_connected'),
          icon: AppIcons.megaphone,
          title: GrowthStrings.roasNotConnected.tr(),
          body: GrowthStrings.roasNotConnectedBody.tr(),
        ),
      );
    }
    final String word = currencyWord(currency, english: context.locale.languageCode == 'en');
    final String headline = switch (card.state) {
      RoasState.ready => GrowthStrings.roasSentence.tr(
        args: <String>[word, backPerUnit(card.roasX1000 ?? 0), word],
      ),
      RoasState.noRate => GrowthStrings.roasNoRate.tr(),
      _ => GrowthStrings.roasNoSpend.tr(),
    };
    return AppCard(
      key: const ValueKey<String>('growth_roas_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Text(GrowthStrings.roasTitle.tr(args: <String>[periodLabel]), style: t.title),
                  AppInfoTip(body: GrowthStrings.roasHelp.tr()),
                ],
              ),
              if (onOpenDetail != null)
                AppButton(
                  key: const ValueKey<String>('growth_roas_open'),
                  label: GrowthStrings.roasOpen.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: onOpenDetail,
                ),
            ],
          ),
          Text(
            headline,
            key: const ValueKey<String>('growth_roas_sentence'),
            style: t.headline.copyWith(
              color: card.state == RoasState.ready ? c.textPrimary : c.textSecondary,
            ),
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                GrowthStrings.roasSpentPaid.tr(
                  args: <String>[
                    GrowthFormat.moneyOrDash(card.spendMinor, currency),
                    GrowthFormat.money(card.revenueMinor, currency),
                  ],
                ),
                key: const ValueKey<String>('growth_roas_spent_paid'),
                style: t.bodyStrong,
              ),
              if (card.stillCounting)
                AppValueMark(
                  label: GrowthStrings.stillCounting.tr(),
                  icon: AppIcons.stillCounting,
                  tone: AppTone.info,
                  help: GrowthStrings.roasStillCounting.tr(),
                ),
            ],
          ),
          if (card.campaigns.isNotEmpty) ...<Widget>[
            Text(GrowthStrings.roasCampaigns.tr(), style: t.label.copyWith(color: c.textSecondary)),
            _CampaignRow.header(context),
            for (final RoasCampaign x in card.campaigns)
              _CampaignRow(campaign: x, currency: currency),
            if (card.moreCampaigns > 0)
              Text(
                GrowthStrings.roasMore.counted(card.moreCampaigns),
                style: t.caption.copyWith(color: c.textSecondary),
              ),
          ],
        ],
      ),
    );
  }
}

/// One line of the short campaign list: name, spent, brought back, return.
class _CampaignRow extends StatelessWidget {
  const _CampaignRow({required this.campaign, required this.currency}) : _header = false;

  const _CampaignRow._header() : campaign = null, currency = '', _header = true;

  static Widget header(BuildContext context) => const _CampaignRow._header();

  final RoasCampaign? campaign;
  final String currency;
  final bool _header;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final TextStyle style = _header ? t.caption.copyWith(color: c.textSecondary) : t.body;
    final RoasCampaign? x = campaign;
    Widget cell(String text, {int flex = 2, bool end = true}) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: style,
        textAlign: end ? TextAlign.end : TextAlign.start,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          cell(x?.name ?? GrowthStrings.roasColCampaign.tr(), flex: 4, end: false),
          cell(
            x == null
                ? GrowthStrings.roasColSpent.tr()
                : GrowthFormat.moneyOrDash(x.spendMinor, currency),
          ),
          cell(
            x == null
                ? GrowthStrings.roasColBack.tr()
                : GrowthFormat.money(x.revenueMinor, currency),
          ),
          cell(
            x == null
                ? GrowthStrings.roasColReturn.tr()
                : x.roasX1000 == null
                ? AppFormat.emptyValue
                : GrowthFormat.roas(x.roasX1000!),
            flex: 1,
          ),
        ],
      ),
    );
  }
}
