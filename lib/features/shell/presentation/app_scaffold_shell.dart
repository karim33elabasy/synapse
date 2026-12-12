import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/app/practice_bar.dart';
import 'package:synapse/core/app_gate/presentation/widgets/gate_notice_strips.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/clock/clock_app_strip.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_app_strip.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_ambient_canvas.dart';
import 'package:synapse/core/widgets/app_page_entry.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';
import 'package:synapse/features/settings/presentation/search/settings_search.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/shell/presentation/widgets/app_rail.dart';
import 'package:synapse/features/shell/presentation/widgets/app_top_bar.dart';
import 'package:synapse/features/shell/presentation/widgets/global_search.dart';
import 'package:synapse/features/shell/presentation/widgets/rail_version.dart';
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
    this.inboxWaiting,
    this.reviewOpen,
    this.automationProblems,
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

  /// Conversations waiting for a reply, shown as a badge on the Inbox item (specs/016).
  final ValueListenable<int>? inboxWaiting;

  /// "To review" entries waiting for a decision, shown as a badge on the Settings item (QA fix B, F31).
  final ValueListenable<int>? reviewOpen;

  /// Flows that need attention (an activation refused, a message refused by Meta), on the Automation item.
  final ValueListenable<int>? automationProblems;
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
        const SingleActivator(LogicalKeyboardKey.keyI, control: true): () {
          if (_canInbox(context)) {
            context.go(AppRoutes.inbox);
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyA, control: true, shift: true): () {
          if (_canAutomation(context)) {
            context.go(AppRoutes.automation);
          }
        },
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

  /// "Expenses" in the rail: only for a member who records expenses (the owner always).
  static bool _canRecordExpenses(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked && s.member.can(Permission.expensesRecord);
  }

  /// "Money" in the rail (specs/015): the owner, `doctors.manage` or `doctors.pay`.
  static bool _canMoney(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked &&
        (s.member.can(Permission.doctorsManage) || s.member.can(Permission.doctorsPay));
  }

  /// "Reports" in the rail: the owner and members with reports.view (specs/015).
  static bool _canSeeReports(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked && s.member.can(Permission.reportsView);
  }

  /// "Inbox" in the rail: members whose role sees conversations (specs/016).
  static bool _canInbox(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked && s.member.can(Permission.inboxView);
  }

  /// "Automation" in the rail: members whose role sees flows (specs/017).
  static bool _canAutomation(BuildContext context) {
    final SessionState? s = context.read<SessionBloc?>()?.state;
    return s is SessionUnlocked && s.member.can(Permission.automationView);
  }

  /// On a Settings page the search looks through the settings; elsewhere it finds patients.
  bool get _inSettings =>
      location == AppRoutes.settings ||
      location.startsWith('${AppRoutes.settings}/') ||
      location == AppRoutes.setup ||
      location.startsWith('${AppRoutes.setup}?');

  void _openSearch(BuildContext context) {
    if (_inSettings) {
      showSettingsSearch(context, access: _settingsAccess(context));
      return;
    }
    showGlobalSearch(context, cubitFactory: context.read<GlobalSearchFactory>().create);
  }

  /// What the settings search may offer: the pages the Settings home shows this member.
  static Set<SettingsSearchAccess> _settingsAccess(BuildContext context) {
    final SessionBloc? bloc = context.read<SessionBloc?>();
    if (bloc == null) {
      // No session (development, plain tests): every page.
      return SettingsSearchAccess.values.toSet();
    }
    final SessionState s = bloc.state;
    if (s is! SessionUnlocked) {
      return <SettingsSearchAccess>{SettingsSearchAccess.everyone};
    }
    return <SettingsSearchAccess>{
      SettingsSearchAccess.everyone,
      if (s.member.can(Permission.settingsClinic)) SettingsSearchAccess.clinic,
      if (s.member.can(Permission.staffManage)) SettingsSearchAccess.staff,
      if (s.member.can(Permission.billingReview)) SettingsSearchAccess.review,
      if (s.member.can(Permission.adminViewAuditLog)) SettingsSearchAccess.audit,
      if (s.member.can(Permission.bookingSettings)) SettingsSearchAccess.booking,
      if (s.member.can(Permission.tagsManage)) SettingsSearchAccess.tags,
      if (s.member.can(Permission.sitesView)) SettingsSearchAccess.sites,
      if (s.member.can(Permission.expensesRecord) ||
          s.member.can(Permission.expensesManage) ||
          s.member.can(Permission.expensesCategories) ||
          s.member.can(Permission.cashOversee) ||
          s.member.can(Permission.settingsClinic))
        SettingsSearchAccess.expenses,
    };
  }

  Widget _frame(BuildContext context, bool wide, double gutter) {
    return Material(
      color: context.colors.canvas,
      child: AppAmbientCanvas(
        child: SafeArea(
          child: Row(
            children: <Widget>[
              ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  openConflicts ?? _none,
                  inboxWaiting ?? _none,
                  reviewOpen ?? _none,
                  automationProblems ?? _none,
                ]),
                builder: (BuildContext context, Widget? _) => AppRail(
                  currentLocation: location,
                  expanded: wide,
                  badges: <String, int>{
                    'desk': (openConflicts ?? _none).value,
                    'inbox': (inboxWaiting ?? _none).value,
                    'settings': (reviewOpen ?? _none).value,
                    'automation': (automationProblems ?? _none).value,
                  },
                  showInbox: _canInbox(context),
                  showAutomation: _canAutomation(context),
                  showTasks: _canManageTasks(context),
                  showExpenses: _canRecordExpenses(context),
                  showMoney: _canMoney(context),
                  showReports: _canSeeReports(context),
                  onSelect: (RailDestination d) => context.go(d.route),
                  version: (bool expanded) =>
                      RailVersion(expanded: expanded, onOpen: () => context.go(AppRoutes.thisPc)),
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
                      searchHint: _inSettings ? ShellStrings.searchSettingsPlaceholder.tr() : null,
                      registration: registration,
                      // Without a session (development, plain tests) the bar keeps the language list;
                      // a signed-in member changes it in "My panel".
                      showLanguage: userName == null,
                      onOpenAttention: () => context.go(AppRoutes.syncAttention),
                    ),
                    const LicenceAppStrip(),
                    const ClockAppStrip(),
                    const GateNoticeStrips(),
                    const PracticeBar(),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(gutter, gutter, gutter, 0),
                        child: AppPageEntry(entryKey: location, child: child),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
