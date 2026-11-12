import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';

/// Settings home. Everyone sees "This PC"; Staff and Clinic join in a later story, behind
/// their permissions.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: SettingsStrings.title.tr()),
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
            child: AppCard(
              padding: const EdgeInsets.all(AppSizes.s8),
              child: AppListTile(
                key: const ValueKey<String>('settings_this_pc'),
                title: DevicesStrings.thisPcTitle.tr(),
                leading: const Icon(AppIcons.pc, size: 20),
                trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                onPressed: () => context.go(AppRoutes.thisPc),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
