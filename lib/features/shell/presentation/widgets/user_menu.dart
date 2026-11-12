import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_shortcut.dart';

/// The member working now (so they always know who the system thinks is working) and their
/// account menu: Lock (Ctrl+L), Change my PIN, This PC.
class UserMenu extends StatelessWidget {
  const UserMenu({
    required this.name,
    required this.onLock,
    this.onSwitchUser,
    this.onChangePin,
    super.key,
  });

  final String name;
  final VoidCallback onLock;
  final VoidCallback? onSwitchUser;
  final VoidCallback? onChangePin;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    MenuItemButton item({
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
      String? keys,
      Key? key,
    }) {
      return MenuItemButton(
        key: key,
        leadingIcon: Icon(icon, size: AppSizes.iconDesktop, color: c.textSecondary),
        trailingIcon: keys == null ? null : AppShortcut(keys),
        onPressed: onPressed,
        child: Text(label, style: context.type.body.copyWith(color: c.textPrimary)),
      );
    }

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll<Color>(c.surface),
        surfaceTintColor: const WidgetStatePropertyAll<Color>(AppColors.transparent),
        side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: c.border)),
      ),
      menuChildren: <Widget>[
        item(
          key: const ValueKey<String>('menu_lock'),
          icon: AppIcons.lock,
          label: AuthStrings.menuLock.tr(),
          keys: 'Ctrl L',
          onPressed: onLock,
        ),
        if (onSwitchUser != null)
          item(
            key: const ValueKey<String>('menu_switch_user'),
            icon: AppIcons.userSwitch,
            label: AuthStrings.menuSwitchUser.tr(),
            keys: 'Ctrl Shift L',
            onPressed: onSwitchUser,
          ),
        if (onChangePin != null)
          item(
            key: const ValueKey<String>('menu_change_pin'),
            icon: AppIcons.edit,
            label: AuthStrings.menuChangePin.tr(),
            onPressed: onChangePin,
          ),
        item(
          key: const ValueKey<String>('menu_this_pc'),
          icon: AppIcons.pc,
          label: DevicesStrings.thisPcTitle.tr(),
          onPressed: () => context.go(AppRoutes.thisPc),
        ),
      ],
      builder: (BuildContext context, MenuController controller, Widget? _) {
        return AppPressable(
          key: const ValueKey<String>('user_menu'),
          semanticLabel: AuthStrings.menuUserMenu.tr(),
          onPressed: () => controller.isOpen ? controller.close() : controller.open(),
          builder: (BuildContext context, PressState s) {
            return Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSizes.s8,
                vertical: AppSizes.s4,
              ),
              decoration: BoxDecoration(
                color: s.hovered ? c.surfaceSunken : c.surface,
                borderRadius: BorderRadius.circular(AppSizes.r8),
                border: Border.all(color: c.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppAvatar(name: name, size: AppSizes.s32),
                  const SizedBox(width: AppSizes.s8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      name,
                      key: const ValueKey<String>('user_name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.label.copyWith(color: c.textPrimary),
                    ),
                  ),
                  const SizedBox(width: AppSizes.s4),
                  Icon(AppIcons.chevronDown, size: AppSizes.iconDesktop, color: c.textMuted),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
