import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A filter chip whose whole touch area is a control's height (48 on touch screens): a choice
/// that toggles, or (with [onRemove]) an active filter that a tap removes.
class FilterTouchChip extends StatelessWidget {
  const FilterTouchChip({
    required this.label,
    this.selected = false,
    this.onPressed,
    this.onRemove,
    this.removeTooltip,
    this.tagIndex,
    this.icon,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  /// Shows a close mark; the whole chip removes the filter.
  final VoidCallback? onRemove;
  final String? removeTooltip;

  /// A flag's colour (a dot before the label); the words still carry the meaning.
  final int? tagIndex;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool removable = onRemove != null;
    final bool on = selected || removable;
    final Widget chip = AppPressable(
      onPressed: onRemove ?? onPressed,
      radius: AppSizes.rMd,
      semanticLabel: removable && removeTooltip != null ? '$label, $removeTooltip' : label,
      builder: (BuildContext context, PressState s) {
        final Color fg = on ? c.primary : c.textSecondary;
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDensity.controlHeight(context)),
          child: Container(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
            decoration: BoxDecoration(
              color: on ? c.primarySoft : (s.hovered ? c.surfaceSunken : c.surface),
              borderRadius: BorderRadius.circular(AppSizes.rMd),
              border: Border.all(color: on ? c.primary : c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (tagIndex != null) ...<Widget>[
                  Container(
                    width: AppSizes.s8,
                    height: AppSizes.s8,
                    decoration: BoxDecoration(color: c.tag(tagIndex!).fg, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: AppSizes.s8),
                ],
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: AppSizes.s4),
                ] else if (selected && !removable) ...<Widget>[
                  Icon(AppIcons.check, size: 16, color: fg),
                  const SizedBox(width: AppSizes.s4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.label.copyWith(color: fg),
                  ),
                ),
                if (removable) ...<Widget>[
                  const SizedBox(width: AppSizes.s8),
                  Icon(AppIcons.close, size: 16, color: fg),
                ],
              ],
            ),
          ),
        );
      },
    );
    return removable && removeTooltip != null
        ? Tooltip(
            message: removeTooltip,
            waitDuration: const Duration(milliseconds: 600),
            child: chip,
          )
        : chip;
  }
}
