import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// One report's rows in an [AppTable], with the totals in a footer row under it (design system
/// §6.3: amounts end-aligned and tabular, the currency once in the heading, negatives in the danger
/// colour).
class ReportTableView extends StatelessWidget {
  const ReportTableView({required this.table, required this.text, this.onOpenRow, super.key});

  final ReportTable table;
  final ReportText text;

  /// Called with the row's `openId` when a row that has one is tapped.
  final void Function(String openId)? onOpenRow;

  static int flexOf(ReportColumn c) => c.isNumber ? 2 : (c.kind == ReportColumnKind.text ? 3 : 2);

  @override
  Widget build(BuildContext context) {
    final ReportTable t = table;
    final List<(int, ReportRow)> items = <(int, ReportRow)>[
      for (int i = 0; i < t.rows.length; i++) (i, t.rows[i]),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: AppTable<(int, ReportRow)>(
            key: const ValueKey<String>('report_table'),
            columns: <AppTableColumn<(int, ReportRow)>>[
              for (int c = 0; c < t.columns.length; c++)
                AppTableColumn<(int, ReportRow)>(
                  label: text.heading(t.columns[c]),
                  flex: flexOf(t.columns[c]),
                  endAligned: t.columns[c].isNumber,
                  cell: (BuildContext context, (int, ReportRow) r) => ReportCell(
                    value: r.$2.cells[c],
                    column: t.columns[c],
                    text: text,
                    strong: r.$2.strong,
                  ),
                ),
            ],
            items: items,
            idOf: ((int, ReportRow) r) => '${r.$1}',
            onOpen: ((int, ReportRow) r) {
              final String? id = r.$2.openId;
              if (id != null) {
                onOpenRow?.call(id);
              }
            },
          ),
        ),
        if (t.totals != null) _Totals(table: t, text: text),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.table, required this.text});

  final ReportTable table;
  final ReportText text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('report_totals'),
      margin: const EdgeInsetsDirectional.only(top: AppSizes.s8),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s12,
      ),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < table.columns.length; i++)
            Expanded(
              flex: ReportTableView.flexOf(table.columns[i]),
              child: ReportCell(
                value: table.totals!.cells[i],
                column: table.columns[i],
                text: text,
                strong: true,
              ),
            ),
        ],
      ),
    );
  }
}

/// One cell: numbers end-aligned, left to right and tabular; words wrap to one line with a tooltip.
class ReportCell extends StatelessWidget {
  const ReportCell({
    required this.value,
    required this.column,
    required this.text,
    this.strong = false,
    super.key,
  });

  final Object? value;
  final ReportColumn column;
  final ReportText text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String s = text.cell(value, column);
    final ReportColumnKind kind = ReportText.kindOf(value, column);
    final bool number = value is! ReportLabel && (column.isNumber || value is ReportNumber);
    final int? n = ReportText.numberOf(value);
    final TextStyle base = strong ? t.bodyStrong : t.body;
    if (number) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          s,
          maxLines: 1,
          textDirection: ui.TextDirection.ltr,
          style: t
              .numeric(base)
              .copyWith(
                color: kind == ReportColumnKind.money && (n ?? 0) < 0 ? c.danger : c.textPrimary,
              ),
        ),
      );
    }
    return Align(
      alignment: column.isNumber
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Tooltip(
        message: s,
        child: Text(
          s,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: base.copyWith(color: c.textPrimary),
        ),
      ),
    );
  }
}
