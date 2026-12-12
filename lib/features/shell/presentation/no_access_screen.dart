import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// A page that exists but this role may not open: says who it is for and offers the way back. A
/// page that does not exist at all stays "not found".
/// The preset roles a page is meant for (display only: access is decided by permission keys).
enum PageFor {
  owner('owner'),
  receptionist('receptionist'),
  accountant('accountant'),
  branchManager('branch_manager');

  const PageFor(this.key);

  final String key;

  String get label => roleKeyLabel(RoleKey.fromValue(key));
}

class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({this.roles = const <PageFor>[PageFor.owner], super.key});

  /// The preset roles the page is meant for (the owner can open it for other roles too).
  final List<PageFor> roles;

  @override
  Widget build(BuildContext context) {
    final SessionState s = context.watch<SessionBloc>().state;
    final String? mine = s is SessionUnlocked ? roleKeyLabel(s.member.roleKey) : null;
    return AppEmptyState(
      key: const ValueKey<String>('no_access'),
      icon: AppIcons.lock,
      title: ShellStrings.noAccessTitle.tr(
        args: <String>[roles.map((PageFor r) => r.label).join(ShellStrings.noAccessRolesJoin.tr())],
      ),
      body: mine == null ? null : ShellStrings.noAccessBody.tr(args: <String>[mine]),
      action: AppButton(
        key: const ValueKey<String>('no_access_back'),
        label: ShellStrings.noAccessBack.tr(),
        variant: AppButtonVariant.secondary,
        onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.patients),
      ),
    );
  }
}

/// What a guarded route shows when [BuildContext]'s member may not open it. While nobody is
/// unlocked (the lock screen is up over the app) it shows nothing: the router builds the page
/// again when someone unlocks, so a deep link to `/reports` still opens for a person who may.
Widget denied(BuildContext context, {List<PageFor> roles = const <PageFor>[PageFor.owner]}) {
  final SessionState s = context.read<SessionBloc>().state;
  if (s is! SessionUnlocked) {
    return const SizedBox.shrink();
  }
  return NoAccessScreen(roles: roles);
}

/// Builds [builder] again whenever somebody new unlocks (or the unlocked person's role changes).
/// A route builder runs only when the location changes, so a permission check made inside a
/// plain `Builder` would keep the answer of the moment the page first opened (a deep link opened
/// behind the lock screen, or the page of the person who locked the PC). This is the `Builder` for
/// pages that check permissions.
class SessionBuilder extends StatelessWidget {
  const SessionBuilder({required this.builder, super.key});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionBloc, SessionState>(
      buildWhen: (SessionState a, SessionState b) => b is SessionUnlocked && a != b,
      builder: (BuildContext context, SessionState _) => builder(context),
    );
  }
}

/// A route page (made with the router's [page] helper) whose widgets are decided from the person's
/// permissions: [build] runs again when somebody unlocks. Inside [build] the usual
/// `page(s, widget)` calls just hand back the widget, so an existing route body moves in as it is.
Page<void> reactivePage(
  Page<void> Function(GoRouterState state, Widget child) page,
  GoRouterState state,
  Widget Function(BuildContext context, Widget Function(GoRouterState state, Widget child) page)
  build,
) => page(
  state,
  SessionBuilder(builder: (BuildContext c) => build(c, (GoRouterState _, Widget child) => child)),
);
