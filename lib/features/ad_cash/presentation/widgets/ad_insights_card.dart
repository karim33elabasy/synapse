import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ads_manage_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/ad_insights.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// "What the numbers say" (specs/029 US3): the cost of a patient who came, where people were lost, the best and
/// the weakest ad, and what to do, each in one plain sentence. Worked out on this PC from the report; offline.
class AdInsightsCard extends StatelessWidget {
  const AdInsightsCard({required this.report, required this.insights, this.onAct, super.key});

  final AdReport report;
  final AdInsights insights;

  /// Opens the campaign controls on the advice's campaign; null hides the button (no permission to act here).
  final ValueChanged<AdAdvice>? onAct;

  String _money(int minor) => AdCashFormat.money(minor, report.clinicCurrency);

  String _sentence(AdAdvice a) {
    final String roas = a.roasX1000 == null
        ? AppFormat.emptyValue
        : AdCashFormat.roas(a.roasX1000!);
    return switch (a.kind) {
      AdAdviceKind.pauseNoLeads => AdsManageStrings.advicePauseNoLeads.tr(
        args: <String>[a.name, _money(a.spendClinicMinor)],
      ),
      AdAdviceKind.pauseLosing => AdsManageStrings.advicePauseLosing.tr(
        args: <String>[a.name, _money(a.spendClinicMinor), roas],
      ),
      AdAdviceKind.leadsNotBooking => AdsManageStrings.adviceLeadsNotBooking.counted(
        a.b,
        args: <String>[a.name, '${a.a}', '${a.b}'],
      ),
      AdAdviceKind.noShows => AdsManageStrings.adviceNoShows.counted(
        a.b,
        args: <String>[a.name, '${a.a}', '${a.b}'],
      ),
      AdAdviceKind.moreBudget => AdsManageStrings.adviceMoreBudget.tr(args: <String>[a.name, roas]),
      AdAdviceKind.weakTracking => AdsManageStrings.adviceWeakTracking.counted(
        a.b,
        args: <String>['${a.a}', '${a.b}'],
      ),
    };
  }

  static AppTone _tone(AdAdviceKind k) => switch (k) {
    AdAdviceKind.pauseNoLeads || AdAdviceKind.pauseLosing => AppTone.danger,
    AdAdviceKind.leadsNotBooking || AdAdviceKind.noShows => AppTone.warning,
    AdAdviceKind.moreBudget => AppTone.success,
    AdAdviceKind.weakTracking => AppTone.info,
  };

  static IconData _icon(AdAdviceKind k) => switch (k) {
    AdAdviceKind.pauseNoLeads || AdAdviceKind.pauseLosing => AppIcons.paused,
    AdAdviceKind.moreBudget => AppIcons.play,
    _ => AppIcons.suggestion,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final AdInsights i = insights;
    final AdLeak l = i.leak;
    Widget title(String text, String help) => Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        Flexible(child: Text(text, style: t.bodyStrong)),
        AppInfoTip(title: text, body: help),
      ],
    );
    return AppCard(
      key: const ValueKey<String>('adcash_insights'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.suggestion, size: 18, color: c.primary),
              Flexible(child: Text(AdsManageStrings.insightsTitle.tr(), style: t.title)),
              AppInfoTip(
                title: AdsManageStrings.insightsTitle.tr(),
                body: AdsManageStrings.insightsHelp.tr(),
              ),
            ],
          ),
          Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s4,
                children: <Widget>[
                  title(AdsManageStrings.costPerCame.tr(), AdsManageStrings.costPerCameHelp.tr()),
                  Text(
                    i.costPerCameMinor == null ? AppFormat.emptyValue : _money(i.costPerCameMinor!),
                    key: const ValueKey<String>('adcash_cost_per_came'),
                    style: t.title,
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
              if (l.leads > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSizes.s4,
                  children: <Widget>[
                    title(AdsManageStrings.leakTitle.tr(), AdsManageStrings.leakHelp.tr()),
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s4,
                      children: <Widget>[
                        AppStatusChip(
                          key: const ValueKey<String>('adcash_leak_not_booked'),
                          label: AdsManageStrings.leakNotBooked.counted(
                            l.leads,
                            args: <String>['${l.notBooked}', '${l.leads}'],
                          ),
                          tone: l.notBooked * 2 > l.leads ? AppTone.warning : AppTone.neutral,
                        ),
                        AppStatusChip(
                          label: AdsManageStrings.leakNoShow.tr(args: <String>['${l.noShow}']),
                          tone: l.noShow > 0 ? AppTone.warning : AppTone.neutral,
                        ),
                        AppStatusChip(
                          label: AdsManageStrings.leakNotPaid.tr(
                            args: <String>['${l.cameNotPaid}'],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
          if (i.best != null) Text(_adLine(AdsManageStrings.bestAd, i.best!), style: t.body),
          if (i.worst != null)
            Text(
              _adLine(AdsManageStrings.worstAd, i.worst!),
              style: t.body.copyWith(color: c.textSecondary),
            ),
          Container(height: 1, color: c.border),
          Text(AdsManageStrings.adviceTitle.tr(), style: t.bodyStrong),
          if (i.advice.isEmpty)
            Text(
              AdsManageStrings.adviceNone.tr(),
              key: const ValueKey<String>('adcash_advice_none'),
              style: t.body.copyWith(color: c.textSecondary),
            )
          else
            for (final AdAdvice a in i.advice)
              Row(
                key: ValueKey<String>('adcash_advice_${a.kind.name}_${a.metaId ?? 'all'}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: AppSizes.s2),
                    child: Icon(_icon(a.kind), size: 16, color: toneColors(c, _tone(a.kind)).fg),
                  ),
                  Expanded(child: Text(_sentence(a), style: t.body)),
                  if (a.actionable && onAct != null)
                    AppButton(
                      label: AdsManageStrings.adviceAct.tr(),
                      variant: AppButtonVariant.soft,
                      onPressed: () => onAct!(a),
                    ),
                ],
              ),
        ],
      ),
    );
  }

  String _adLine(String key, AdReportRow ad) => key.tr(
    args: <String>[
      ad.name,
      ad.figures.roasX1000 == null
          ? AppFormat.emptyValue
          : AdCashFormat.roas(ad.figures.roasX1000!),
    ],
  );
}
