import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// One step of [AppFunnel]: its name, how many people reached it and how many reached a later step without it.
class AppFunnelBar {
  const AppFunnelBar({required this.label, required this.count, this.skipped = 0});

  final String label;
  final int count;
  final int skipped;
}

/// A funnel of people (specs/019 ui-contract "Funnel"): one row per step with a bar sized against the first step,
/// the count, the share of the first step and the people who skipped it. Each row takes keyboard focus and reads
/// as a table row ("Talked: 20, 54% of leads, 11 skipped"); [onOpen] opens the people of a step.
class AppFunnel extends StatelessWidget {
  const AppFunnel({required this.steps, this.onOpen, this.footer, super.key});

  final List<AppFunnelBar> steps;
  final void Function(int index)? onOpen;

  /// A line under the steps (the median time to booking), already translated.
  final String? footer;

  static final NumberFormat _n = NumberFormat.decimalPattern('en');

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int first = steps.isEmpty ? 0 : steps.first.count;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          for (int i = 0; i < steps.length; i++)
            _Row(
              step: steps[i],
              share: first == 0 ? 0 : (100 * steps[i].count / first).round(),
              fraction: first == 0 ? 0 : (steps[i].count / first).clamp(0, 1).toDouble(),
              onTap: onOpen == null ? null : () => onOpen!(i),
              number: _n.format,
            ),
          if (footer != null) Text(footer!, style: t.caption.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    required this.step,
    required this.share,
    required this.fraction,
    required this.onTap,
    required this.number,
  });

  final AppFunnelBar step;
  final int share;
  final double fraction;
  final VoidCallback? onTap;
  final String Function(num) number;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final AppFunnelBar s = widget.step;
    final String count = GrowthStrings.stepCount.tr(
      args: <String>[widget.number(s.count), '${widget.share}%'],
    );
    final String skipped = s.skipped > 0
        ? GrowthStrings.stepSkipped.tr(args: <String>[widget.number(s.skipped)])
        : '';
    return Semantics(
      label: '${s.label}: $count${skipped.isEmpty ? '' : ', $skipped'}',
      button: widget.onTap != null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        onShowFocusHighlight: (bool v) => setState(() => _focused = v),
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call()),
        },
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSizes.s4,
              vertical: AppSizes.s4,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSizes.rSm),
              border: Border.all(
                color: _focused ? c.primary : c.surface.withValues(alpha: 0),
                width: 2,
              ),
            ),
            child: Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                SizedBox(
                  width: AppSizes.s64 + AppSizes.s32,
                  child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.body),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppSizes.rXs),
                    child: Container(
                      height: AppSizes.s20,
                      color: c.surfaceSunken,
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: widget.fraction,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: AppGradients.brand(c)),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: AppSizes.s64 * 3,
                  child: Text(
                    skipped.isEmpty ? count : '$count · $skipped',
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    style: t.numeric(t.caption).copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
