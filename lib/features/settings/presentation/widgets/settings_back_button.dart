import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The back arrow at the start of a Settings sub-page header (`AppPageHeader.leading`), the same
/// one every Settings page uses. The arrow follows the reading direction. It returns to the page
/// that pushed this one, or else to [to] (the Settings home by default).
class SettingsBackButton extends StatelessWidget {
  const SettingsBackButton({
    this.to = AppRoutes.settings,
    this.keyName = 'back_to_settings',
    super.key,
  });

  final String to;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      key: ValueKey<String>(keyName),
      icon: AppIcons.back(context),
      tooltip: CommonStrings.back.tr(),
      onPressed: () {
        final GoRouter router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
        } else {
          router.go(to);
        }
      },
    );
  }
}
