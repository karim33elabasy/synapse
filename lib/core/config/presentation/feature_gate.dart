import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/strings/app_config_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';

/// Shows [child], or "This part is paused for maintenance" while Synapse has switched [feature] off.
class FeatureGate extends StatelessWidget {
  const FeatureGate({required this.config, required this.feature, required this.child, super.key});

  final ValueListenable<AppConfig> config;
  final String feature;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppConfig>(
      valueListenable: config,
      child: child,
      builder: (BuildContext context, AppConfig c, Widget? child) {
        if (c.isOn(feature)) return child!;
        return AppEmptyState(
          icon: AppIcons.info,
          title: AppConfigStrings.pausedTitle.tr(),
          body:
              c.message(arabic: context.locale.languageCode == 'ar') ??
              AppConfigStrings.pausedBody.tr(),
        );
      },
    );
  }
}

/// Blocks the app with "Please update" when this version is below the lowest allowed one and the PC is
/// online; offline it only shows a banner above [child], so the desk keeps working.
class UpdateGate extends StatelessWidget {
  const UpdateGate({
    required this.config,
    required this.appVersion,
    required this.online,
    required this.child,
    super.key,
  });

  final ValueListenable<AppConfig> config;
  final String appVersion;
  final bool online;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppConfig>(
      valueListenable: config,
      child: child,
      builder: (BuildContext context, AppConfig c, Widget? child) {
        if (!c.needsUpdate(appVersion)) return child!;
        final String? note = c.message(arabic: context.locale.languageCode == 'ar');
        if (online) {
          return Material(
            color: context.colors.canvas,
            child: AppEmptyState(
              icon: AppIcons.download,
              title: AppConfigStrings.updateTitle.tr(),
              body: note ?? AppConfigStrings.updateBody.tr(),
            ),
          );
        }
        final AppColors col = context.colors;
        return Column(
          children: <Widget>[
            AppBanner(
              message: AppConfigStrings.updateOffline.tr(),
              icon: AppIcons.warning,
              fg: col.warning,
              bg: col.warningSoft,
            ),
            Expanded(child: child!),
          ],
        );
      },
    );
  }
}
