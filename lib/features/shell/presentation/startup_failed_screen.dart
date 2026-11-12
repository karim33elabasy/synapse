import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Shown instead of a blank window when the app cannot start (for example the secure
/// store is unavailable). It never shows technical text or patient data.
class StartupFailedScreen extends StatelessWidget {
  const StartupFailedScreen({this.titleKey, this.bodyKey, super.key});

  /// Translation keys; the generic start-up failure by default.
  final String? titleKey;
  final String? bodyKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.canvas,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
          child: AppEmptyState(
            icon: AppIcons.error,
            title: (titleKey ?? ErrorStrings.startupFailed).tr(),
            body: (bodyKey ?? ErrorStrings.startupFailedBody).tr(),
          ),
        ),
      ),
    );
  }
}
