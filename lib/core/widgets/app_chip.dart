import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

enum AppTone { neutral, info, primary, success, warning, danger }

({Color fg, Color bg}) toneColors(AppColors c, AppTone tone) {
  switch (tone) {
    case AppTone.neutral:
      return (fg: c.textSecondary, bg: c.surfaceSunken);
    case AppTone.info:
      return (fg: c.info, bg: c.infoSoft);
    case AppTone.primary:
      return (fg: c.primary, bg: c.primarySoft);
    case AppTone.success:
      return (fg: c.success, bg: c.successSoft);
    case AppTone.warning:
      return (fg: c.warning, bg: c.warningSoft);
    case AppTone.danger:
      return (fg: c.danger, bg: c.dangerSoft);
  }
}

/// Status chip: takes a meaning, never a colour, and always shows an icon or a word
/// so meaning is not carried by colour alone.
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    required this.label,
    this.tone = AppTone.neutral,
    this.icon,
    this.tagIndex,
    this.colors,
    super.key,
  });

  final String label;
  final AppTone tone;
  final IconData? icon;

  /// When set, the chip takes `AppColors.tagPalette[tagIndex]` instead of [tone] (patient flags).
  final int? tagIndex;

  /// Explicit colours (the lead temperatures); they win over [tagIndex] and [tone].
  final TagColors? colors;

  @override
  Widget build(BuildContext context) {
    final int? tag = tagIndex;
    final TagColors tc =
        colors ?? (tag == null ? toneColors(context.colors, tone) : context.colors.tag(tag));
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s8,
        vertical: AppSizes.s4,
      ),
      decoration: BoxDecoration(color: tc.bg, borderRadius: BorderRadius.circular(AppSizes.rSm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: tc.fg),
            const SizedBox(width: AppSizes.s4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption.copyWith(color: tc.fg, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selectable chip for filters and tags.
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    this.selected = false,
    this.onPressed,
    this.icon,
    this.dot,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// A small coloured dot before the label (a specialty's colour). The word still carries the meaning.
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rSm,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) {
        final Color fg = selected ? c.primary : c.textSecondary;
        return Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSizes.s12,
            vertical: AppSizes.s4 + 2,
          ),
          decoration: BoxDecoration(
            color: selected ? c.primarySoft : (s.hovered ? c.surfaceSunken : c.surface),
            borderRadius: BorderRadius.circular(AppSizes.rSm),
            border: Border.all(color: selected ? c.primary : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (dot != null) ...<Widget>[
                Container(
                  width: AppSizes.s8,
                  height: AppSizes.s8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: AppSizes.s8),
              ],
              if (icon != null) ...<Widget>[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: AppSizes.s4),
              ],
              Text(label, style: context.type.label.copyWith(color: fg)),
            ],
          ),
        );
      },
    );
  }
}
