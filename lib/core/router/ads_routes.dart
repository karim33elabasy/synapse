import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ads_manager_cubit.dart';
import 'package:synapse/features/settings/domain/usecases/ads_settings_usecases.dart';
import 'package:synapse/features/settings/presentation/ads_settings_screen.dart';
import 'package:synapse/features/settings/presentation/manager/ads_settings_cubit.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';

/// Who sees Settings › Ads (specs/018 ui-contract): `settings.clinic` (the state only) or `reports.money_ads`
/// (also the "Send outcomes to Meta" switch).
bool canOpenAdsSettings(bool Function(Permission p) can) =>
    getIt.isRegistered<WatchAdsSettingsUsecase>() &&
    (can(Permission.settingsClinic) || can(Permission.reportsMoneyAds));

/// Settings › Ads (`/settings/ads`, specs/018 T016). Part of the composition root: it reads `getIt`.
List<RouteBase> adsRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
}) {
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.adsSettings,
      pageBuilder: (BuildContext _, GoRouterState s) => reactivePage(page, s, (
        BuildContext c,
        Widget Function(GoRouterState, Widget) page,
      ) {
        if (lock && !canOpenAdsSettings((Permission p) => can(c, p)) ||
            !getIt.isRegistered<WatchAdsSettingsUsecase>()) {
          return page(s, denied(c));
        }
        final bool owner = !lock || can(c, Permission.reportsMoneyAds);
        final Widget screen = AdsSettingsScreen(
          isOwner: owner && getIt.isRegistered<AdsManagerRepo>(),
          onOpenMeta: () => c.go(AppRoutes.messagesSettings),
        );
        return page(
          s,
          BlocProvider<AdsSettingsCubit>(
            create: (BuildContext x) => AdsSettingsCubit(
              // Only the owner and the Synapse team change the switch (the server checks again).
              canSend: !lock || can(x, Permission.reportsMoneyAds),
              watchUsecase: getIt(),
              sendUsecase: getIt(),
            )..start(),
            child: getIt.isRegistered<AdsManagerRepo>()
                ? BlocProvider<AdsManagerCubit>(
                    create: (_) => AdsManagerCubit(repo: getIt()),
                    child: screen,
                  )
                : screen,
          ),
        );
      }),
    ),
  ];
}
