import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// A week: a row per item (a doctor, a room) and seven day columns that start on [weekStart] (an
/// ISO weekday). Today's column is highlighted. Arabic mirrors the order because the layout does.
class AppWeekGrid<T> extends StatelessWidget {
  const AppWeekGrid({
    required this.rows,
    required this.rowLabel,
    required this.weekStart,
    required this.today,
    required this.blocksFor,
    super.key,
  });

  final List<T> rows;
  final String Function(T row) rowLabel;

  /// ISO weekday (1 = Monday … 7 = Sunday) of the first column.
  final int weekStart;
  final DateTime today;

  /// The blocks of one row on one day (ISO weekday).
  final List<Widget> Function(T row, int isoWeekday) blocksFor;

  static const double _labelWidth = 140;

  List<int> get _days => <int>[for (int i = 0; i < 7; i++) ((weekStart - 1 + i) % 7) + 1];

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int todayWeekday = today.weekday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SizedBox(width: _labelWidth),
            for (final int day in _days)
              Expanded(
                child: Container(
                  key: ValueKey<String>('day_head_$day'),
                  padding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
                  alignment: Alignment.center,
                  color: day == todayWeekday ? c.primarySoft : AppColors.transparent,
                  child: Text(
                    TimeStrings.weekday(day).tr(),
                    style: context.type.label.copyWith(
                      color: day == todayWeekday ? c.primary : c.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (final T row in rows)
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: _labelWidth,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.s8),
                    child: Text(
                      rowLabel(row),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                  ),
                ),
                for (final int day in _days)
                  Expanded(
                    child: Container(
                      color: day == todayWeekday ? c.primarySoft : AppColors.transparent,
                      padding: const EdgeInsets.all(AppSizes.s4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: blocksFor(row, day),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
