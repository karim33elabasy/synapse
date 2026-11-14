import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_shortcut.dart';

/// One of the five big actions of the Today screen: an icon, the action in one or two words and its key.
class ActionTile extends StatelessWidget {
  const ActionTile({
    required this.icon,
    required this.label,
    required this.shortcut,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final String shortcut;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.r16,
      builder: (BuildContext context, PressState st) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 96,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
          decoration: BoxDecoration(
            color: st.hovered ? c.primarySoft : c.surface,
            borderRadius: BorderRadius.circular(AppSizes.r16),
            border: Border.all(color: st.hovered ? c.primary : c.border),
          ),
          child: Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                child: Icon(icon, color: c.primary, size: AppSizes.iconTouch),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSizes.s4,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.subtitle.copyWith(color: c.textPrimary),
                    ),
                    AppShortcut(shortcut),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
