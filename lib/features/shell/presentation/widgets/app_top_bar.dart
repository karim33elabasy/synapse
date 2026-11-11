import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// Top bar: global search, "saved on this device" status, alerts, language, appearance.
class AppTopBar extends StatelessWidget {
  const AppTopBar({this.onSearch, this.alerts, super.key});

  /// Opens the global search (Ctrl+K).
  final VoidCallback? onSearch;

  /// The alerts bell (US7). A plain bell until then.
  final Widget? alerts;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool compact = MediaQuery.sizeOf(context).width < AppSizes.bpDesktop;
    final ThemeModeSetting mode = context.watch<ThemeCubit>().state;
    final bool isArabic = context.locale.languageCode == 'ar';
    return Container(
      height: AppSizes.topBarHeight,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s24),
      decoration: BoxDecoration(
        color: c.surface,
        border: BorderDirectional(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _SearchTrigger(onPressed: onSearch),
              ),
            ),
          ),
          const SizedBox(width: AppSizes.s16),
          Tooltip(
            message: ShellStrings.statusSavedHint.tr(),
            child: compact
                ? Icon(AppIcons.saved, size: 20, color: c.success)
                : AppStatusChip(
                    key: const ValueKey<String>('status_chip'),
                    label: ShellStrings.statusSaved.tr(),
                    tone: AppTone.success,
                    icon: AppIcons.saved,
                  ),
          ),
          const SizedBox(width: AppSizes.s8),
          alerts ??
              AppIconButton(
                icon: AppIcons.bell,
                tooltip: ShellStrings.alertsTitle.tr(),
                onPressed: () {},
              ),
          AppIconButton(
            key: const ValueKey<String>('theme_switch'),
            icon: mode == ThemeModeSetting.dark ? AppIcons.sun : AppIcons.moon,
            tooltip:
                (mode == ThemeModeSetting.dark
                        ? ShellStrings.themeLight
                        : ShellStrings.themeDark)
                    .tr(),
            onPressed: () => context.read<ThemeCubit>().toggle(),
          ),
          const SizedBox(width: AppSizes.s4),
          AppButton(
            key: const ValueKey<String>('language_switch'),
            label: ShellStrings.languageSwitch.tr(),
            icon: AppIcons.language,
            variant: AppButtonVariant.ghost,
            onPressed: () => LanguageSwitcher.switchTo(
              context,
              Locale(isArabic ? 'en' : 'ar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchTrigger extends StatelessWidget {
  const _SearchTrigger({this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      key: const ValueKey<String>('global_search_trigger'),
      onPressed: onPressed ?? () {},
      semanticLabel: ShellStrings.searchPlaceholder.tr(),
      builder: (BuildContext context, PressState s) {
        return Container(
          height: 40,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSizes.s12,
          ),
          decoration: BoxDecoration(
            color: s.hovered ? c.surfaceSunken : c.canvas,
            borderRadius: BorderRadius.circular(AppSizes.r8),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(AppIcons.search, size: 18, color: c.textMuted),
              const SizedBox(width: AppSizes.s8),
              Expanded(
                child: Text(
                  ShellStrings.searchPlaceholder.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(color: c.textMuted),
                ),
              ),
              const SizedBox(width: AppSizes.s8),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSizes.s8,
                  vertical: AppSizes.s2,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.r6),
                  border: Border.all(color: c.border),
                ),
                child: Text(
                  'Ctrl K',
                  textDirection: ui.TextDirection.ltr,
                  style: context.type
                      .numeric(context.type.caption)
                      .copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
