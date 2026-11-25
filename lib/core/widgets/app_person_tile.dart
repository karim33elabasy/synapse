import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A person: initials, name and a role chip. Used on the lock screen and in the Staff list.
/// States: normal, hover, keyboard focus, selected, blocked (shows [blockedLabel] and a
/// warning tone, never colour alone).
class AppPersonTile extends StatelessWidget {
  const AppPersonTile({
    required this.name,
    this.roleLabel,
    this.blockedLabel,
    this.selected = false,
    this.onPressed,
    this.autofocus = false,
    this.onRemove,
    this.removeTooltip,
    super.key,
  });

  final String name;
  final String? roleLabel;

  /// When set the person is blocked and this words it ("Sign in again").
  final String? blockedLabel;
  final bool selected;
  final VoidCallback? onPressed;
  final bool autofocus;

  /// When set, an x at the end removes the person (from this PC's quick sign-in).
  final VoidCallback? onRemove;
  final String? removeTooltip;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      onPressed: onPressed,
      autofocus: autofocus,
      semanticLabel: name,
      builder: (BuildContext context, PressState s) {
        return Container(
          constraints: const BoxConstraints(minHeight: AppSizes.rowTouch),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSizes.s12,
            vertical: AppSizes.s8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? c.primarySoft
                : (s.hovered
                      ? Color.alphaBlend(c.primarySoft.withValues(alpha: 0.5), c.surface)
                      : c.surface),
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: selected ? c.primary : c.border),
          ),
          child: Row(
            children: <Widget>[
              AppAvatar(name: name, size: AppSizes.s40),
              const SizedBox(width: AppSizes.s12),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
              const SizedBox(width: AppSizes.s8),
              if (blockedLabel != null)
                AppStatusChip(label: blockedLabel!, tone: AppTone.warning)
              else if (roleLabel != null)
                AppStatusChip(label: roleLabel!),
              if (onRemove != null) ...<Widget>[
                const SizedBox(width: AppSizes.s4),
                AppIconButton(
                  key: const ValueKey<String>('person_remove'),
                  icon: AppIcons.close,
                  tooltip: removeTooltip ?? '',
                  onPressed: onRemove,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
