import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';
import 'package:synapse/features/sites/presentation/widgets/report_grid.dart';

/// Settings › Websites › Results (specs/024 US6): "what the page earned you". The range, the headline tiles, the
/// funnel line and a table per page and per source. No person is named anywhere; the money columns exist only when the
/// server sent money (`reports.money_ads`), and one line says why they are missing when it did not.
class SiteReportTab extends StatelessWidget {
  const SiteReportTab({required this.siteUrl, required this.onMakeQr, super.key});

  /// The website's address, for "copy the link" of the empty state.
  final String siteUrl;

  /// Opens the QR codes tab.
  final VoidCallback onMakeQr;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SiteGrowthCubit, SiteGrowthState>(
      builder: (BuildContext context, SiteGrowthState s) {
        final SiteReport? r = s.report;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            _RangeBar(s: s),
            if (r == null && s.reportFailure == null)
              const AppSkeleton(rows: 4)
            else if (r == null)
              AppErrorState(
                message: SitesStrings.repFailed.tr(),
                retryLabel: SitesStrings.retry.tr(),
                onRetry: context.read<SiteGrowthCubit>().loadReport,
              )
            else if (r.isEmpty)
              _Empty(siteUrl: siteUrl, onMakeQr: onMakeQr)
            else
              _Report(r: r, busy: s.busy == GrowthBusy.report),
          ],
        );
      },
    );
  }
}

class _RangeBar extends StatefulWidget {
  const _RangeBar({required this.s});

  final SiteGrowthState s;

  @override
  State<_RangeBar> createState() => _RangeBarState();
}

class _RangeBarState extends State<_RangeBar> {
  final TextEditingController _from = TextEditingController();
  final TextEditingController _to = TextEditingController();
  bool _bad = false;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _show(SiteGrowthCubit cubit) {
    final DateTime? a = DateInput.parse(_from.text);
    final DateTime? b = DateInput.parse(_to.text);
    final bool ok = a != null && b != null && SiteGrowthCubit.validRange(a, b);
    setState(() => _bad = !ok);
    if (ok) {
      cubit.showCustom(a, b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
    final AppColors c = context.colors;
    final SiteGrowthState s = widget.s;
    final String lang = context.locale.languageCode;
    final DateFormat f = DateFormat.yMMMd(lang);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppSegmented<ReportRange>(
          key: const ValueKey<String>('sites_range'),
          segments: <AppSegment<ReportRange>>[
            AppSegment<ReportRange>(
              value: ReportRange.thisMonth,
              label: SitesStrings.rangeThisMonth.tr(),
            ),
            AppSegment<ReportRange>(
              value: ReportRange.lastMonth,
              label: SitesStrings.rangeLastMonth.tr(),
            ),
            AppSegment<ReportRange>(value: ReportRange.last90, label: SitesStrings.range90.tr()),
            AppSegment<ReportRange>(
              value: ReportRange.custom,
              label: SitesStrings.rangeCustom.tr(),
            ),
          ],
          value: s.range,
          onChanged: cubit.pickRange,
        ),
        if (s.range == ReportRange.custom)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s12,
                children: <Widget>[
                  Expanded(
                    child: AppDateField(
                      key: const ValueKey<String>('sites_range_from'),
                      controller: _from,
                      label: SitesStrings.rangeFrom.tr(),
                      placeholder: DateInput.format(DateTime(2026, 1, 31)),
                    ),
                  ),
                  Expanded(
                    child: AppDateField(
                      key: const ValueKey<String>('sites_range_to'),
                      controller: _to,
                      label: SitesStrings.rangeTo.tr(),
                      placeholder: DateInput.format(DateTime(2026, 1, 31)),
                    ),
                  ),
                ],
              ),
              if (_bad)
                Text(
                  SitesStrings.rangeBad.tr(),
                  key: const ValueKey<String>('sites_range_bad'),
                  style: context.type.caption.copyWith(color: c.danger),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('sites_range_show'),
                  label: SitesStrings.rangeShow.tr(),
                  variant: AppButtonVariant.secondary,
                  isLoading: s.busy == GrowthBusy.report,
                  onPressed: () => _show(cubit),
                ),
              ),
            ],
          )
        else if (s.from != null && s.to != null)
          Text(
            '${f.format(s.from!)} - ${f.format(s.to!)}',
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.siteUrl, required this.onMakeQr});

  final String siteUrl;
  final VoidCallback onMakeQr;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      key: const ValueKey<String>('sites_report_empty'),
      icon: AppIcons.reports,
      title: SitesStrings.repEmptyTitle.tr(),
      body: SitesStrings.repEmptyBody.tr(),
      action: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        alignment: WrapAlignment.center,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('sites_report_copy'),
            label: SitesStrings.repEmptyCopy.tr(),
            icon: AppIcons.copy,
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: siteUrl));
              if (context.mounted) {
                AppToast.show(context, message: SitesStrings.copied.tr());
              }
            },
          ),
          AppButton(
            key: const ValueKey<String>('sites_report_make_qr'),
            label: SitesStrings.repEmptyQr.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.secondary,
            onPressed: onMakeQr,
          ),
        ],
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.r, required this.busy});

  final SiteReport r;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final NumberFormat n = NumberFormat.decimalPattern(context.locale.languageCode);
    final ReportTotals t = r.totals;
    final String? cash = r.money && t.paidMinor != null
        ? '${MoneyFormat.amount(Money(t.paidMinor!, CurrencyCode.of(r.currency)))} ${r.currency}'
        : null;
    return Opacity(
      opacity: busy ? 0.6 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final (String, String) k in <(String, String)>[
                (SitesStrings.tileVisits, n.format(t.visits)),
                (SitesStrings.tileRequests, n.format(t.requests)),
                (SitesStrings.tileBooked, n.format(t.booked)),
                (SitesStrings.tileCame, n.format(t.came)),
                if (cash != null) (SitesStrings.tileCash, cash),
                if (t.waClicks > 0) (SitesStrings.tileWaClicks, n.format(t.waClicks)),
                if (t.callClicks > 0) (SitesStrings.tileCallClicks, n.format(t.callClicks)),
              ])
                SizedBox(
                  width: 200,
                  child: AppKpiTile(
                    label: k.$1.tr(),
                    value: k.$2,
                    help: SitesStrings.tileHelp.tr(),
                  ),
                ),
            ],
          ),
          Text(
            SitesStrings.repFunnel.tr(
              args: <String>[
                n.format(t.visits),
                n.format(t.requests),
                n.format(t.booked),
                n.format(t.came),
              ],
            ),
            key: const ValueKey<String>('sites_funnel'),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          if (r.stillCounting)
            AppBanner(
              key: const ValueKey<String>('sites_still_counting'),
              message: SitesStrings.stillCounting.tr(),
              icon: AppIcons.info,
              fg: c.info,
              bg: c.infoSoft,
            ),
          if (!r.money)
            Text(
              SitesStrings.noMoney.tr(),
              key: const ValueKey<String>('sites_no_money'),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          _PagesTable(r: r),
          if (r.campaigns.isNotEmpty) _CampaignsTable(r: r),
        ],
      ),
    );
  }
}

/// A figure cell: Western digits, grouped.
Widget _num(BuildContext context, String text) => Text(
  text,
  textDirection: TextDirection.ltr,
  style: context.type.numeric(context.type.body).copyWith(color: context.colors.textPrimary),
);

String _money(SiteReport r, int? minor) =>
    minor == null ? '-' : MoneyFormat.amount(Money(minor, CurrencyCode.of(r.currency)));

class _PagesTable extends StatelessWidget {
  const _PagesTable({required this.r});

  final SiteReport r;

  @override
  Widget build(BuildContext context) {
    final NumberFormat n = NumberFormat.decimalPattern(context.locale.languageCode);
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final List<ReportPage> rows =
        r.pages.where((ReportPage p) => !p.removed || p.visits > 0 || p.requests > 0).toList()
          ..sort((ReportPage a, ReportPage b) {
            final int x = b.booked.compareTo(a.booked);
            return x != 0 ? x : b.requests.compareTo(a.requests);
          });
    return AppSection(
      key: const ValueKey<String>('sites_report_pages'),
      title: SitesStrings.pagesTitle.tr(),
      icon: AppIcons.reports,
      child: ReportGrid<ReportPage>(
        first: ReportColumn<ReportPage>(
          label: SitesStrings.colPage.tr(),
          width: 160,
          cell: (BuildContext context, ReportPage p) => Wrap(
            spacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(p.titleIn(lang), style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
              if (p.variant != null)
                AppStatusChip(
                  label: (p.variant == 'b' ? SitesStrings.variantB : SitesStrings.variantA).tr(),
                  tone: AppTone.info,
                ),
            ],
          ),
        ),
        columns: <ReportColumn<ReportPage>>[
          ReportColumn<ReportPage>(
            label: SitesStrings.tileVisits.tr(),
            cell: (BuildContext context, ReportPage p) => _num(context, n.format(p.visits)),
          ),
          ReportColumn<ReportPage>(
            label: SitesStrings.tileRequests.tr(),
            cell: (BuildContext context, ReportPage p) => _num(context, n.format(p.requests)),
          ),
          ReportColumn<ReportPage>(
            label: SitesStrings.tileBooked.tr(),
            cell: (BuildContext context, ReportPage p) => _num(context, n.format(p.booked)),
          ),
          ReportColumn<ReportPage>(
            label: SitesStrings.tileCame.tr(),
            cell: (BuildContext context, ReportPage p) => _num(context, n.format(p.came)),
          ),
          if (r.money)
            ReportColumn<ReportPage>(
              label: SitesStrings.colPaid.tr(),
              width: 112,
              cell: (BuildContext context, ReportPage p) => _num(context, _money(r, p.paidMinor)),
            ),
        ],
        rows: rows,
      ),
    );
  }
}

class _CampaignsTable extends StatelessWidget {
  const _CampaignsTable({required this.r});

  final SiteReport r;

  static String _kind(CampaignKind k) => switch (k) {
    CampaignKind.qr => SitesStrings.kindQr,
    CampaignKind.ad => SitesStrings.kindAd,
    CampaignKind.utm => SitesStrings.kindUtm,
    CampaignKind.none => SitesStrings.kindNone,
  };

  @override
  Widget build(BuildContext context) {
    final NumberFormat n = NumberFormat.decimalPattern(context.locale.languageCode);
    final AppColors c = context.colors;
    final List<ReportCampaign> rows = <ReportCampaign>[...r.campaigns]
      ..sort((ReportCampaign a, ReportCampaign b) {
        final int x = b.booked.compareTo(a.booked);
        return x != 0 ? x : b.requests.compareTo(a.requests);
      });
    return AppSection(
      key: const ValueKey<String>('sites_report_sources'),
      title: SitesStrings.sourcesTitle.tr(),
      icon: AppIcons.reports,
      child: ReportGrid<ReportCampaign>(
        first: ReportColumn<ReportCampaign>(
          label: SitesStrings.colSource.tr(),
          width: 180,
          cell: (BuildContext context, ReportCampaign k) => Wrap(
            spacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppStatusChip(label: _kind(k.kind).tr(), tone: AppTone.neutral),
              Text(
                k.kind == CampaignKind.none ? SitesStrings.directName.tr() : (k.name ?? k.key),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
            ],
          ),
        ),
        columns: <ReportColumn<ReportCampaign>>[
          ReportColumn<ReportCampaign>(
            label: SitesStrings.tileRequests.tr(),
            cell: (BuildContext context, ReportCampaign k) => _num(context, n.format(k.requests)),
          ),
          ReportColumn<ReportCampaign>(
            label: SitesStrings.tileBooked.tr(),
            cell: (BuildContext context, ReportCampaign k) => _num(context, n.format(k.booked)),
          ),
          ReportColumn<ReportCampaign>(
            label: SitesStrings.tileCame.tr(),
            cell: (BuildContext context, ReportCampaign k) => _num(context, n.format(k.came)),
          ),
          if (r.money) ...<ReportColumn<ReportCampaign>>[
            ReportColumn<ReportCampaign>(
              label: SitesStrings.colPaid.tr(),
              width: 112,
              cell: (BuildContext context, ReportCampaign k) =>
                  _num(context, _money(r, k.paidMinor)),
            ),
            ReportColumn<ReportCampaign>(
              label: SitesStrings.colSpend.tr(),
              width: 112,
              cell: (BuildContext context, ReportCampaign k) => k.kind == CampaignKind.ad
                  ? _num(context, _money(r, k.spendMinor))
                  : _num(context, '-'),
            ),
            ReportColumn<ReportCampaign>(
              label: SitesStrings.colReturn.tr(),
              cell: (BuildContext context, ReportCampaign k) => _num(
                context,
                k.kind == CampaignKind.ad && k.returnX != null
                    ? '×${NumberFormat('0.0', 'en').format(k.returnX)}'
                    : '-',
              ),
            ),
          ],
        ],
        rows: rows,
      ),
    );
  }
}
