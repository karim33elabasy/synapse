import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_app_strip.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';
import 'package:synapse/features/shell/presentation/widgets/app_rail.dart';
import 'package:synapse/features/shell/presentation/widgets/app_top_bar.dart';
import 'package:synapse/features/shell/presentation/widgets/global_search.dart';
import 'package:synapse/features/shell/presentation/widgets/user_menu.dart';

final ValueNotifier<int> _none = ValueNotifier<int>(0);

/// The application frame: rail, top bar and the current page on the canvas.
class AppScaffoldShell extends StatelessWidget {
  const AppScaffoldShell({
    required this.location,
    required this.child,
    this.registration,
    this.userName,
    this.onLock,
    this.onSwitchUser,
    this.onOpenPanel,
    this.onSignOut,
    this.openConflicts,
    super.key,
  });

  final String location;

  /// This PC's clinic and branch, shown in the top bar. Null in tests of single screens.
  final ValueListenable<DeviceRegistrationEntity?>? registration;

  /// The member working now, and what the account menu at the bottom of the rail can do (null
  /// in tests without a session).
  final String? userName;
  final VoidCallback? onLock;
  final VoidCallback? onSwitchUser;
  final VoidCallback? onOpenPanel;
  final VoidCallback? onSignOut;

  /// Open booking conflicts, shown as a badge on the Desk item.
  final ValueListenable<int>? openConflicts;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= AppSizes.bpDesktopWide;
    final double gutter = width >= AppSizes.bpDesktop
        ? AppSizes.pageGutterDesktop
        : AppSizes.pageGutterTablet;
    return CallbackShortcuts(
      // Fixed shortcuts (docs/DESIGN_SYSTEM.md section 8). They do not fire while a
      // sheet or dialog is open, because focus is then outside the shell.
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.f2): () => context.go(AppRoutes.patientsNew),
        const SingleActivator(LogicalKeyboardKey.f3): () => openBookSheet(context),
        const SingleActivator(LogicalKeyboardKey.f4): () => openWalkInSheet(context),
        const SingleActivator(LogicalKeyboardKey.f6): () => context.go(AppRoutes.queue),
        const SingleActivator(LogicalKeyboardKey.f9): () => _openSearch(context),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => _openSearch(context),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () => openBookSheet(context),
        const SingleActivator(LogicalKeyboardKey.keyW, control: true, shift: true): () =>
            openWalkInSheet(context),
      },
      child: Focus(autofocus: true, skipTraversal: true, child: _frame(context, wide, gutter)),
    );
  }

  /// "Tasks" in the rail: only for a member who writes tasks for the staff.
  static bool _canManageTasks(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked && s.member.can(Permission.tasksManage);
  }

  void _openSearch(BuildContext context) {
    showGlobalSearch(context, cubitFactory: context.read<GlobalSearchFactory>().create);
  }

  Widget _frame(BuildContext context, bool wide, double gutter) {
    return Material(
      color: context.colors.canvas,
      child: SafeArea(
        child: Row(
          children: <Widget>[
            ValueListenableBuilder<int>(
              valueListenable: openConflicts ?? _none,
              builder: (BuildContext context, int n, Widget? _) => AppRail(
                currentLocation: location,
                expanded: wide,
                badges: <String, int>{'desk': n},
                showTasks: _canManageTasks(context),
                onSelect: (RailDestination d) => context.go(d.route),
                footer: userName != null && onLock != null
                    ? (bool expanded) => UserMenu(
                        name: userName!,
                        onLock: onLock!,
                        onSwitchUser: onSwitchUser,
                        onOpenPanel: onOpenPanel,
                        onSignOut: onSignOut,
                        expanded: expanded,
                      )
                    : null,
              ),
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  AppTopBar(
                    onSearch: () => _openSearch(context),
                    registration: registration,
                    // Without a session (development, plain tests) the bar keeps the language list;
                    // a signed-in member changes it in "My panel".
                    showLanguage: userName == null,
                    onOpenAttention: () => context.go(AppRoutes.syncAttention),
                  ),
                  const LicenceAppStrip(),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(gutter, gutter, gutter, 0),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Creates the patient list cubit the global search uses. Provided by the router.
class GlobalSearchFactory {
  const GlobalSearchFactory(this.create);

  final WatchPatientsCubit Function() create;
}
