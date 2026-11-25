import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// The key figures on top of the report (specs/018 ui-contract "Key figures"): spend, new leads, booked, paying
/// patients, paid in 90 days, ROAS, and the tracking tile with its bar and its numbers in words.
class AdCashKpis extends StatelessWidget {
  const AdCashKpis({required this.report, this.loading = false, super.key});

  final AdReport report;
  final bool loading;

  static Widget stillCounting() => AppValueMark(
    label: AdCashStrings.markStillCounting.tr(),
    icon: AppIcons.stillCounting,
    tone: AppTone.warning,
    help: AdCashStrings.markStillCountingHelp.tr(),
  );

  @override
  Widget build(BuildContext context) {
    final AdFigures a = report.account;
    final String spendCcy = report.accountCurrency ?? report.clinicCurrency;
    Widget tile(
      String key,
      String label,
      String help,
      String value, {
      Widget? mark,
      Widget? footer,
    }) => SizedBox(
      width: AppSizes.s64 * 3,
      child: AppKpiTile(
        key: ValueKey<String>('adcash_kpi_$key'),
        label: label,
        help: help,
        value: value,
        mark: mark,
        footer: footer,
        loading: loading,
      ),
    );
    return Wrap(
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        tile(
          'spend',
          AdCashStrings.kpiSpend.tr(),
          AdCashStrings.kpiSpendHelp.tr(),
          report.accountCurrency == null ? '—' : AdCashFormat.money(a.spendMinor, spendCcy),
          mark: report.mayChange
              ? AppValueMark(
                  label: AdCashStrings.markMayChange.tr(),
                  icon: AppIcons.mayChange,
                  tone: AppTone.info,
                  help: AdCashStrings.markMayChangeHelp.tr(),
                )
              : null,
        ),
        tile('leads', AdCashStrings.kpiLeads.tr(), AdCashStrings.kpiLeadsHelp.tr(), '${a.leads}'),
        tile(
          'booked',
          AdCashStrings.kpiBooked.tr(),
          AdCashStrings.kpiBookedHelp.tr(),
          '${a.booked}',
        ),
        tile(
          'paying',
          AdCashStrings.kpiPaying.tr(),
          AdCashStrings.kpiPayingHelp.tr(),
          '${a.paying}',
        ),
        tile(
          'paid_90',
          AdCashStrings.kpiPaid90.tr(),
          AdCashStrings.kpiPaid90Help.tr(),
          AdCashFormat.money(a.paid90Minor, report.clinicCurrency),
          mark: report.stillCounting ? stillCounting() : null,
        ),
        tile(
          'roas',
          AdCashStrings.kpiRoas.tr(),
          AdCashStrings.kpiRoasHelp.tr(),
          a.roasX1000 == null ? '—' : AdCashFormat.roas(a.roasX1000!),
          mark: a.roasX1000 == null && a.dashes['roas_x1000'] != null
              ? Text(
                  AdCashFormat.dashReason(a.dashes['roas_x1000']!),
                  style: context.type.caption.copyWith(color: context.colors.textSecondary),
                )
              : null,
        ),
        tile(
          'tracking',
          AdCashStrings.kpiTracking.tr(),
          AdCashStrings.kpiTrackingHelp.tr(),
          '${report.knownAd} / ${report.newPeople}',
          footer: _TrackingBar(report: report),
        ),
      ],
    );
  }
}

/// The tracking bar (decoration only) and the same numbers in words for screen readers and colour-blind eyes.
class _TrackingBar extends StatelessWidget {
  const _TrackingBar({required this.report});

  final AdReport report;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int total = report.newPeople;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        if (total > 0)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.rSm),
              child: SizedBox(
                height: AppSizes.s8,
                child: Row(
                  children: <Widget>[
                    if (report.knownAd > 0)
                      Expanded(
                        flex: report.knownAd,
                        child: ColoredBox(color: c.primary),
                      ),
                    if (report.direct > 0)
                      Expanded(
                        flex: report.direct,
                        child: ColoredBox(color: c.info),
                      ),
                    if (report.unknown > 0)
                      Expanded(
                        flex: report.unknown,
                        child: ColoredBox(color: c.borderControl),
                      ),
                  ],
                ),
              ),
            ),
          ),
        Text(
          '${AdCashStrings.trackingKnownAd.tr()} ${report.knownAd} · ${AdCashStrings.trackingDirect.tr()} '
          '${report.direct} · ${AdCashStrings.trackingUnknown.tr()} ${report.unknown}',
          style: context.type.caption.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }
}
