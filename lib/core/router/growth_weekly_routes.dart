import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/router/growth_routes.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/weekly_cubit.dart';
import 'package:synapse/features/growth/presentation/weekly_report_screen.dart';
import 'package:synapse/features/growth/presentation/weekly_reports_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// `/reports/growth/weekly` and `/reports/growth/weekly/:week` (specs/019 T039): reports.money_ads only (FR-003);
/// everyone else gets "not found", and their PC holds no weekly report anyway (the `ads` stream). Part of the
/// composition root: it reads `getIt`. Listed before `/reports/:id`.
List<RouteBase> growthWeeklyRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
}) {
  bool blocked(BuildContext c) =>
      !getIt.isRegistered<WatchWeeklyReportsUsecase>() ||
      lock && !GrowthRoutes.allowed(AppRoutes.growthWeekly, (Permission p) => can(c, p));
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.growthWeekly,
      pageBuilder: (BuildContext c, GoRouterState s) => page(
        s,
        blocked(c)
            ? const NotFoundScreen()
            : BlocProvider<WeeklyListCubit>(
                create: (_) => WeeklyListCubit(watch: getIt())..start(),
                child: WeeklyReportsScreen(
                  onOpenWeek: (DateTime w) =>
                      c.go(AppRoutes.growthWeek(LocalWeeklyDatasource.iso(w))),
                ),
              ),
      ),
    ),
    GoRoute(
      path: AppRoutes.growthWeekPage,
      pageBuilder: (BuildContext c, GoRouterState s) {
        final DateTime? week = DateTime.tryParse(s.pathParameters['week'] ?? '');
        if (blocked(c) || week == null) {
          return page(s, const NotFoundScreen());
        }
        final DateTime day = DateTime(week.year, week.month, week.day);
        final bool alerts = getIt.isRegistered<WatchGrowthAlertsUsecase>();
        return page(
          s,
          BlocProvider<WeeklyReportCubit>(
            create: (_) => WeeklyReportCubit(
              weekStart: day,
              watch: getIt(),
              recheck: getIt(),
              makeCalls: getIt(),
              watchAlerts: alerts ? getIt<WatchGrowthAlertsUsecase>() : null,
              hideAlert: alerts ? getIt<HideGrowthAlertUsecase>() : null,
            )..start(),
            child: WeeklyReportScreen(
              weekStart: day,
              currency: getIt<ClinicRulesWatcher>().current.currency,
              onOpen: c.go,
            ),
          ),
        );
      },
    ),
  ];
}
