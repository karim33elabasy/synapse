import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';

/// Friendly placeholder for sections that later slices build.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({required this.section, super.key});

  final String section;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: 'shell.nav.$section'.tr()),
        Expanded(
          child: AppEmptyState(
            icon: AppIcons.comingSoon,
            title: ShellStrings.comingSoonTitle.tr(),
            body: ShellStrings.comingSoonBody.tr(),
            action: AppButton(
              key: const ValueKey<String>('coming_soon_back'),
              label: ShellStrings.comingSoonBack.tr(),
              icon: AppIcons.back(context),
              variant: AppButtonVariant.secondary,
              onPressed: () => context.go(AppRoutes.patients),
            ),
          ),
        ),
      ],
    );
  }
}
