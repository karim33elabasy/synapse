import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/roas_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';
import 'package:synapse/features/growth/presentation/earned_screen.dart';
import 'package:synapse/features/growth/presentation/flows_report_screen.dart';
import 'package:synapse/features/growth/presentation/funnel_screen.dart';
import 'package:synapse/features/growth/presentation/growth_screen.dart';
import 'package:synapse/features/growth/presentation/manager/dashboard_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/earned_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/earned_months_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/flows_report_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/funnel_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_alerts_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_suggestions_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/roas_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/dashboard_tiles_view.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_filter_bar.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_people_sheet.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';
import 'package:synapse/features/reports/domain/report_filter.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';

/// Who may open each Growth screen (specs/019 FR-003, FR-004). Listed before `/reports/:id`; everyone else gets
/// "not found", and their PC holds none of the money rows anyway (streams and RLS, research R13).
abstract final class GrowthRoutes {
  /// The Growth section, the dashboard, the funnel and the flows page: reports.growth.
  static bool canOpenGrowth(bool Function(Permission p) can) => can(Permission.reportsGrowth);

  /// "Synapse earned you" detail and the weekly reports: reports.money_ads as well.
  static bool canOpenMoney(bool Function(Permission p) can) =>
      can(Permission.reportsGrowth) && can(Permission.reportsMoneyAds);

  /// Whether [location] is a Growth page and [can] lets the member open it: the dashboard (its tiles, T022), the
  /// funnel and the flows page for `reports.growth`; the earned detail and the weekly reports for
  /// `reports.money_ads` as well.
  static bool allowed(String location, bool Function(Permission p) can) {
    final String path = Uri.parse(location).path;
    if (path == AppRoutes.growthEarned || path.startsWith(AppRoutes.growthWeekly)) {
      return canOpenMoney(can);
    }
    return canOpenGrowth(can);
  }

  /// Whether the Reports tab lists the Growth section (its dashboard and funnel entries).
  static bool listed(bool Function(Permission p) can) =>
      getIt.isRegistered<WatchDashboardUsecase>() && allowed(AppRoutes.growth, can);
}

/// `/reports/growth`, `/reports/growth/funnel`, `/reports/growth/flows` and `/reports/growth/earned` (specs/019 T018,
/// T022, T026, T029). Part of the composition root: it reads
/// `getIt`. Listed before `/reports/:id`.
List<RouteBase> growthRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required DateTime Function() today,
}) {
  bool blocked(BuildContext c, String path) =>
      !getIt.isRegistered<WatchDashboardUsecase>() ||
      lock && !GrowthRoutes.allowed(path, (Permission p) => can(c, p));
  final String currency = getIt<ClinicRulesWatcher>().current.currency;
  return <RouteBase>[
    GoRoute(
      path: AppRoutes.growth,
      pageBuilder: (BuildContext _, GoRouterState s) => reactivePage(page, s, (
        BuildContext c,
        Widget Function(GoRouterState, Widget) page,
      ) {
        if (blocked(c, AppRoutes.growth)) {
          return page(s, denied(c));
        }
        final bool money = !lock || can(c, Permission.reportsMoneyAds);
        final bool alerts = getIt.isRegistered<WatchGrowthAlertsUsecase>();
        final bool suggestions = getIt.isRegistered<WatchSuggestionsUsecase>();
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
                  BlocProvider<DashboardCubit>(
                    create: (BuildContext b) => DashboardCubit(
                      watchDashboard: getIt(),
                      filters: b.read<GrowthFilterCubit>(),
                    )..start(),
                  ),
                  if (money)
                    BlocProvider<EarnedCubit>(
                      create: (BuildContext b) =>
                          EarnedCubit(watchEarned: getIt(), filters: b.read<GrowthFilterCubit>())
                            ..start(),
                    ),
                  if (money && getIt.isRegistered<WatchRoasCardUsecase>())
                    BlocProvider<RoasCubit>(
                      create: (BuildContext b) =>
                          RoasCubit(watchRoas: getIt(), filters: b.read<GrowthFilterCubit>())
                            ..start(),
                    ),
                  if (alerts)
                    BlocProvider<GrowthAlertsCubit>(
                      create: (_) => GrowthAlertsCubit(watch: getIt(), hideAlert: getIt())..start(),
                    ),
                  if (suggestions)
                    BlocProvider<GrowthSuggestionsCubit>(
                      create: (_) => GrowthSuggestionsCubit(
                        watch: getIt(),
                        markUsecase: getIt(),
                        makeCalls: getIt(),
                      )..start(),
                    ),
                ],
                child: GrowthScreen(
                  today: today(),
                  currency: currency,
                  showMoney: money,
                  branches: data.$2,
                  onOpenEarned: () => c.go(AppRoutes.growthEarned),
                  onOpenAdToCash: money ? () => c.go(AppRoutes.adToCash) : null,
                  onOpenTile: (GrowthTile t, DashboardTiles tiles, GrowthFilter f) =>
                      _openTile(c, t, tiles, f),
                  onOpenAlert: alerts ? c.go : null,
                  onOpenSuggestion: suggestions ? c.go : null,
                  canManageFlows: !lock || can(c, Permission.automationManage),
                ),
              );
            },
          ),
        );
      }),
    ),
    GoRoute(
      path: AppRoutes.growthFunnel,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            if (blocked(c, AppRoutes.growthFunnel)) {
              return page(s, denied(c));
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
                        create: (_) =>
                            GrowthFilterCubit(today: today(), weekStart: data.$1.weekStart),
                      ),
                      BlocProvider<FunnelCubit>(
                        create: (BuildContext b) => FunnelCubit(
                          watchFunnel: getIt(),
                          getCampaigns: money ? getIt<GetGrowthCampaignsUsecase>() : null,
                          filters: b.read<GrowthFilterCubit>(),
                        )..start(),
                      ),
                    ],
                    child: FunnelScreen(
                      today: today(),
                      showCampaigns: money,
                      branches: data.$2,
                      onOpenPeople: (String title, List<String> ids) => GrowthPeopleSheet.show(
                        c,
                        title: title,
                        people: getIt<GetGrowthPeopleUsecase>()(ids),
                        onOpenPerson: (String id) => c.go(AppRoutes.patient(id)),
                      ),
                    ),
                  );
                },
              ),
            );
          }),
    ),
    GoRoute(
      path: AppRoutes.growthFlows,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            if (blocked(c, AppRoutes.growthFlows)) {
              return page(s, denied(c));
            }
            final MessagesSort sort = s.uri.queryParameters['sort'] == 'stops'
                ? MessagesSort.stops
                : MessagesSort.flow;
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
                        create: (_) =>
                            GrowthFilterCubit(today: today(), weekStart: data.$1.weekStart),
                      ),
                      BlocProvider<FlowsReportCubit>(
                        create: (BuildContext b) => FlowsReportCubit(
                          watch: getIt(),
                          filters: b.read<GrowthFilterCubit>(),
                          sortBy: sort,
                        )..start(),
                      ),
                    ],
                    child: FlowsReportScreen(
                      today: today(),
                      currency: currency,
                      branches: data.$2,
                      onOpenFlow: (String id) => c.go(AppRoutes.automationFlow(id)),
                    ),
                  );
                },
              ),
            );
          }),
    ),
    GoRoute(
      path: AppRoutes.growthEarned,
      pageBuilder: (BuildContext _, GoRouterState s) =>
          reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
            if (blocked(c, AppRoutes.growthEarned)) {
              return page(s, denied(c));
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
          }),
    ),
  ];
}

/// Opens the list behind a dashboard tile on the same period and branch (FR-019): the people of the leads and
/// recall-not-booked tiles, the Appointments report for bookings and arrivals, Income for revenue, Debts for pending
/// money, From ad to cash for spend and ROAS, the Inbox for unanswered, Settings › Messages for the number.
void _openTile(BuildContext c, GrowthTile t, DashboardTiles tiles, GrowthFilter f) {
  final String from = ReportPeriod.day(f.period.from);
  final String to = ReportPeriod.day(f.period.to);
  void people(String title, List<String> ids, int? count) => GrowthPeopleSheet.show(
    c,
    title: title,
    people: ids.isEmpty && (count ?? 0) > 0 ? null : getIt<GetGrowthPeopleUsecase>()(ids),
    onOpenPerson: (String id) => c.go(AppRoutes.patient(id)),
  );
  switch (t) {
    case GrowthTile.leads:
      people(GrowthStrings.tileLeads.tr(), tiles.leadIds, tiles.leads.current);
    case GrowthTile.recall:
      people(GrowthStrings.tileRecall.tr(), tiles.recallIds, tiles.recallNotBooked.current);
    case GrowthTile.bookings:
    case GrowthTile.arrivals:
      c.go(AppRoutes.reportOf('appointments', day: from, to: to, branchId: f.branchId));
    case GrowthTile.revenue:
      c.go(AppRoutes.reportOf('income', day: from, to: to, branchId: f.branchId));
    case GrowthTile.pending:
      c.go(AppRoutes.reportOf('debts', branchId: f.branchId));
    case GrowthTile.spend:
    case GrowthTile.roas:
      c.go(
        Uri(
          path: AppRoutes.adToCash,
          queryParameters: <String, String>{'from': from, 'to': to},
        ).toString(),
      );
    case GrowthTile.unanswered:
      c.go(AppRoutes.inbox);
    case GrowthTile.whatsApp:
      c.go(AppRoutes.messagesSettings);
  }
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
