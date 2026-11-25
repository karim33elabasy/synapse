import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// One simple bar chart of a report (its chart columns): a bar per row, longest for the largest
/// value. At most [maxBars] bars, the rest are in the table.
class ReportBarChart extends StatelessWidget {
  const ReportBarChart({required this.table, required this.text, super.key});

  final ReportTable table;
  final ReportText text;

  static const int maxBars = 31;

  @override
  Widget build(BuildContext context) {
    final int? li = table.chartLabel;
    final int? vi = table.chartValue;
    if (li == null || vi == null || table.rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final List<ReportRow> rows = table.rows.take(maxBars).toList();
    int top = 0;
    for (final ReportRow r in rows) {
      final int v = ReportText.numberOf(r.cells[vi]) ?? 0;
      top = v.abs() > top ? v.abs() : top;
    }
    final ReportColumn vc = table.columns[vi];
    return AppCard(
      key: const ValueKey<String>('report_chart'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.reports, size: 16, color: c.primary),
              Expanded(
                child: Text(
                  ReportStrings.chartOf.tr(args: <String>[vc.titleKey.tr()]),
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          for (final ReportRow r in rows)
            _Bar(
              label: text.cell(r.cells[li], table.columns[li]),
              value: text.cell(r.cells[vi], vc),
              share: top == 0 ? 0 : ((ReportText.numberOf(r.cells[vi]) ?? 0).abs() / top),
              negative: (ReportText.numberOf(r.cells[vi]) ?? 0) < 0,
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.value,
    required this.share,
    required this.negative,
  });

  final String label;
  final String value;
  final double share;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        SizedBox(
          width: 160,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.caption.copyWith(color: c.textSecondary),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.rSm),
            child: Container(
              height: 12,
              color: c.surfaceSunken,
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: share.clamp(0.0, 1.0),
                child: Container(color: negative ? c.danger : c.primary),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 110,
          child: Text(
            value,
            textAlign: TextAlign.end,
            textDirection: ui.TextDirection.ltr,
            style: t.numeric(t.caption).copyWith(color: c.textPrimary),
          ),
        ),
      ],
    );
  }
}
