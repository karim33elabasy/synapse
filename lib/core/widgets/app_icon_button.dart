import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// Icon-only button. A tooltip is required so it is never a mystery.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.isActive = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final double side = AppDensity.controlHeight(context);
    return Tooltip(
      message: tooltip,
      child: AppPressable(
        onPressed: onPressed,
        semanticLabel: tooltip,
        builder: (BuildContext context, PressState s) {
          return Container(
            width: side,
            height: side,
            decoration: BoxDecoration(
              color: isActive
                  ? c.primarySoft
                  : (s.hovered || s.pressed
                        ? c.surfaceSunken
                        : AppColors.transparent),
              borderRadius: BorderRadius.circular(AppSizes.r8),
            ),
            child: Icon(
              icon,
              size: AppDensity.iconSize(context),
              color: onPressed == null
                  ? c.textMuted
                  : (color ?? (isActive ? c.primary : c.textSecondary)),
            ),
          );
        },
      ),
    );
  }
}
