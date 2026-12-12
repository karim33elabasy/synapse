import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_tree_table.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/presentation/widgets/ad_cash_format.dart';

/// The campaign → ad set → ad tree with the totals row last (specs/018 ui-contract "Tree table"). Narrow widths
/// keep the name, spend, paying, paid in 90 days and ROAS; the rest is in the ad's people sheet.
class AdCashTree extends StatelessWidget {
  const AdCashTree({required this.report, required this.onPeople, super.key});

  final AdReport report;

  /// Opens the people of an ad (FR-023).
  final ValueChanged<AdReportRow> onPeople;

  static List<AppTreeColumn> columns() => <AppTreeColumn>[
    AppTreeColumn(
      label: AdCashStrings.kpiSpend.tr(),
      help: AdCashStrings.kpiSpendHelp.tr(),
      width: 136,
    ),
    AppTreeColumn(
      label: AdCashStrings.colConversations.tr(),
      help: AdCashStrings.colConversationsHelp.tr(),
      width: 128,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiLeads.tr(),
      help: AdCashStrings.kpiLeadsHelp.tr(),
      width: 96,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiBooked.tr(),
      help: AdCashStrings.kpiBookedHelp.tr(),
      width: 96,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiCame.tr(),
      help: AdCashStrings.kpiCameHelp.tr(),
      width: 88,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiPaying.tr(),
      help: AdCashStrings.kpiPayingHelp.tr(),
      width: 112,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiPaid90.tr(),
      help: AdCashStrings.kpiPaid90Help.tr(),
      width: 144,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiPaidTotal.tr(),
      help: AdCashStrings.kpiPaidTotalHelp.tr(),
      width: 144,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.colCostLead.tr(),
      help: AdCashStrings.colCostLeadHelp.tr(),
      width: 128,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.colCostBooking.tr(),
      help: AdCashStrings.colCostBookingHelp.tr(),
      width: 136,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.colCostPaying.tr(),
      help: AdCashStrings.colCostPayingHelp.tr(),
      width: 160,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiRoas.tr(),
      help: AdCashStrings.kpiRoasHelp.tr(),
      width: 96,
    ),
  ];

  AppTreeRow _row(
    String id,
    String title,
    AdFigures f, {
    String? spendCurrency,
    List<AppTreeRow> children = const <AppTreeRow>[],
    List<Widget> marks = const <Widget>[],
    String? subtitle,
    Widget? trailing,
    bool pinned = false,
  }) {
    final String ccy = report.clinicCurrency;
    final String sCcy = spendCurrency ?? report.accountCurrency ?? ccy;
    String m(int v) => AdCashFormat.money(v, ccy);
    final String conv = f.metaConversations == null
        ? '${f.conversations}'
        : '${f.conversations} (${f.metaConversations})';
    return AppTreeRow(
      id: id,
      title: title,
      subtitle: subtitle,
      marks: marks,
      trailing: trailing,
      pinned: pinned,
      children: children,
      sortValues: <Comparable<Object>?>[
        f.spendMinor,
        f.conversations,
        f.leads,
        f.booked,
        f.came,
        f.paying,
        f.paid90Minor,
        f.paidTotalMinor,
        f.costPerLeadMinor,
        f.costPerBookingMinor,
        f.costPerPayingMinor,
        f.roasX1000,
      ],
      cells: <Widget>[
        AdCashFormat.cell(AdCashFormat.money(f.spendMinor, sCcy)),
        AdCashFormat.cell(conv),
        AdCashFormat.cell('${f.leads}'),
        AdCashFormat.cell('${f.booked}'),
        AdCashFormat.cell('${f.came}'),
        AdCashFormat.cell('${f.paying}'),
        AdCashFormat.cell(m(f.paid90Minor)),
        AdCashFormat.cell(m(f.paidTotalMinor)),
        AdCashFormat.optional(f, 'cost_per_lead_minor', f.costPerLeadMinor, m),
        AdCashFormat.optional(f, 'cost_per_booking_minor', f.costPerBookingMinor, m),
        AdCashFormat.optional(f, 'cost_per_paying_minor', f.costPerPayingMinor, m),
        AdCashFormat.optional(f, 'roas_x1000', f.roasX1000, AdCashFormat.roas),
      ],
    );
  }

  List<Widget> _marks(AdReportRow r) => <Widget>[
    if (r.removedAtMeta)
      AppValueMark(
        label: AdCashStrings.markRemoved.tr(),
        icon: AppIcons.removedAtMeta,
        help: AdCashStrings.markRemovedHelp.tr(),
      ),
    if (r.lastMonthRate)
      AppValueMark(
        label: AdCashStrings.markLastMonthRate.tr(),
        icon: AppIcons.rate,
        help: AdCashStrings.markLastMonthRateHelp.tr(),
      ),
    if (r.figures.dashes.values.contains(AdDash.noRate))
      AppValueMark(
        label: AdCashStrings.markNoRate.tr(),
        icon: AppIcons.rate,
        tone: AppTone.danger,
        help: AdCashStrings.markNoRateHelp.tr(),
      ),
  ];

  AppTreeRow _tree(AdReportRow r) => _row(
    '${r.level.name}:${r.metaId}',
    r.name,
    r.figures,
    spendCurrency: r.currency,
    marks: _marks(r),
    subtitle: r.alsoTouched > 0 ? AdCashStrings.alsoTouched.counted(r.alsoTouched) : null,
    trailing: r.level == AdLevel.ad
        ? AppIconButton(
            key: ValueKey<String>('adcash_people_${r.metaId}'),
            icon: AppIcons.patients,
            tooltip: AdCashStrings.peopleTitle.tr(args: <String>[r.name]),
            onPressed: () => onPeople(r),
          )
        : null,
    children: <AppTreeRow>[for (final AdReportRow c in r.children) _tree(c)],
  );

  @override
  Widget build(BuildContext context) => AppTreeTable(
    key: const ValueKey<String>('adcash_tree'),
    nameLabel: AdCashStrings.colName.tr(),
    nameHelp: AdCashStrings.colNameHelp.tr(),
    nameWidth: 340,
    semanticLabel: AdCashStrings.title.tr(),
    // Campaigns and ad sets start open, so every ad is in view (the mock-up); each closes with ← / →.
    initiallyExpanded: <String>{
      for (final AdReportRow c in report.campaigns) ...<String>{
        '${c.level.name}:${c.metaId}',
        for (final AdReportRow s in c.children) '${s.level.name}:${s.metaId}',
      },
    },
    columns: columns(),
    rows: <AppTreeRow>[
      for (final AdReportRow c in report.campaigns) _tree(c),
      _row('totals', AdCashStrings.totals.tr(), report.account, pinned: true),
    ],
  );
}
