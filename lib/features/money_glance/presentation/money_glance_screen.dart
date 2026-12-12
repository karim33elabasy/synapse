import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/strings/money_glance_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';
import 'package:synapse/features/money_glance/presentation/manager/money_glance_cubit.dart';
import 'package:synapse/features/money_glance/presentation/widgets/glance_filters.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// Where the leaks lead. Each is null when the member may not take that action (it is then hidden).
class GlanceActions {
  const GlanceActions({
    this.collect,
    this.openDebts,
    this.openNotInvoiced,
    this.openReview,
    this.openCashDays,
    this.openVendors,
    this.instalments,
  });

  /// The instalments leak for a branch (specs/032 §D: overdue with Collect, due this week). Null hides it.
  final Widget Function(String? branchId)? instalments;

  final Future<void> Function(BuildContext context, String contactId)? collect;
  final void Function(GlanceRange range)? openDebts;
  final void Function(GlanceRange range)? openNotInvoiced;
  final VoidCallback? openReview;
  final void Function(GlanceRange range)? openCashDays;
  final VoidCallback? openVendors;
}

/// The owner's 30-second money view (accounts round 2): the period's figures as tiles, who earned
/// it (per doctor, per service), and the money slipping away, each line with what to do.
/// Needs a [MoneyGlanceCubit] above it.
class MoneyGlanceScreen extends StatelessWidget {
  const MoneyGlanceScreen({
    required this.currency,
    this.actions = const GlanceActions(),
    this.onBack,
    super.key,
  });

  final String currency;
  final GlanceActions actions;
  final VoidCallback? onBack;

  /// Rows shown per list before "and N more".
  static const int listed = 5;

  static const List<ReportPeriodPreset> presets = <ReportPeriodPreset>[
    ReportPeriodPreset.today,
    ReportPeriodPreset.thisWeek,
    ReportPeriodPreset.thisMonth,
    ReportPeriodPreset.lastMonth,
  ];

  @override
  Widget build(BuildContext context) {
    final MoneyGlanceCubit cubit = context.read<MoneyGlanceCubit>();
    final ReportText text = ReportText(
      languageCode: context.locale.languageCode,
      currency: currency,
    );
    return BlocBuilder<MoneyGlanceCubit, GlanceState<MoneyGlance>>(
      builder: (BuildContext context, GlanceState<MoneyGlance> s) {
        final MoneyGlance? g = s.data;
        final Widget body;
        if (g != null) {
          body = _Body(
            glance: g,
            text: text,
            actions: actions,
            range: GlanceRange(
              fromDay: s.period.fromDay,
              toDay: s.period.toDay,
              branchId: s.branchId,
            ),
          );
        } else if (s.failure != null) {
          body = AppErrorState(
            message: MoneyGlanceStrings.failed.tr(),
            retryLabel: MoneyGlanceStrings.retry.tr(),
            onRetry: cubit.retry,
          );
        } else {
          body = const AppSkeleton(rows: 6);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: MoneyGlanceStrings.title.tr(),
              help: MoneyGlanceStrings.help.tr(),
              leading: onBack == null
                  ? null
                  : AppButton(
                      key: const ValueKey<String>('glance_back'),
                      label: MoneyGlanceStrings.back.tr(),
                      icon: AppIcons.back(context),
                      variant: AppButtonVariant.ghost,
                      onPressed: onBack,
                    ),
            ),
            GlanceFilters<MoneyGlance>(cubit: cubit, state: s, text: text, presets: presets),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: SingleChildScrollView(child: body)),
          ],
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.glance,
    required this.text,
    required this.actions,
    required this.range,
  });

  final MoneyGlance glance;
  final ReportText text;
  final GlanceActions actions;
  final GlanceRange range;

  Widget _tile(String key, String label, int minor, String help, {Widget? footer}) => SizedBox(
    width: 220,
    child: AppKpiTile(
      key: ValueKey<String>('glance_$key'),
      label: label,
      value: text.money(minor),
      help: help,
      footer: footer,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final MoneyGlance g = glance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s24,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            _tile(
              'collected',
              MoneyGlanceStrings.collected.tr(),
              g.collectedMinor,
              MoneyGlanceStrings.collectedHelp.tr(),
            ),
            _tile(
              'billed',
              MoneyGlanceStrings.billed.tr(),
              g.billedMinor,
              MoneyGlanceStrings.billedHelp.tr(),
            ),
            _tile(
              'outstanding',
              MoneyGlanceStrings.outstanding.tr(),
              g.outstandingMinor,
              MoneyGlanceStrings.outstandingHelp.tr(),
            ),
            _tile(
              'expenses',
              MoneyGlanceStrings.expenses.tr(),
              g.expensesMinor,
              MoneyGlanceStrings.expensesHelp.tr(),
            ),
            _tile(
              'doctors',
              MoneyGlanceStrings.doctors.tr(),
              g.doctorsMinor,
              MoneyGlanceStrings.doctorsHelp.tr(),
            ),
            _tile('net', MoneyGlanceStrings.net.tr(), g.netMinor, MoneyGlanceStrings.netHelp.tr()),
            _tile(
              'vendors',
              // Vendors belong to the whole clinic: said when a branch is chosen.
              range.branchId == null
                  ? MoneyGlanceStrings.vendors.tr()
                  : '${MoneyGlanceStrings.vendors.tr()} · ${InstalmentStrings.glanceScope.tr()}',
              g.vendorsOwedMinor,
              range.branchId == null
                  ? MoneyGlanceStrings.vendorsHelp.tr()
                  : '${MoneyGlanceStrings.vendorsHelp.tr()}\n${InstalmentStrings.glanceScopeHelp.tr()}',
              footer: actions.openVendors == null
                  ? null
                  : AppButton(
                      key: const ValueKey<String>('glance_vendors_open'),
                      label: MoneyGlanceStrings.openList.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: actions.openVendors,
                    ),
            ),
          ],
        ),
        _Leaks(glance: g, text: text, actions: actions, range: range),
        if (actions.instalments != null) actions.instalments!(range.branchId),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final Widget doctors = _Ranked(
              keyName: 'glance_by_doctor',
              title: MoneyGlanceStrings.byDoctor.tr(),
              rows: g.byDoctor,
              text: text,
            );
            final Widget services = _Ranked(
              keyName: 'glance_by_service',
              title: MoneyGlanceStrings.byService.tr(),
              rows: g.byService,
              text: text,
            );
            if (box.maxWidth < 760) {
              return Column(spacing: AppSizes.s16, children: <Widget>[doctors, services]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s16,
              children: <Widget>[
                Expanded(child: doctors),
                Expanded(child: services),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Collections per doctor or per service, the biggest first.
class _Ranked extends StatelessWidget {
  const _Ranked({
    required this.keyName,
    required this.title,
    required this.rows,
    required this.text,
  });

  final String keyName;
  final String title;
  final List<GlanceAmount> rows;
  final ReportText text;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    final AppColors c = context.colors;
    final int more = rows.length - MoneyGlanceScreen.listed;
    return AppSection(
      key: ValueKey<String>(keyName),
      title: title,
      help: MoneyGlanceStrings.byDoctorHelp.tr(),
      child: rows.isEmpty
          ? Text(MoneyGlanceStrings.nothing.tr(), style: t.body.copyWith(color: c.textMuted))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final GlanceAmount a in rows.take(MoneyGlanceScreen.listed))
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(text.label(a.label), style: t.body)),
                      Text(text.money(a.amountMinor), style: t.body),
                    ],
                  ),
                if (more > 0)
                  Text(
                    MoneyGlanceStrings.more.tr(args: <String>['$more']),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ),
    );
  }
}

/// The money slipping away: unpaid invoices (oldest first, "Collect" each), visits not invoiced,
/// operations waiting for a decision (held ones too), cash days that did not match.
class _Leaks extends StatelessWidget {
  const _Leaks({
    required this.glance,
    required this.text,
    required this.actions,
    required this.range,
  });

  final MoneyGlance glance;
  final ReportText text;
  final GlanceActions actions;
  final GlanceRange range;

  Widget _head(
    BuildContext context, {
    required String id,
    required String title,
    required String desc,
    String? action,
    VoidCallback? onAction,
  }) {
    final AppTypography t = context.type;
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(AppIcons.warning, size: 18, color: context.colors.warning),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s4,
            children: <Widget>[
              Text(title, style: t.body.copyWith(fontWeight: FontWeight.w600)),
              Text(desc, style: t.caption.copyWith(color: context.colors.textMuted)),
            ],
          ),
        ),
        if (action != null && onAction != null)
          AppButton(
            key: ValueKey<String>('glance_leak_$id'),
            label: action,
            variant: AppButtonVariant.secondary,
            onPressed: onAction,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final MoneyGlance g = glance;
    final AppTypography t = context.type;
    final List<Widget> parts = <Widget>[
      if (g.owing.isNotEmpty) ...<Widget>[
        _head(
          context,
          id: 'unpaid',
          title: MoneyGlanceStrings.unpaid.tr(),
          desc: MoneyGlanceStrings.unpaidDesc.counted(
            g.owing.length,
            args: <String>['${g.owing.length}', text.money(g.outstandingMinor)],
          ),
          action: MoneyGlanceStrings.seeDebts.tr(),
          onAction: actions.openDebts == null ? null : () => actions.openDebts!(range),
        ),
        for (final OwingPatient o in g.owing.take(MoneyGlanceScreen.listed))
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSizes.s32),
            child: Row(
              key: ValueKey<String>('glance_owing_${o.contactId}'),
              spacing: AppSizes.s12,
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${text.label(o.patient)} · '
                    '${MoneyGlanceStrings.since.tr(args: <String>[text.date(o.oldestDay)])}',
                    style: t.body,
                  ),
                ),
                Text(text.money(o.owedMinor), style: t.body),
                if (actions.collect != null)
                  AppButton(
                    key: ValueKey<String>('glance_collect_${o.contactId}'),
                    label: MoneyGlanceStrings.collect.tr(),
                    help: MoneyGlanceStrings.collectHelp.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => unawaited(actions.collect!(context, o.contactId)),
                  ),
              ],
            ),
          ),
        if (g.owing.length > MoneyGlanceScreen.listed)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSizes.s32),
            child: Text(
              MoneyGlanceStrings.more.tr(
                args: <String>['${g.owing.length - MoneyGlanceScreen.listed}'],
              ),
              style: t.caption.copyWith(color: context.colors.textMuted),
            ),
          ),
      ],
      if (g.notInvoiced.isNotEmpty)
        _head(
          context,
          id: 'not_invoiced',
          title: MoneyGlanceStrings.notInvoiced.tr(),
          desc: MoneyGlanceStrings.notInvoicedDesc.counted(
            g.notInvoiced.length,
            args: <String>['${g.notInvoiced.length}', text.money(g.notInvoicedMinor)],
          ),
          action: MoneyGlanceStrings.openList.tr(),
          onAction: actions.openNotInvoiced == null ? null : () => actions.openNotInvoiced!(range),
        ),
      if (g.review.open > 0)
        _head(
          context,
          id: 'held',
          title: MoneyGlanceStrings.held.tr(),
          desc: range.branchId == null
              ? MoneyGlanceStrings.heldDesc.counted(
                  g.review.open,
                  args: <String>['${g.review.open}', '${g.review.held}'],
                )
              : '${MoneyGlanceStrings.heldDesc.counted(g.review.open, args: <String>['${g.review.open}', '${g.review.held}'])}'
                    ' · ${InstalmentStrings.glanceScope.tr()}',
          action: MoneyGlanceStrings.openReview.tr(),
          onAction: actions.openReview,
        ),
      if (g.unassigned.count > 0)
        _head(
          context,
          id: 'unassigned',
          title: MoneyGlanceStrings.unassigned.tr(),
          desc: MoneyGlanceStrings.unassignedDesc.counted(
            g.unassigned.count,
            args: <String>['${g.unassigned.count}', text.money(g.unassigned.totalMinor)],
          ),
        ),
      if (g.cashDifferences.isNotEmpty)
        _head(
          context,
          id: 'cash',
          title: MoneyGlanceStrings.cash.tr(),
          desc: MoneyGlanceStrings.cashDesc.counted(
            g.cashDifferences.length,
            args: <String>['${g.cashDifferences.length}', text.money(g.cashDifferenceMinor)],
          ),
          action: MoneyGlanceStrings.openCash.tr(),
          onAction: actions.openCashDays == null ? null : () => actions.openCashDays!(range),
        ),
    ];
    return AppSection(
      key: const ValueKey<String>('glance_leaks'),
      title: MoneyGlanceStrings.leaks.tr(),
      icon: AppIcons.warning,
      help: MoneyGlanceStrings.leaksHelp.tr(),
      child: parts.isEmpty
          ? Text(
              MoneyGlanceStrings.leaksNone.tr(),
              key: const ValueKey<String>('glance_no_leaks'),
              style: t.body.copyWith(color: context.colors.textMuted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s12,
              children: parts,
            ),
    );
  }
}
