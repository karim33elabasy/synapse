import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/presentation/earned_screen.dart';
import 'package:synapse/features/growth/presentation/growth_screen.dart';
import 'package:synapse/features/growth/presentation/manager/earned_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/earned_months_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_filter_bar.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// Who may open each Growth screen (specs/019 FR-003, FR-004). Listed before `/reports/:id`; everyone else gets
/// "not found", and their PC holds none of the money rows anyway (streams and RLS, research R13).
abstract final class GrowthRoutes {
  /// The Growth section, the dashboard, the funnel and the flows page: reports.growth.
  static bool canOpenGrowth(bool Function(Permission p) can) => can(Permission.reportsGrowth);

  /// "Synapse earned you" detail and the weekly reports: reports.money_ads as well.
  static bool canOpenMoney(bool Function(Permission p) can) =>
      can(Permission.reportsGrowth) && can(Permission.reportsMoneyAds);

  /// Whether [location] is a Growth page and [can] lets the member open it. Until the dashboard's tiles (US2)
  /// arrive, the dashboard holds only the money card, so it is opened by `reports.money_ads` holders only.
  static bool allowed(String location, bool Function(Permission p) can) {
    final String path = Uri.parse(location).path;
    if (path == AppRoutes.growth ||
        path == AppRoutes.growthEarned ||
        path.startsWith(AppRoutes.growthWeekly)) {
      return canOpenMoney(can);
    }
    return canOpenGrowth(can);
  }

  /// Whether the Reports tab lists the Growth section's dashboard entry.
  static bool listed(bool Function(Permission p) can) =>
      getIt.isRegistered<WatchEarnedUsecase>() && allowed(AppRoutes.growth, can);
}

/// `/reports/growth` and `/reports/growth/earned` (specs/019 T018). Part of the composition root: it reads
/// `getIt`. Listed before `/reports/:id`.
List<RouteBase> growthRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required DateTime Function() today,
}) {
  bool blocked(BuildContext c, String path) =>
      !getIt.isRegistered<WatchEarnedUsecase>() ||
      lock && !GrowthRoutes.allowed(path, (Permission p) => can(c, p));
  final String currency = getIt<ClinicRulesWatcher>().current.currency;
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.growth,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (blocked(c, AppRoutes.growth)) {
          return page(s, const NotFoundScreen());
        }
        final bool money = !lock || can(c, Permission.reportsMoneyAds);
        return page(
          s,
          FutureBuilder<(GrowthSettings, List<GrowthBranch>)>(
            future: _setup(c),
            builder: (BuildContext c, AsyncSnapshot<(GrowthSettings, List<GrowthBranch>)> f) {
              final (GrowthSettings, List<GrowthBranch>)? data = f.data;
              if (data == null) {
                return const AppSkeleton(rows: 6);
              }
              return MultiBlocProvider(
                providers: <BlocProvider<dynamic>>[
                  BlocProvider<GrowthFilterCubit>(
                    create: (_) => GrowthFilterCubit(today: today(), weekStart: data.$1.weekStart),
                  ),
                  if (money)
                    BlocProvider<EarnedCubit>(
                      create: (BuildContext b) =>
                          EarnedCubit(watchEarned: getIt(), filters: b.read<GrowthFilterCubit>())
                            ..start(),
                    ),
                ],
                child: GrowthScreen(
                  today: today(),
                  currency: currency,
                  showMoney: money,
                  branches: data.$2,
                  onOpenEarned: () => c.go(AppRoutes.growthEarned),
                ),
              );
            },
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.growthEarned,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (blocked(c, AppRoutes.growthEarned)) {
          return page(s, const NotFoundScreen());
        }
        return page(
          s,
          BlocProvider<EarnedMonthsCubit>(
            create: (_) => EarnedMonthsCubit(watchMonths: getIt(), getPeople: getIt())..start(),
            child: EarnedScreen(
              today: today(),
              currency: currency,
              onOpenPerson: (String id) => c.go(AppRoutes.patient(id)),
            ),
          ),
        );
      },
    ),
  ];
}

/// The clinic's Growth settings (the week's first day) and its branches for the filter.
Future<(GrowthSettings, List<GrowthBranch>)> _setup(BuildContext context) async {
  final String lang = Localizations.localeOf(context).languageCode;
  final GrowthSettings settings = (await getIt<WatchGrowthSettingsUsecase>()().first).getOrElse(
    () => const GrowthSettings(),
  );
  final Either<Failure, ReportOptions> o = await getIt<LoadReportOptionsUsecase>()(
    params: const NoParams(),
  );
  final ReportText text = ReportText(languageCode: lang, currency: '');
  return (
    settings,
    o.fold(
      (_) => const <GrowthBranch>[],
      (ReportOptions r) => <GrowthBranch>[
        for (final ReportChoice b in r.branches) GrowthBranch(b.id, text.label(b.label)),
      ],
    ),
  );
}
