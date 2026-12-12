import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_tree_table.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';

/// Sample content of the specs/018 components: the recorded sample account of October 2026 (the figures of
/// specs/018-ad-to-cash/fixtures/expected_report.json). Shared by the gallery and the golden tests.
abstract final class AdCashSamples {
  static final NumberFormat _n = NumberFormat.decimalPattern('en');

  /// A figure that cannot be computed (FR-021); its reason is in the tooltip.
  static const String dash = '—';

  static String money(int minor) => _n.format((minor / 100).round());

  static String roas(int x1000) => '×${(x1000 / 1000).toStringAsFixed(1)}';

  static Widget marks() => Wrap(
    spacing: AppSizes.s8,
    runSpacing: AppSizes.s8,
    children: <Widget>[
      AppValueMark(
        label: AdCashStrings.markMayChange.tr(),
        icon: AppIcons.mayChange,
        tone: AppTone.info,
        help: AdCashStrings.markMayChangeHelp.tr(),
      ),
      AppValueMark(
        label: AdCashStrings.markStillCounting.tr(),
        icon: AppIcons.stillCounting,
        tone: AppTone.warning,
        help: AdCashStrings.markStillCountingHelp.tr(),
      ),
      AppValueMark(
        label: AdCashStrings.markSample.tr(),
        icon: AppIcons.sampleData,
        tone: AppTone.info,
        help: AdCashStrings.markSampleHelp.tr(),
      ),
      AppValueMark(
        label: AdCashStrings.markLastMonthRate.tr(),
        icon: AppIcons.rate,
        help: AdCashStrings.markLastMonthRateHelp.tr(),
      ),
      AppValueMark(
        label: AdCashStrings.markNoRate.tr(),
        icon: AppIcons.rate,
        tone: AppTone.danger,
        help: AdCashStrings.markNoRateHelp.tr(),
      ),
      AppValueMark(
        label: AdCashStrings.markRemoved.tr(),
        icon: AppIcons.removedAtMeta,
        help: AdCashStrings.markRemovedHelp.tr(),
      ),
    ],
  );

  static Widget kpis(BuildContext context, {bool loading = false}) {
    final AppColors c = context.colors;
    Widget tile(String label, String help, String value, {Widget? mark, Widget? footer}) =>
        SizedBox(
          width: AppSizes.s64 * 3,
          child: AppKpiTile(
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
        tile(AdCashStrings.kpiSpend.tr(), AdCashStrings.kpiSpendHelp.tr(), '${money(1348550)} EGP'),
        tile(AdCashStrings.kpiLeads.tr(), AdCashStrings.kpiLeadsHelp.tr(), '32'),
        tile(
          AdCashStrings.kpiPaid90.tr(),
          AdCashStrings.kpiPaid90Help.tr(),
          '${money(2450000)} EGP',
          mark: AppValueMark(
            label: AdCashStrings.markStillCounting.tr(),
            icon: AppIcons.stillCounting,
            tone: AppTone.warning,
          ),
        ),
        tile(AdCashStrings.kpiRoas.tr(), AdCashStrings.kpiRoasHelp.tr(), roas(1817)),
        tile(
          AdCashStrings.kpiTracking.tr(),
          AdCashStrings.kpiTrackingHelp.tr(),
          '35 / 39',
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s4,
            children: <Widget>[
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSizes.rSm),
                  child: SizedBox(
                    height: AppSizes.s8,
                    child: Row(
                      children: <Widget>[
                        Expanded(flex: 35, child: ColoredBox(color: c.primary)),
                        Expanded(flex: 2, child: ColoredBox(color: c.info)),
                        Expanded(flex: 2, child: ColoredBox(color: c.borderControl)),
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                '${AdCashStrings.trackingKnownAd.tr()} 35 · ${AdCashStrings.trackingDirect.tr()} 2 · '
                '${AdCashStrings.trackingUnknown.tr()} 2',
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static List<AppTreeColumn> columns() => <AppTreeColumn>[
    AppTreeColumn(label: AdCashStrings.kpiSpend.tr(), help: AdCashStrings.kpiSpendHelp.tr()),
    AppTreeColumn(
      label: AdCashStrings.kpiLeads.tr(),
      help: AdCashStrings.kpiLeadsHelp.tr(),
      width: 96,
      optional: true,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiPaying.tr(),
      help: AdCashStrings.kpiPayingHelp.tr(),
      width: 120,
    ),
    AppTreeColumn(
      label: AdCashStrings.kpiPaid90.tr(),
      help: AdCashStrings.kpiPaid90Help.tr(),
      width: 136,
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
      width: 104,
    ),
  ];

  static AppTreeRow _row(
    String id,
    String title,
    List<int?> v, {
    List<AppTreeRow> children = const <AppTreeRow>[],
    String? subtitle,
    List<Widget> marks = const <Widget>[],
    bool pinned = false,
  }) {
    Widget n(int? x, String Function(int) f) => x == null
        ? Tooltip(message: AdCashStrings.dashNoPaying.tr(), child: const Text(dash))
        : Text(f(x), textDirection: TextDirection.ltr);
    return AppTreeRow(
      id: id,
      title: title,
      subtitle: subtitle,
      marks: marks,
      pinned: pinned,
      children: children,
      sortValues: v,
      cells: <Widget>[
        n(v[0], money),
        n(v[1], (int x) => '$x'),
        n(v[2], (int x) => '$x'),
        n(v[3], money),
        n(v[4], money),
        n(v[5], roas),
      ],
    );
  }

  static List<AppTreeRow> rows() => <AppTreeRow>[
    _row(
      'c1',
      'New patients — Oct',
      <int?>[590550, 17, 8, 1350000, 73819, 2286],
      children: <AppTreeRow>[
        _row(
          's1',
          'Cairo 25–55',
          <int?>[465000, 13, 6, 1040000, 77500, 2237],
          children: <AppTreeRow>[
            _row('a1', 'First visit offer', <int?>[
              310000,
              8,
              4,
              770000,
              77500,
              2484,
            ], subtitle: AdCashStrings.alsoTouched.counted(1)),
            _row('a2', 'Clinic tour video', <int?>[155000, 5, 2, 270000, 77500, 1742]),
          ],
        ),
        _row('s2', 'Giza 30–60', <int?>[125550, 4, 2, 310000, 62775, 2469]),
      ],
    ),
    _row(
      'c2',
      'Treatment plans — Oct',
      <int?>[479000, 9, 5, 1000000, 95800, 2088],
      children: <AppTreeRow>[
        _row(
          's4',
          'Adults',
          <int?>[200000, 3, 2, 350000, 100000, 1750],
          children: <AppTreeRow>[
            _row(
              'a6',
              'Evening hours',
              <int?>[200000, 3, 2, 350000, 100000, 1750],
              marks: <Widget>[
                AppValueMark(label: AdCashStrings.markRemoved.tr(), icon: AppIcons.removedAtMeta),
              ],
            ),
          ],
        ),
        _row('s3', 'Parents', <int?>[279000, 6, 3, 650000, 93000, 2330]),
      ],
    ),
    _row('c3', 'Seasonal — Oct', <int?>[279000, 6, 4, 100000, 69750, 358]),
    _row('total', AdCashStrings.title.tr(), <int?>[
      1348550,
      32,
      17,
      2450000,
      79326,
      1817,
    ], pinned: true),
  ];

  static Widget tree() => AppTreeTable(
    nameLabel: AdCashStrings.colName.tr(),
    nameHelp: AdCashStrings.colNameHelp.tr(),
    columns: columns(),
    rows: rows(),
    initiallyExpanded: const <String>{'c1', 's1', 'c2', 's4'},
    semanticLabel: AdCashStrings.title.tr(),
  );
}
