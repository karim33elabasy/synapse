import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_web_view_page.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';
import 'package:synapse/features/sites/presentation/editor_host.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';
import 'package:synapse/features/sites/presentation/manager/sites_cubit.dart';
import 'package:synapse/features/sites/presentation/sites_screen.dart';

/// Who sees Settings › Websites: `sites.view` (specs/024). Editing, publishing and rolling back need
/// `sites.edit` and `sites.publish`; the use cases and the server check them again.
abstract final class SitesRoutes {
  static bool canOpen(bool Function(Permission p) can) => can(Permission.sitesView);

  /// Whether the Settings home lists Websites.
  static bool listed(bool Function(Permission p) can) =>
      getIt.isRegistered<LoadSiteUsecase>() && canOpen(can);
}

/// `/settings/sites` (specs/024 T020). Part of the composition root: it reads `getIt`. Listed before the
/// Settings routes' own children, like the other pages under `/settings`.
List<RouteBase> sitesRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required CurrentMember? Function(BuildContext context) member,
}) {
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.sitesSettings,
      pageBuilder: (BuildContext _, GoRouterState s) => reactivePage(page, s, (
        BuildContext c,
        Widget Function(GoRouterState, Widget) page,
      ) {
        if (lock && !can(c, Permission.sitesView)) {
          return page(s, denied(c));
        }
        if (!getIt.isRegistered<LoadSiteUsecase>()) {
          return page(s, const NotFoundScreen());
        }
        return page(
          s,
          MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<SiteGrowthCubit>(
                create: (BuildContext ctx) => SiteGrowthCubit(
                  member: lock ? member(c) : null,
                  reportUsecase: getIt(),
                  qrListUsecase: getIt(),
                  qrCreateUsecase: getIt(),
                  qrRenameUsecase: getIt(),
                  qrRetireUsecase: getIt(),
                  variantCreateUsecase: getIt(),
                  variantPickUsecase: getIt(),
                  trackingUsecase: getIt(),
                  pixelUsecase: getIt(),
                )..start(),
              ),
              BlocProvider<SitesCubit>(
                create: (BuildContext ctx) => SitesCubit(
                  member: lock ? member(c) : null,
                  loadUsecase: getIt(),
                  createUsecase: getIt(),
                  languagesUsecase: getIt(),
                  templateUsecase: getIt(),
                  previewUsecase: getIt(),
                  publishUsecase: getIt(),
                  rollbackUsecase: getIt(),
                  unpublishUsecase: getIt(),
                  editorUsecase: getIt(),
                  aiQuotaUsecase: getIt(),
                  // The preview and the live website open inside the app (web view page with width
                  // presets); the page itself has "open in browser".
                  open: (Uri url, String titleKey) async =>
                      ctx.mounted ? AppWebViewPage.open(ctx, url: url, title: titleKey.tr()) : true,
                  // The website editor (T039): full-screen in the app, the browser where there is no web view.
                  openEditor:
                      (
                        Uri url,
                        String subdomain,
                        EditorPublisher publish,
                        EditorRoller rollback,
                      ) async => ctx.mounted
                      ? EditorHostPage.open(
                          ctx,
                          url: url,
                          subdomain: subdomain,
                          publish: publish,
                          rollback: rollback,
                        )
                      : EditorOpened.failed,
                )..start(),
              ),
            ],
            child: const SitesScreen(),
          ),
        );
      }),
    ),
  ];
}
