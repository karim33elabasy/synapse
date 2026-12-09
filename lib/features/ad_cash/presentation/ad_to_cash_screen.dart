import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/ads_manage_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/ad_insights.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ad_cash_cubit.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ads_manager_cubit.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_buckets.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_filter_bar.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_kpis.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_tree.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_insights_card.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_people_sheet.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_services_card.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ads_manage_sheet.dart';

/// Reports › From ad to cash (`/reports/ad-to-cash`, specs/018 T028, ui-contract): what each ad cost and what the
/// people it brought paid, worked out on this PC (offline). Only `reports.money_ads` (the owner and the Synapse
/// team) reaches it; no print or export (R24). Needs an [AdCashCubit]. With an [AdsManagerCubit] above it and
/// [onOpenAdsManager] it also offers the campaign controls (specs/029: pause, resume, daily budget; online).
class AdToCashScreen extends StatelessWidget {
  const AdToCashScreen({
    required this.onOpenPerson,
    required this.nowUtc,
    this.onOpenAdsManager,
    this.onOpenAdsSettings,
    super.key,
  });

  /// Opens Ads Manager in the browser on an ad account (null: the account list). Null hides the campaign controls.
  final ValueChanged<String?>? onOpenAdsManager;

  /// Opens Settings › Ads, where the owner connects the ad accounts (the empty state's button).
  final VoidCallback? onOpenAdsSettings;

  /// The period's figures of every campaign and ad set, for the controls' lines.
  static Map<String, AdFigures> _figures(AdReport? r) => <String, AdFigures>{
    for (final AdReportRow c in r?.campaigns ?? const <AdReportRow>[]) ...<String, AdFigures>{
      'campaign:${c.metaId}': c.figures,
      for (final AdReportRow s in c.children) 'adset:${s.metaId}': s.figures,
    },
  };

  void _manage(BuildContext context, AdCashState s, {String? focus}) {
    AdsManageSheet.show(
      context,
      cubit: context.read<AdsManagerCubit>(),
      figures: _figures(s.report),
      clinicCurrency: s.report?.clinicCurrency ?? s.connection?.clinicCurrency ?? 'EGP',
      onOpenAdsManager: onOpenAdsManager!,
      focusMetaId: focus,
    );
  }

  /// Opens a person's profile from the people sheet (FR-023).
  final ValueChanged<String> onOpenPerson;

  /// The instant now, for the "not updated since" banner.
  final DateTime Function() nowUtc;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdCashCubit, AdCashState>(
      builder: (BuildContext context, AdCashState s) {
        final AdCashCubit cubit = context.read<AdCashCubit>();
        final AdConnection? c = s.connection;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: AdCashStrings.title.tr(),
              subtitle: AdCashStrings.subtitle.tr(),
              help: AdCashStrings.periodHelp.tr(),
              primaryAction: onOpenAdsManager != null && (c?.isConnected ?? false)
                  ? AppButton(
                      key: const ValueKey<String>('adcash_manage'),
                      label: AdsManageStrings.manageOpen.tr(),
                      help: AdsManageStrings.manageOpenHelp.tr(),
                      icon: AppIcons.settings,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _manage(context, s),
                    )
                  : null,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: AppSizes.s24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    if (c != null && !c.isConnected)
                      AppEmptyState(
                        key: const ValueKey<String>('adcash_not_connected'),
                        icon: AppIcons.megaphone,
                        title: AdCashStrings.emptyNotConnected.tr(),
                        body: AdCashStrings.emptyNotConnectedBody.tr(),
                        action: onOpenAdsSettings == null
                            ? null
                            : AppButton(
                                key: const ValueKey<String>('adcash_connect'),
                                label: AdsManageStrings.connectChoose.tr(),
                                onPressed: onOpenAdsSettings,
                              ),
                      )
                    else ...<Widget>[
                      AdCashFilterBar(
                        filter: s.filter,
                        today: cubit.today,
                        onChanged: cubit.setFilter,
                      ),
                      if (c != null) ..._status(context, c),
                      ..._body(context, s, cubit),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The broken or old banner (FR-041), "Spend updated on …" (FR-026), sample data, and the zone line.
  List<Widget> _status(BuildContext context, AdConnection c) {
    final AppColors col = context.colors;
    final String lang = context.locale.languageCode;
    final DateTime? at = c.spendUpdatedAt;
    return <Widget>[
      // A sample clinic says so in a full-width strip above every figure (specs/029 US7): never mistaken for real.
      if (c.isSample)
        AppBanner(
          key: const ValueKey<String>('adcash_sample_banner'),
          message: AdsManageStrings.sampleBanner.tr(),
          icon: AppIcons.sampleData,
          fg: col.info,
          bg: col.infoSoft,
        ),
      if (c.isBroken || c.isStale(nowUtc()))
        AppBanner(
          key: const ValueKey<String>('adcash_banner_old'),
          message: at == null
              ? AdCashStrings.bannerNever.tr()
              : AdCashStrings.bannerOld.tr(args: <String>[AppFormat.date(at.toLocal(), lang)]),
          icon: AppIcons.warning,
          fg: col.warning,
          bg: col.warningSoft,
        ),
      Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (at != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(
                  AdCashStrings.spendUpdated.tr(args: <String>[AppFormat.dateTime(at, lang)]),
                  key: const ValueKey<String>('adcash_spend_updated'),
                  style: context.type.caption.copyWith(color: col.textSecondary),
                ),
                AppInfoTip(body: AdCashStrings.spendUpdatedHelp.tr()),
              ],
            ),
          if (c.isSample)
            AppValueMark(
              key: const ValueKey<String>('adcash_sample'),
              label: AdCashStrings.markSample.tr(),
              icon: AppIcons.sampleData,
              tone: AppTone.info,
              help: AdCashStrings.markSampleHelp.tr(),
            ),
          if (c.otherZone != null)
            Text(
              AdCashStrings.zoneLine.tr(args: <String>[c.otherZone!]),
              style: context.type.caption.copyWith(color: col.textSecondary),
            ),
        ],
      ),
    ];
  }

  List<Widget> _body(BuildContext context, AdCashState s, AdCashCubit cubit) {
    final AdReport? r = s.report;
    if (r == null) {
      if (s.failure != null) {
        return <Widget>[
          AppErrorState(
            message: AdCashStrings.failed.tr(),
            retryLabel: AdCashStrings.retry.tr(),
            onRetry: cubit.retry,
          ),
        ];
      }
      return <Widget>[const AppSkeleton(rows: 6)];
    }
    return <Widget>[
      ..._rates(context, r),
      AdCashKpis(report: r),
      if (!r.isEmpty)
        AdInsightsCard(
          report: r,
          insights: AdInsightsRules.build(r),
          onAct: onOpenAdsManager == null
              ? null
              : (AdAdvice a) => _manage(context, s, focus: a.metaId),
        ),
      if (r.isEmpty)
        AppEmptyState(icon: AppIcons.reports, title: AdCashStrings.noSpendYet.tr())
      else
        AdCashTree(
          report: r,
          onPeople: (AdReportRow ad) => AdPeopleSheet.show(
            context,
            ad: ad,
            clinicCurrency: r.clinicCurrency,
            onOpenPerson: (String id) {
              Navigator.of(context).pop();
              onOpenPerson(id);
            },
          ),
        ),
      AdCashBuckets(report: r),
      if (!r.isEmpty) AdServicesCard(report: r),
    ];
  }

  /// "1 USD = 50.10 EGP (October rate)" for each rate used (FR-022), or "rate not entered".
  List<Widget> _rates(BuildContext context, AdReport r) {
    final String lang = context.locale.languageCode;
    return <Widget>[
      for (final AdRateUse u in r.rates)
        Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            if (u.ratePpm == null)
              AppValueMark(
                label: AdCashStrings.markNoRate.tr(),
                icon: AppIcons.rate,
                tone: AppTone.danger,
                help: AdCashStrings.markNoRateHelp.tr(),
              )
            else ...<Widget>[
              Flexible(
                child: Text(
                  AdCashStrings.rateLine.tr(
                    args: <String>[
                      u.fromCurrency,
                      AdCashFormat.money(u.ratePpm! ~/ 10000, r.clinicCurrency).split(' ').first,
                      r.clinicCurrency,
                      DateFormat.yMMMM(lang).format(u.rateMonth!),
                    ],
                  ),
                  style: context.type.caption,
                ),
              ),
              AppInfoTip(body: AdCashStrings.rateLineHelp.tr()),
              if (u.isLastMonth)
                AppValueMark(
                  label: AdCashStrings.markLastMonthRate.tr(),
                  icon: AppIcons.rate,
                  help: AdCashStrings.markLastMonthRateHelp.tr(),
                ),
            ],
          ],
        ),
    ];
  }
}
