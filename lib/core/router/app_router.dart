import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/features/patients/presentation/patients_screen.dart';
import 'package:synapse/features/shell/presentation/app_scaffold_shell.dart';
import 'package:synapse/features/shell/presentation/coming_soon_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// All routes sit inside one shell (rail and top bar).
abstract class AppRouter {
  static GoRouter create({String initialLocation = AppRoutes.root}) {
    return GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        ShellRoute(
          builder: (BuildContext context, GoRouterState state, Widget child) {
            return AppScaffoldShell(location: state.uri.path, child: child);
          },
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.root,
              redirect: (_, _) => AppRoutes.patients,
            ),
            GoRoute(
              path: AppRoutes.patients,
              pageBuilder: (_, GoRouterState s) =>
                  _page(s, const PatientsScreen()),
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
          AppScaffoldShell(
            location: state.uri.path,
            child: const NotFoundScreen(),
          ),
        );
      },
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
