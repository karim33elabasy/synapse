import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/manager/report_cubit.dart';
import 'package:synapse/features/reports/presentation/report_exports.dart';
import 'package:synapse/features/reports/presentation/report_labels.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';
import 'package:synapse/features/reports/presentation/widgets/report_bar_chart.dart';
import 'package:synapse/features/reports/presentation/widgets/report_export_menu.dart';
import 'package:synapse/features/reports/presentation/widgets/report_filter_bar.dart';
import 'package:synapse/features/reports/presentation/widgets/report_table_view.dart';

/// One page for any report (T053, research R8): the filters, the table with its totals or a bar
/// chart, and Print / PDF / Excel. The screen and both files are made from the same table, so the
/// numbers are the same everywhere (FR-024). Needs a [ReportCubit] above it.
class ReportPage extends StatefulWidget {
  const ReportPage({
    required this.spec,
    required this.currency,
    required this.exporter,
    required this.onBack,
    this.onOpenRow,
    super.key,
  });

  /// Opens what a tapped row points at (an open cash day, QA2 F44); null: rows do nothing.
  final void Function(BuildContext context, String openId)? onOpenRow;

  final ReportSpec<Object?> spec;

  /// The clinic's currency code.
  final String currency;
  final ReportExporter exporter;
  final VoidCallback onBack;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

enum _View { table, chart }

class _ReportPageState extends State<ReportPage> {
  _View _view = _View.table;

  @override
  Widget build(BuildContext context) {
    final ReportText text = ReportText(
      languageCode: context.locale.languageCode,
      currency: widget.currency,
    );
    return BlocBuilder<ReportCubit, ReportState>(
      builder: (BuildContext context, ReportState s) {
        final ReportTable? t = s.table;
        final bool chart =
            t != null && t.chartLabel != null && t.chartValue != null && t.rows.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('report_back'),
                icon: AppIcons.chevronStart(context),
                tooltip: ReportStrings.backToReports.tr(),
                onPressed: widget.onBack,
              ),
              title: widget.spec.titleKey.tr(),
              subtitle: periodText(s.filter.period, text),
              help: widget.spec.hintKey.tr(),
              primaryAction: ReportExportMenu(
                exporter: widget.exporter,
                table: t,
                text: text,
                fileName: '${widget.spec.id}-${s.filter.fromDay}-${s.filter.toDay}',
                heading: () => _heading(s, text),
              ),
            ),
            AppCard(
              padding: const EdgeInsets.all(AppSizes.s16),
              child: ReportFilterBar(spec: widget.spec, state: s, text: text),
            ),
            const SizedBox(height: AppSizes.s16),
            if (chart)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppSegmented<_View>(
                    key: const ValueKey<String>('report_view'),
                    help: ReportStrings.viewHelp.tr(),
                    segments: <AppSegment<_View>>[
                      AppSegment<_View>(value: _View.table, label: ReportStrings.viewTable.tr()),
                      AppSegment<_View>(value: _View.chart, label: ReportStrings.viewChart.tr()),
                    ],
                    value: _view,
                    onChanged: (_View v) => setState(() => _view = v),
                  ),
                ),
              ),
            Expanded(child: _body(context, s, text, chart)),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, ReportState s, ReportText text, bool chart) {
    final ReportTable? t = s.table;
    if (t == null) {
      if (s.failure != null) {
        return AppErrorState(
          message: ReportStrings.failed.tr(),
          retryLabel: ReportStrings.retry.tr(),
          onRetry: context.read<ReportCubit>().retry,
        );
      }
      return const AppSkeleton(rows: 8);
    }
    if (t.rows.isEmpty) {
      return AppEmptyState(
        key: const ValueKey<String>('report_empty'),
        icon: reportIcon(widget.spec.id),
        figure: HairlineFigureKind.plot,
        title: ReportStrings.empty.tr(),
        body: ReportStrings.emptyHint.tr(),
      );
    }
    if (chart && _view == _View.chart) {
      return SingleChildScrollView(
        child: ReportBarChart(table: t, text: text),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (t.truncated)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: AppBanner(
              message: ReportStrings.truncated.tr(),
              icon: AppIcons.info,
              fg: context.colors.info,
              bg: context.colors.infoSoft,
            ),
          ),
        Expanded(
          child: ReportTableView(
            table: t,
            text: text,
            onOpenRow: widget.onOpenRow == null
                ? null
                : (String id) => widget.onOpenRow!(context, id),
          ),
        ),
      ],
    );
  }

  ReportHeading _heading(ReportState s, ReportText text) {
    final ReportFilter f = s.filter;
    final ReportOptions o = s.options;
    String? nameIn(List<ReportChoice> list, String? id) {
      for (final ReportChoice c in list) {
        if (c.id == id) {
          return text.label(c.label);
        }
      }
      return null;
    }

    final String? branch = nameIn(o.branches, f.branchId);
    final String? doctor = nameIn(o.doctors, f.doctorId);
    final String? member = nameIn(o.members, f.memberId);
    final ReportGroupBy? g = widget.spec.groupOf(f);
    return ReportHeading(
      clinicName: o.clinicName,
      title: widget.spec.titleKey.tr(),
      period: periodText(f.period, text),
      filters: <String>[
        ReportStrings.headingBranch.tr(
          args: <String>[branch ?? ReportStrings.filterAllBranches.tr()],
        ),
        if (doctor != null) ReportStrings.headingDoctor.tr(args: <String>[doctor]),
        if (g != null) ReportStrings.headingGroup.tr(args: <String>[groupLabel(g).tr()]),
        if (member != null) ReportStrings.headingMember.tr(args: <String>[member]),
        if (f.action != null) ReportStrings.headingAction.tr(args: <String>[f.action!]),
      ],
    );
  }
}
