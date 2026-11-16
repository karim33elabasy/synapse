import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

enum AppAlertTone { info, warning, danger }

/// A full-width strip that stays on screen (medical alert, balance owed, licence).
/// It is not dismissible and nothing is drawn over it (docs/DESIGN_SYSTEM.md section 6).
class AppAlertStrip extends StatelessWidget {
  const AppAlertStrip({
    required this.message,
    this.tone = AppAlertTone.info,
    this.actionLabel,
    this.onAction,
    this.icon,
    super.key,
  });

  final String message;
  final AppAlertTone tone;
  final IconData? icon;

  /// Both must be set for the action button to show.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final (Color fg, Color bg, IconData defaultIcon) = switch (tone) {
      AppAlertTone.info => (c.info, c.infoSoft, AppIcons.info),
      AppAlertTone.warning => (c.warning, c.warningSoft, AppIcons.warning),
      AppAlertTone.danger => (c.danger, c.dangerSoft, AppIcons.error),
    };
    final bool hasAction = actionLabel != null && onAction != null;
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
              AppButton(
                label: actionLabel!,
                onPressed: onAction,
                variant: AppButtonVariant.secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
