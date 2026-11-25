import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A picture answer to a setup question (a kind of clinic, a booking style): a large icon, a
/// short title and one line, with a "recommended" mark. At least 48 dp tall on touch screens and
/// fully usable from the keyboard.
class SetupChoiceCard extends StatelessWidget {
  const SetupChoiceCard({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onPressed,
    this.subtitle,
    this.badge,
    this.width = 200,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// A small note under the title, for example "Recommended".
  final String? badge;
  final bool selected;
  final VoidCallback? onPressed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SizedBox(
      width: width,
      child: AppPressable(
        radius: AppSizes.rLg,
        onPressed: onPressed,
        semanticLabel: <String>[title, ?subtitle, ?badge].join('. '),
        builder: (BuildContext context, PressState s) => AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: const BoxConstraints(minHeight: AppSizes.s48),
          padding: const EdgeInsets.all(AppSizes.s12),
          decoration: BoxDecoration(
            color: selected ? c.primarySoft : (s.hovered ? c.surfaceSunken : c.surface),
            borderRadius: BorderRadius.circular(AppSizes.rLg),
            border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s8,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(icon, size: AppSizes.s32, color: selected ? c.primary : c.textSecondary),
                  const Spacer(),
                  if (selected)
                    Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.primary),
                ],
              ),
              Text(title, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
              if (subtitle != null)
                Text(subtitle!, style: context.type.caption.copyWith(color: c.textSecondary)),
              if (badge != null)
                Text(badge!, style: context.type.caption.copyWith(color: c.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
