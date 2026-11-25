import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// The people of an ad (FR-023, `AppSideSheet` 560): name, stage, first-touch day, paid in 90 days and in total;
/// each opens the person's profile. 50 a page. Also the figures a narrow table leaves out, and "also touched".
class AdPeopleSheet extends StatefulWidget {
  const AdPeopleSheet({
    required this.ad,
    required this.clinicCurrency,
    required this.onOpenPerson,
    super.key,
  });

  final AdReportRow ad;
  final String clinicCurrency;
  final ValueChanged<String> onOpenPerson;

  static Future<void> show(
    BuildContext context, {
    required AdReportRow ad,
    required String clinicCurrency,
    required ValueChanged<String> onOpenPerson,
  }) => showAppSideSheet<void>(
    context,
    width: 560,
    builder: (_) =>
        AdPeopleSheet(ad: ad, clinicCurrency: clinicCurrency, onOpenPerson: onOpenPerson),
  );

  @override
  State<AdPeopleSheet> createState() => _AdPeopleSheetState();
}

class _AdPeopleSheetState extends State<AdPeopleSheet> {
  static const int _page = 50;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AdReportRow ad = widget.ad;
    final AdFigures f = ad.figures;
    final List<AdPersonRow> people = ad.people;
    String m(int v) => AdCashFormat.money(v, widget.clinicCurrency);
    final String costs = <String>[
      '${AdCashStrings.colCostLead.tr()}: ${f.costPerLeadMinor == null ? '—' : m(f.costPerLeadMinor!)}',
      '${AdCashStrings.colCostBooking.tr()}: ${f.costPerBookingMinor == null ? '—' : m(f.costPerBookingMinor!)}',
      '${AdCashStrings.colCostPaying.tr()}: ${f.costPerPayingMinor == null ? '—' : m(f.costPerPayingMinor!)}',
    ].join(' · ');
    return AppSideSheet(
      key: const ValueKey<String>('adcash_people_sheet'),
      title: AdCashStrings.peopleTitle.tr(args: <String>[ad.name]),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            AdCashStrings.peopleCount.tr(args: <String>['${people.length}']),
            style: context.type.bodyStrong,
          ),
          Text(costs, style: context.type.caption.copyWith(color: c.textSecondary)),
          if (ad.alsoTouched > 0) ...<Widget>[
            Text(AdCashStrings.alsoTouched.tr(args: <String>['${ad.alsoTouched}'])),
            AppDescription(AdCashStrings.alsoTouchedHelp.tr()),
          ],
          if (people.isEmpty)
            AppEmptyState(icon: AppIcons.patients, title: AdCashStrings.peopleEmpty.tr())
          else
            for (final AdPersonRow p in people.take(_shown))
              AppListTile(
                key: ValueKey<String>('adcash_person_${p.contactId}'),
                title: p.name,
                subtitle: Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    AppChip(label: AdCashFormat.stage(p.stage), selected: p.stage == AdStage.paid),
                    Text(
                      '${AdCashStrings.peopleFirstTouch.tr()}: ${AdCashFormat.date(context, p.firstTouch)}',
                    ),
                    Text(
                      '${AdCashStrings.kpiPaid90.tr()}: ${m(p.paid90Minor)} · '
                      '${AdCashStrings.kpiPaidTotal.tr()}: ${m(p.paidTotalMinor)}',
                    ),
                    if (p.returning)
                      AppValueMark(
                        label: AdCashStrings.peopleReturning.tr(),
                        icon: AppIcons.patients,
                        tone: AppTone.info,
                        help: AdCashStrings.whoHelp.tr(),
                      ),
                  ],
                ),
                trailing: Icon(AppIcons.chevronEnd(context), size: 16, color: c.textMuted),
                onPressed: () => widget.onOpenPerson(p.contactId),
              ),
          if (people.length > _shown)
            AppButton(
              key: const ValueKey<String>('adcash_people_more'),
              label: AdCashStrings.peopleMore.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => setState(() => _shown += _page),
            ),
        ],
      ),
    );
  }
}
