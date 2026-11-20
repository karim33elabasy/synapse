import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/app/app_scope.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The orange bar on every screen while the app runs on the practice copy: "Practice · nothing here
/// is real", with "Stop practice". Nothing is shown otherwise.
class PracticeBar extends StatelessWidget {
  const PracticeBar({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PracticeSandbox.active,
      builder: (BuildContext context, bool on, Widget? _) {
        if (!on) {
          return const SizedBox.shrink();
        }
        final AppColors c = context.colors;
        return Semantics(
          liveRegion: true,
          container: true,
          label: SetupStrings.practiceBar.tr(),
          child: Container(
            key: const ValueKey<String>('practice_bar'),
            color: c.warning,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSizes.s16,
              vertical: AppSizes.s8,
            ),
            child: Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                Icon(AppIcons.testTools, size: AppSizes.iconDesktop, color: c.onPrimary),
                Expanded(
                  child: Text(
                    SetupStrings.practiceBar.tr(),
                    style: context.type.bodyStrong.copyWith(color: c.onPrimary),
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('practice_stop'),
                  label: SetupStrings.practiceStop.tr(),
                  variant: AppButtonVariant.secondary,
                  icon: AppIcons.stop,
                  onPressed: () => unawaited(AppScope.relaunch(practice: false)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
