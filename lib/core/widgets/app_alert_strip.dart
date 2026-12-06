import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

enum AppAlertTone { info, warning, danger }

/// A full-width strip that stays on screen (medical alert, balance owed, licence).
/// It is not dismissible and nothing is drawn over it (docs/DESIGN_SYSTEM.md section 6), except a notice that
/// gives [onDismiss] (the app's "new version" and offline countdown notices): it then has a "Later" button.
class AppAlertStrip extends StatelessWidget {
  const AppAlertStrip({
    required this.message,
    this.tone = AppAlertTone.info,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.dismissLabel,
    this.onDismiss,
    super.key,
  });

  final String message;
  final AppAlertTone tone;
  final IconData? icon;

  /// Both must be set for the action button to show.
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Both must be set for the "Later" button to show (a dismissible notice only).
  final String? dismissLabel;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final (Color fg, Color bg, IconData defaultIcon) = switch (tone) {
      AppAlertTone.info => (c.info, c.infoSoft, AppIcons.info),
      AppAlertTone.warning => (c.warning, c.warningSoft, AppIcons.warning),
      // The medical alert strip is solid danger with light text, at every effects level.
      AppAlertTone.danger => (c.onPrimary, c.danger, AppIcons.error),
    };
    final bool hasAction = actionLabel != null && onAction != null;
    final bool hasDismiss = dismissLabel != null && onDismiss != null;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: bg,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s16,
          vertical: AppSizes.s8,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon ?? defaultIcon, size: AppSizes.iconDesktop, color: fg),
            const SizedBox(width: AppSizes.s12),
            Expanded(
              child: Text(message, style: t.bodyStrong.copyWith(color: fg)),
            ),
            if (hasAction) ...<Widget>[
              const SizedBox(width: AppSizes.s12),
              if (tone == AppAlertTone.danger)
                _StripAction(label: actionLabel!, onPressed: onAction!, color: fg)
              else
                AppButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  variant: AppButtonVariant.secondary,
                ),
            ],
            if (hasDismiss) ...<Widget>[
              const SizedBox(width: AppSizes.s8),
              AppButton(
                label: dismissLabel!,
                onPressed: onDismiss,
                variant: AppButtonVariant.ghost,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The action on the solid danger strip: an outlined label in the strip's own light colour.
class _StripAction extends StatelessWidget {
  const _StripAction({required this.label, required this.onPressed, required this.color});

  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      onPressed: onPressed,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) => Container(
        height: AppDensity.controlHeight(context),
        alignment: Alignment.center,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
        decoration: BoxDecoration(
          color: s.hovered ? color.withValues(alpha: 0.16) : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
          border: Border.all(color: color),
        ),
        child: Text(label, style: context.type.label.copyWith(color: color)),
      ),
    );
  }
}
