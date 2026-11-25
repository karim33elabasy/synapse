import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_shortcut.dart';

/// The member working now (so they always know who the system thinks is working), at the bottom
/// of the side menu, and their account menu: My panel, Switch user, Lock (Ctrl+L), This PC and
/// Sign out of this PC. On the dark rail; icon only when the rail is narrow.
class UserMenu extends StatelessWidget {
  const UserMenu({
    required this.name,
    required this.onLock,
    this.onSwitchUser,
    this.onOpenPanel,
    this.onSignOut,
    this.expanded = true,
    super.key,
  });

  final String name;
  final VoidCallback onLock;
  final VoidCallback? onSwitchUser;
  final VoidCallback? onOpenPanel;
  final VoidCallback? onSignOut;

  /// False on the narrow rail: only the avatar shows, the name is in its tooltip.
  final bool expanded;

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
        backgroundColor: WidgetStatePropertyAll<Color>(c.overlayFillOpaque),
        surfaceTintColor: const WidgetStatePropertyAll<Color>(AppColors.transparent),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            side: BorderSide(color: c.border),
          ),
        ),
      ),
      menuChildren: <Widget>[
        if (onOpenPanel != null)
          item(
            key: const ValueKey<String>('menu_my_panel'),
            icon: AppIcons.myPanel,
            label: ShellStrings.menuMyPanel.tr(),
            onPressed: onOpenPanel,
          ),
        if (onSwitchUser != null)
          item(
            key: const ValueKey<String>('menu_switch_user'),
            icon: AppIcons.userSwitch,
            label: AuthStrings.menuSwitchUser.tr(),
            keys: 'Ctrl Shift L',
            onPressed: onSwitchUser,
          ),
        item(
          key: const ValueKey<String>('menu_lock'),
          icon: AppIcons.lock,
          label: AuthStrings.menuLock.tr(),
          keys: 'Ctrl L',
          onPressed: onLock,
        ),
        item(
          key: const ValueKey<String>('menu_this_pc'),
          icon: AppIcons.pc,
          label: DevicesStrings.thisPcTitle.tr(),
          onPressed: () => context.go(AppRoutes.thisPc),
        ),
        if (onSignOut != null)
          item(
            key: const ValueKey<String>('menu_sign_out'),
            icon: AppIcons.signOut,
            label: ShellStrings.menuSignOut.tr(),
            onPressed: onSignOut,
          ),
      ],
      builder: (BuildContext context, MenuController controller, Widget? _) {
        final Widget button = AppPressable(
          key: const ValueKey<String>('user_menu'),
          semanticLabel: AuthStrings.menuUserMenu.tr(),
          onPressed: () => controller.isOpen ? controller.close() : controller.open(),
          builder: (BuildContext context, PressState s) {
            final Color white = c.onRailStrong;
            return Container(
              height: 48,
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: expanded ? AppSizes.s8 : AppSizes.s4,
              ),
              decoration: BoxDecoration(
                color: s.hovered ? white.withValues(alpha: 0.08) : AppColors.transparent,
                borderRadius: BorderRadius.circular(AppSizes.rMd),
              ),
              child: Row(
                mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: <Widget>[
                  AppAvatar(name: name, size: AppSizes.s32),
                  if (expanded) ...<Widget>[
                    const SizedBox(width: AppSizes.s8),
                    Expanded(
                      child: Text(
                        name,
                        key: const ValueKey<String>('user_name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.label.copyWith(color: white),
                      ),
                    ),
                    const SizedBox(width: AppSizes.s4),
                    Icon(AppIcons.chevronDown, size: AppSizes.iconDesktop, color: c.onRail),
                  ],
                ],
              ),
            );
          },
        );
        return expanded ? button : Tooltip(message: name, child: button);
      },
    );
  }
}
