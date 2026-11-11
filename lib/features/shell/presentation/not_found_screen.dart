import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: AppIcons.search,
      title: ErrorStrings.notFound.tr(),
      action: AppButton(
        label: ShellStrings.comingSoonBack.tr(),
        variant: AppButtonVariant.secondary,
        onPressed: () => context.go(AppRoutes.patients),
      ),
    );
  }
}
