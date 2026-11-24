import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';

/// One row of a condition: the three controls the screen gives (what to check · how · value), usually AppSelects
/// and an AppTextField, so the builder never knows the catalogue.
class AppConditionRow {
  const AppConditionRow({required this.field, required this.operator, required this.value});

  final Widget field;
  final Widget operator;
  final Widget value;
}

/// The condition builder of rules and if/else steps (ui-contract.md): rows of field · operator · value joined by
/// "All of" or "Any of", keyboard first (Tab goes row by row, every control is focusable), with Add and Remove.
/// It holds no state: the screen keeps the tree and rebuilds.
class AppConditionBuilder extends StatelessWidget {
  const AppConditionBuilder({
    required this.any,
    required this.rows,
    required this.onJoinChanged,
    required this.onAdd,
    required this.onRemove,
    this.addDisabledReason,
    super.key,
  });

  /// "Any of" when true, "All of" when false.
  final bool any;
  final List<AppConditionRow> rows;
  final ValueChanged<bool> onJoinChanged;

  /// Null when no row can be added; [addDisabledReason] then says why.
  final VoidCallback? onAdd;
  final ValueChanged<int> onRemove;
  final String? addDisabledReason;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppSegmented<bool>(
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: AutomationStrings.conditionAllOf.tr()),
              AppSegment<bool>(value: true, label: AutomationStrings.conditionAnyOf.tr()),
            ],
            value: any,
            onChanged: onJoinChanged,
            help: AutomationStrings.conditionJoinHelp.tr(),
          ),
        ),
        const SizedBox(height: AppSizes.s12),
        if (rows.isEmpty)
          Text(AutomationStrings.conditionEmpty.tr(), style: t.body.copyWith(color: c.textMuted))
        else
          Container(
            padding: const EdgeInsetsDirectional.only(start: AppSizes.s12),
            decoration: BoxDecoration(
              border: BorderDirectional(start: BorderSide(color: c.border, width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s4),
                      child: Text(
                        any
                            ? AutomationStrings.conditionAnyOf.tr()
                            : AutomationStrings.conditionAllOf.tr(),
                        style: t.caption.copyWith(color: c.textMuted, fontWeight: FontWeight.w600),
                      ),
                    ),
                  _Row(row: rows[i], onRemove: () => onRemove(i)),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSizes.s12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            label: AutomationStrings.conditionAdd.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.ghost,
            onPressed: onAdd,
            disabledReason: addDisabledReason,
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.onRemove});

  final AppConditionRow row;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(flex: 4, child: row.field),
          const SizedBox(width: AppSizes.s8),
          Expanded(flex: 3, child: row.operator),
          const SizedBox(width: AppSizes.s8),
          Expanded(flex: 4, child: row.value),
          const SizedBox(width: AppSizes.s4),
          AppIconButton(
            icon: AppIcons.close,
            tooltip: AutomationStrings.conditionRemove.tr(),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
