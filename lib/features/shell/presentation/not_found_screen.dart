import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({this.inReports = false, super.key});

  /// An address under `/reports` that is no report (QA2 F54): also offers "Open Reports".
  final bool inReports;

  /// True for `/reports` and everything below it.
  static bool isReportsPath(String path) =>
      path == AppRoutes.reports || path.startsWith('${AppRoutes.reports}/');

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: AppIcons.search,
      title: ErrorStrings.notFound.tr(),
      action: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        alignment: WrapAlignment.center,
        children: <Widget>[
          if (inReports)
            AppButton(
              key: const ValueKey<String>('not_found_reports'),
              label: ShellStrings.notFoundOpenReports.tr(),
              onPressed: () => context.go(AppRoutes.reports),
            ),
          AppButton(
            key: const ValueKey<String>('not_found_back'),
            label: ShellStrings.comingSoonBack.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => context.go(AppRoutes.patients),
          ),
        ],
      ),
    );
  }
}
