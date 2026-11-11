import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/dev_gallery/presentation/gallery_screen.dart';
import 'package:synapse/features/dev_gallery/presentation/manager/sample_data_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patient_profile_screen.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/patients_screen.dart';
import 'package:synapse/features/shell/presentation/app_scaffold_shell.dart';
import 'package:synapse/features/shell/presentation/coming_soon_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// All routes sit inside one shell (rail and top bar). This file is part of the
/// composition root: it is the only place besides `app_providers.dart` that reads `getIt`.
abstract class AppRouter {
  static GoRouter create({String initialLocation = AppRoutes.root}) {
    return GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        ShellRoute(
          builder: (BuildContext context, GoRouterState state, Widget child) {
            return MultiRepositoryProvider(
              providers: <SingleChildWidget>[
                RepositoryProvider<ClockService>.value(value: getIt()),
                RepositoryProvider<PatientsFactory>.value(value: patientsFactory()),
                RepositoryProvider<GlobalSearchFactory>.value(
                  value: GlobalSearchFactory(
                    () => WatchPatientsCubit(watchPatientsUsecase: getIt(), limit: 8),
                  ),
                ),
              ],
              child: AppScaffoldShell(location: state.uri.path, child: child),
            );
          },
          routes: <RouteBase>[
            GoRoute(path: AppRoutes.root, redirect: (_, _) => AppRoutes.patients),
            GoRoute(
              path: AppRoutes.patientsNew,
              redirect: (_, GoRouterState s) {
                return Uri(
                  path: AppRoutes.patients,
                  queryParameters: <String, String>{'new': '1', ...s.uri.queryParameters},
                ).toString();
              },
            ),
            GoRoute(
              path: AppRoutes.patients,
              pageBuilder: (_, GoRouterState s) {
                final Map<String, String> q = s.uri.queryParameters;
                return _page(
                  s,
                  BlocProvider<WatchPatientsCubit>(
                    create: (_) => WatchPatientsCubit(watchPatientsUsecase: getIt()),
                    child: PatientsScreen(
                      registerRequest: q['new'] == '1'
                          ? RegisterRequest(name: q['name'], phone: q['phone'])
                          : null,
                    ),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.patientProfile,
              pageBuilder: (_, GoRouterState s) {
                return _page(
                  s,
                  MultiBlocProvider(
                    providers: <SingleChildWidget>[
                      BlocProvider<WatchPatientCubit>(
                        create: (_) => WatchPatientCubit(watchPatientUsecase: getIt()),
                      ),
                      BlocProvider<WatchFamilyCubit>(
                        create: (_) => WatchFamilyCubit(watchFamilyMembersUsecase: getIt()),
                      ),
                      BlocProvider<WatchHistoryCubit>(
                        create: (_) => WatchHistoryCubit(watchPatientHistoryUsecase: getIt()),
                      ),
                    ],
                    child: PatientProfileScreen(
                      key: ValueKey<String>(s.pathParameters['id'] ?? ''),
                      patientId: s.pathParameters['id'] ?? '',
                    ),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.gallery,
              pageBuilder: (_, GoRouterState s) {
                if (!DevTools.enabled) {
                  return _page(s, const NotFoundScreen());
                }
                return _page(
                  s,
                  BlocProvider<SampleDataCubit>(
                    create: (_) => SampleDataCubit(loadUsecase: getIt(), clearUsecase: getIt()),
                    child: const GalleryScreen(),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.comingSoon,
              pageBuilder: (_, GoRouterState s) {
                final String section = s.pathParameters['section'] ?? '';
                if (!AppRoutes.soonSections.contains(section)) {
                  return _page(s, const NotFoundScreen());
                }
                return _page(s, ComingSoonScreen(section: section));
              },
            ),
          ],
        ),
      ],
      errorPageBuilder: (BuildContext context, GoRouterState state) {
        return _page(
          state,
          AppScaffoldShell(location: state.uri.path, child: const NotFoundScreen()),
        );
      },
    );
  }

  static PatientsFactory patientsFactory() {
    return PatientsFactory(
      createPatientCubit: () =>
          PatientCubit(registerPatientUsecase: getIt(), updatePatientUsecase: getIt()),
      createPhoneMatchesCubit: ({String? exceptPatientId}) =>
          PhoneMatchesCubit(findPatientsByPhoneUsecase: getIt(), exceptPatientId: exceptPatientId),
    );
  }

  static Page<void> _page(GoRouterState state, Widget child) {
    return NoTransitionPage<void>(
      key: state.pageKey,
      child: _LanguageKeyed(child: child),
    );
  }
}

/// Recreates the page below it after a language switch (see [LanguageSwitcher]),
/// so const screens do not keep words from the old language.
class _LanguageKeyed extends StatelessWidget {
  const _LanguageKeyed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LanguageSwitcher.generation,
      builder: (BuildContext context, int generation, Widget? _) {
        return KeyedSubtree(key: ValueKey<int>(generation), child: child);
      },
    );
  }
}
