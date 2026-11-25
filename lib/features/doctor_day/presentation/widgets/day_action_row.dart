import 'package:flutter/widgets.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// One large action of the sheet: icon, title and a short line under it.
class DayActionRow extends StatelessWidget {
  const DayActionRow({
    required this.icon,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.danger = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Color tint = danger ? c.danger : c.primary;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rMd,
      semanticLabel: title,
      builder: (BuildContext context, PressState p) => Container(
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: p.hovered ? c.surfaceSunken : c.surface,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
          border: Border.all(color: c.border),
        ),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            Icon(icon, size: AppSizes.s24, color: p.enabled ? tint : c.textSecondary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Text(title, style: context.type.subtitle.copyWith(color: c.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle!, style: context.type.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Icon(AppIcons.chevronEnd(context), size: AppSizes.s16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
