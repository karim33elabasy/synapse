import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// The buckets under the tree (FR-019): new people outside the connected ads, with their outcomes and no cost.
class AdCashBuckets extends StatelessWidget {
  const AdCashBuckets({required this.report, super.key});

  final AdReport report;

  @override
  Widget build(BuildContext context) {
    String line(AdFigures f, {bool conversations = true}) => <String>[
      if (conversations) '${AdCashStrings.colConversations.tr()}: ${f.conversations}',
      '${AdCashStrings.kpiLeads.tr()}: ${f.leads}',
      '${AdCashStrings.kpiBooked.tr()}: ${f.booked}',
      '${AdCashStrings.kpiCame.tr()}: ${f.came}',
      '${AdCashStrings.kpiPaying.tr()}: ${f.paying}',
      '${AdCashStrings.kpiPaid90.tr()}: ${AdCashFormat.money(f.paid90Minor, report.clinicCurrency)}',
      '${AdCashStrings.kpiPaidTotal.tr()}: ${AdCashFormat.money(f.paidTotalMinor, report.clinicCurrency)}',
    ].join(' · ');
    final List<(AdBucket, String, String)> rows = <(AdBucket, String, String)>[
      (
        AdBucket.notConnected,
        AdCashStrings.bucketNotConnected,
        AdCashStrings.bucketNotConnectedHelp,
      ),
      (AdBucket.post, AdCashStrings.bucketPost, AdCashStrings.bucketPostHelp),
      (AdBucket.direct, AdCashStrings.bucketDirect, AdCashStrings.bucketDirectHelp),
      (AdBucket.unknown, AdCashStrings.bucketUnknown, AdCashStrings.bucketUnknownHelp),
    ];
    return AppSection(
      key: const ValueKey<String>('adcash_buckets'),
      title: AdCashStrings.bucketsTitle.tr(),
      help: AdCashStrings.bucketsHelp.tr(),
      icon: AppIcons.info,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          for (final (AdBucket b, String label, String help) in rows)
            AppListTile(
              key: ValueKey<String>('adcash_bucket_${b.name}'),
              title: label.tr(),
              description: help.tr(),
              subtitle: Text(
                line(report.buckets[b] ?? const AdFigures(), conversations: b != AdBucket.unknown),
              ),
            ),
        ],
      ),
    );
  }
}
