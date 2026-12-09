import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ads_manage_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// "What ad patients paid for" (specs/029 US3): collected money of the period's new ad patients by service, most
/// money first. Offline, from this PC's invoices and payments.
class AdServicesCard extends StatelessWidget {
  const AdServicesCard({required this.report, super.key});

  final AdReport report;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final TextStyle head = t.caption.copyWith(color: c.textSecondary);
    return AppCard(
      key: const ValueKey<String>('adcash_services'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Flexible(child: Text(AdsManageStrings.servicesTitle.tr(), style: t.title)),
              AppInfoTip(
                title: AdsManageStrings.servicesTitle.tr(),
                body: AdsManageStrings.servicesHelp.tr(),
              ),
            ],
          ),
          if (report.services.isEmpty)
            Text(
              AdsManageStrings.servicesEmpty.tr(),
              style: t.body.copyWith(color: c.textSecondary),
            )
          else ...<Widget>[
            Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: Text(AdsManageStrings.servicesColService.tr(), style: head),
                ),
                Expanded(
                  child: Text(
                    AdsManageStrings.servicesColPeople.tr(),
                    style: head,
                    textAlign: TextAlign.end,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    AdsManageStrings.servicesColCollected.tr(),
                    style: head,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            for (final AdServiceRow s in report.services)
              Row(
                key: ValueKey<String>('adcash_service_${s.itemId ?? s.name}'),
                spacing: AppSizes.s12,
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: Text(
                      s.name.isEmpty ? AdsManageStrings.servicesOther.tr() : s.name,
                      style: t.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        s.people.toString(),
                        style: t.body,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        AdCashFormat.money(s.collectedMinor, report.clinicCurrency),
                        style: t.bodyStrong,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
