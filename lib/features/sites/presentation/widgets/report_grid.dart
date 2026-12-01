import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// One column of a [ReportGrid]: a head label and a cell for each row.
class ReportColumn<T> {
  const ReportColumn({required this.label, required this.cell, this.width = 84});

  final String label;
  final Widget Function(BuildContext context, T row) cell;
  final double width;
}

/// A small read-only table: a first column that takes the room left, then fixed-width figure columns, a hairline
/// between rows. Wider than its room, it scrolls sideways instead of squeezing the figures.
class ReportGrid<T> extends StatelessWidget {
  const ReportGrid({required this.first, required this.columns, required this.rows, super.key});

  /// The first column: its [ReportColumn.width] is the least width it keeps.
  final ReportColumn<T> first;
  final List<ReportColumn<T>> columns;
  final List<T> rows;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final double figures = columns.fold<double>(0, (double a, ReportColumn<T> k) => a + k.width);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double total = figures + first.width;
        final double width = box.maxWidth.isFinite && box.maxWidth > total ? box.maxWidth : total;
        Widget line(Widget Function(ReportColumn<T> k) of, {bool head = false}) => Container(
          constraints: const BoxConstraints(minHeight: AppSizes.s48),
          padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: head ? c.borderControl : c.border)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(child: of(first)),
              for (final ReportColumn<T> k in columns)
                SizedBox(
                  width: k.width,
                  child: Align(alignment: AlignmentDirectional.centerEnd, child: of(k)),
                ),
            ],
          ),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: <Widget>[
                line(
                  (ReportColumn<T> k) =>
                      Text(k.label, style: context.type.label.copyWith(color: c.textSecondary)),
                  head: true,
                ),
                for (final T row in rows) line((ReportColumn<T> k) => k.cell(context, row)),
              ],
            ),
          ),
        );
      },
    );
  }
}
