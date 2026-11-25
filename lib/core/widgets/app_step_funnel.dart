import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// One step's numbers on the flow screen (from `flow_step_stats`).
class AppFunnelStep {
  const AppFunnelStep({
    required this.label,
    required this.sent,
    this.delivered = 0,
    this.read = 0,
    this.replied = 0,
    this.skipped,
  });

  /// "3 · Message".
  final String label;
  final int sent;
  final int delivered;
  final int read;
  final int replied;

  /// Skipped and expired by reason, already in words ("1 do not message · 1 weekly limit").
  final String? skipped;
}

/// The funnel by step (ui-contract.md "Flow screen"): a bar per number of each step, and the same numbers as a
/// table below for screen readers and for reading exact values (the bars alone are a picture).
class AppStepFunnel extends StatelessWidget {
  const AppStepFunnel({required this.steps, this.showTable = true, super.key});

  final List<AppFunnelStep> steps;
  final bool showTable;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int max = steps.fold<int>(1, (int m, AppFunnelStep s) => s.sent > m ? s.sent : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s4 + AppSizes.s2,
            children: <Widget>[
              for (final AppFunnelStep s in steps) ...<Widget>[
                _Bar(label: s.label, value: s.sent, max: max, strong: true),
                _Bar(label: AutomationStrings.funnelDelivered.tr(), value: s.delivered, max: max),
                _Bar(label: AutomationStrings.funnelRead.tr(), value: s.read, max: max),
                _Bar(
                  label: AutomationStrings.funnelReplied.tr(),
                  value: s.replied,
                  max: max,
                  signal: true,
                ),
                if (s.skipped != null)
                  Text(
                    AutomationStrings.funnelSkipped.tr(args: <String>[s.skipped!]),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ],
          ),
        ),
        if (showTable) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          Text(
            AutomationStrings.funnelTableTitle.tr(),
            style: t.label.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSizes.s8),
          Table(
            columnWidths: const <int, TableColumnWidth>{0: FlexColumnWidth(2)},
            border: TableBorder(horizontalInside: BorderSide(color: c.border)),
            children: <TableRow>[
              TableRow(
                children: <String>[
                  AutomationStrings.funnelStep.tr(),
                  AutomationStrings.funnelSent.tr(),
                  AutomationStrings.funnelDelivered.tr(),
                  AutomationStrings.funnelRead.tr(),
                  AutomationStrings.funnelReplied.tr(),
                ].map((String h) => _Cell(h, header: true)).toList(),
              ),
              for (final AppFunnelStep s in steps)
                TableRow(
                  children: <Widget>[
                    _Cell(s.label),
                    _Cell('${s.sent}', number: true),
                    _Cell('${s.delivered}', number: true),
                    _Cell('${s.read}', number: true),
                    _Cell('${s.replied}', number: true),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.value,
    required this.max,
    this.strong = false,
    this.signal = false,
  });

  final String label;
  final int value;
  final int max;
  final bool strong;
  final bool signal;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final double share = max == 0 ? 0 : (value / max).clamp(0, 1).toDouble();
    return Row(
      children: <Widget>[
        SizedBox(
          width: AppSizes.s64 * 2,
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: strong ? 0 : AppSizes.s12),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (strong ? t.label : t.caption).copyWith(
                color: strong ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSizes.s8),
        Expanded(
          child: Container(
            height: AppSizes.s12 + AppSizes.s2,
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppSizes.rXs),
            ),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: share,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: signal ? c.chart[1] : null,
                  gradient: signal ? null : AppGradients.brand(c),
                  borderRadius: BorderRadius.circular(AppSizes.rXs),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSizes.s8),
        SizedBox(
          width: AppSizes.s48,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: t.label.copyWith(
              color: c.textPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.header = false, this.number = false});

  final String text;
  final bool header;
  final bool number;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: AppSizes.s4 + AppSizes.s2,
        horizontal: AppSizes.s4,
      ),
      child: Text(
        text,
        textAlign: number ? TextAlign.end : TextAlign.start,
        style: (header ? t.caption : t.label).copyWith(
          color: header ? context.colors.textMuted : context.colors.textPrimary,
          fontWeight: header ? FontWeight.w600 : null,
        ),
      ),
    );
  }
}
