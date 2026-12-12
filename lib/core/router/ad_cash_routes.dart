import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ad_cash_usecases.dart';
import 'package:synapse/features/ad_cash/presentation/ad_to_cash_screen.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ad_cash_cubit.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ads_manager_cubit.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ads Manager in the browser, on one ad account when its id is known (specs/029: anything the app does not change
/// itself is one click away).
Uri adsManagerUri(String? metaAccountId) => Uri.https(
  'adsmanager.facebook.com',
  '/adsmanager/manage/campaigns',
  metaAccountId == null || metaAccountId.isEmpty ? null : <String, String>{'act': metaAccountId},
);

void openAdsManager(String? metaAccountId) =>
    unawaited(launchUrl(adsManagerUri(metaAccountId), mode: LaunchMode.externalApplication));

/// Who sees Reports › From ad to cash (specs/018 FR-024): `reports.money_ads` only (the owner and the Synapse team).
/// Everyone else gets "not found", and their PC holds no spend rows anyway (FR-025).
bool canOpenAdToCash(bool Function(Permission p) can) =>
    getIt.isRegistered<WatchAdReportUsecase>() && can(Permission.reportsMoneyAds);

/// `/reports/ad-to-cash` (specs/018 T028). Part of the composition root: it reads `getIt`. Listed before
/// `/reports/:id`.
List<RouteBase> adToCashRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required DateTime Function() today,
}) {
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.adToCash,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            if (!getIt.isRegistered<WatchAdReportUsecase>() ||
                lock && !canOpenAdToCash((Permission p) => can(c, p))) {
              return page(s, denied(c));
            }
            final bool manage = getIt.isRegistered<AdsManagerRepo>();
            final Widget screen = AdToCashScreen(
              nowUtc: () => getIt<ClockService>().now(),
              onOpenPerson: (String id) => c.go(AppRoutes.patient(id)),
              onOpenAdsManager: manage ? openAdsManager : null,
              onOpenAdsSettings: () => c.go(AppRoutes.adsSettings),
            );
            return page(
              s,
              BlocProvider<AdCashCubit>(
                create: (_) {
                  final AdCashCubit cubit = AdCashCubit(
                    today: today(),
                    watchReport: getIt(),
                    watchConnection: getIt(),
                  )..start();
                  // Opened from Growth's spend or ROAS tile: the same period (specs/019 FR-019).
                  final DateTime? from = DateTime.tryParse(s.uri.queryParameters['from'] ?? '');
                  final DateTime? to = DateTime.tryParse(s.uri.queryParameters['to'] ?? '');
                  if (from != null && to != null && !to.isBefore(from)) {
                    cubit.setFilter(AdReportFilter(from: from, to: to));
                  }
                  return cubit;
                },
                child: manage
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
