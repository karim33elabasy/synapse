import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/config/presentation/feature_gate.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/automation/presentation/messages/manager/messages_cubit.dart';
import 'package:synapse/features/automation/presentation/messages/messages_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// Automation (specs/017), behind the `engine` switch and `automation.view`. Part of the composition root: it
/// reads `getIt`. Today: Messages (`/automation/messages`, US2); the tabs and the rail entry come with T021.
List<RouteBase> automationRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required CurrentMember? Function(BuildContext context) member,
}) {
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.automationMessages,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if ((lock && !can(c, Permission.automationView)) ||
            !getIt.isRegistered<WatchTemplatesUsecase>()) {
          return page(s, const NotFoundScreen());
        }
        final ValueListenable<AppConfig> config = getIt.isRegistered<AppConfigWatcher>()
            ? getIt<AppConfigWatcher>()
            : ValueNotifier<AppConfig>(const AppConfig());
        return page(
          s,
          FeatureGate(
            config: config,
            feature: AppConfig.engine,
            child: BlocProvider<MessagesCubit>(
              create: (BuildContext ctx) => MessagesCubit(
                member: lock ? member(ctx) : null,
                watchTemplatesUsecase: getIt(),
                watchTemplatesContextUsecase: getIt(),
                saveTemplateUsecase: getIt(),
                submitTemplateUsecase: getIt(),
                refreshTemplatesUsecase: getIt(),
                deleteTemplateUsecase: getIt(),
              )..start(),
              child: Builder(
                builder: (BuildContext ctx) => MessagesScreen(
                  leading: AppIconButton(
                    key: const ValueKey<String>('back_from_messages'),
                    icon: AppIcons.back(ctx),
                    tooltip: CommonStrings.back.tr(),
                    onPressed: () => ctx.canPop() ? ctx.pop() : ctx.go(AppRoutes.inbox),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  ];
}
