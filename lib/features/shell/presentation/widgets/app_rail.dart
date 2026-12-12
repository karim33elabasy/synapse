import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_rail_style.dart';
import 'package:synapse/core/widgets/brand_logo.dart';

class RailDestination {
  const RailDestination({
    required this.id,
    required this.labelKey,
    required this.icon,
    required this.route,
    this.isLive = false,
  });

  final String id;
  final String labelKey;
  final IconData icon;
  final String route;

  /// False = not built yet: shows the "soon" tag and opens the coming-soon page.
  final bool isLive;
}

/// [tasks]: the member may write tasks for the staff (tasks.manage).
/// [expenses]: the member records expenses (expenses.record).
/// [money]: the member pays or manages doctors (the owner, doctors.manage or doctors.pay).
/// [reports]: the owner, or a member with reports.view (specs/015).
/// [inbox]: the member sees conversations (inbox.view, specs/016).
/// [automation]: the member sees flows and messages (automation.view, specs/017).
List<RailDestination> railDestinations({
  bool tasks = false,
  bool expenses = false,
  bool money = false,
  bool reports = false,
  bool inbox = false,
  bool automation = false,
}) {
  return <RailDestination>[
    const RailDestination(
      id: 'desk',
      labelKey: DeskStrings.deskTitle,
      icon: AppIcons.today,
      route: AppRoutes.desk,
      isLive: true,
    ),
    const RailDestination(
      id: 'patients',
      labelKey: ShellStrings.navPatients,
      icon: AppIcons.patients,
      route: AppRoutes.patients,
      isLive: true,
    ),
    const RailDestination(
      id: 'doctors',
      labelKey: ShellStrings.navDoctors,
      icon: AppIcons.doctors,
      route: AppRoutes.doctors,
      isLive: true,
    ),
    const RailDestination(
      id: 'calendar',
      labelKey: ShellStrings.navCalendar,
      icon: AppIcons.calendar,
      route: AppRoutes.calendar,
      isLive: true,
    ),
    const RailDestination(
      id: 'queue',
      labelKey: ShellStrings.navQueue,
      icon: AppIcons.queue,
      route: AppRoutes.queue,
      isLive: true,
    ),
    if (inbox)
      const RailDestination(
        id: 'inbox',
        labelKey: InboxStrings.title,
        icon: AppIcons.chat,
        route: AppRoutes.inbox,
        isLive: true,
      ),
    if (automation)
      const RailDestination(
        id: 'automation',
        labelKey: AutomationStrings.railTitle,
        icon: AppIcons.automation,
        route: AppRoutes.automation,
        isLive: true,
      ),
    if (tasks)
      const RailDestination(
        id: 'tasks',
        labelKey: TaskStrings.title,
        icon: AppIcons.tasks,
        route: AppRoutes.tasks,
        isLive: true,
      ),
    if (expenses)
      const RailDestination(
        id: 'expenses',
        labelKey: ExpenseStrings.menu,
        icon: AppIcons.receipt,
        route: AppRoutes.expenses,
        isLive: true,
      ),
    if (money)
      const RailDestination(
        id: 'money',
        labelKey: ShellStrings.navMoney,
        icon: AppIcons.money,
        route: AppRoutes.money,
        isLive: true,
      ),
    if (reports)
      const RailDestination(
        id: 'reports',
        labelKey: ShellStrings.navReports,
        icon: AppIcons.reports,
        route: AppRoutes.reports,
        isLive: true,
      ),
    const RailDestination(
      id: 'settings',
      labelKey: ShellStrings.navSettings,
      icon: AppIcons.settings,
      route: AppRoutes.settings,
      isLive: true,
    ),
    // Readiness F2: the design gallery and its tools exist only in development builds.
    if (DevTools.enabled)
      const RailDestination(
        id: 'gallery',
        labelKey: ShellStrings.navGallery,
        icon: AppIcons.gallery,
        route: AppRoutes.gallery,
        isLive: true,
      ),
  ];
}

/// The dark navigation rail. Labels from 1280 wide, icons with tooltips below.
class AppRail extends StatelessWidget {
  const AppRail({
    required this.currentLocation,
    required this.onSelect,
    required this.expanded,
    this.badges = const <String, int>{},
    this.footer,
    this.version,
    this.showTasks = false,
    this.showExpenses = false,
    this.showMoney = false,
    this.showReports = false,
    this.showInbox = false,
    this.showAutomation = false,
    super.key,
  });

  /// Shows "Automation" after the Inbox (members with `automation.view`).
  final bool showAutomation;

  /// Shows "Inbox" (members with `inbox.view`).
  final bool showInbox;

  /// Shown at the bottom of the rail (the account menu), told whether labels fit.
  final Widget Function(bool expanded)? footer;

  /// Shown above [footer]: this build's version (and a newer one's mark), told whether labels fit.
  final Widget Function(bool expanded)? version;

  /// Shows "Tasks" (for members who write tasks for the staff).
  final bool showTasks;

  /// Shows "Expenses" (for members who record expenses).
  final bool showExpenses;

  /// Shows "Money", the doctors' accounts (specs/015).
  final bool showMoney;

  /// Shows "Reports" (the owner and `reports.view`).
  final bool showReports;

  /// A count shown on a destination (by id), e.g. open conflicts on the desk.
  final Map<String, int> badges;

  final String currentLocation;
  final ValueChanged<RailDestination> onSelect;
  final bool expanded;

  bool _isActive(RailDestination d) {
    if (d.id == 'patients') {
      return currentLocation.startsWith(AppRoutes.patients);
    }
    if (d.id == 'settings') {
      return currentLocation.startsWith(AppRoutes.settings);
    }
    if (d.id == 'money') {
      return currentLocation == AppRoutes.money ||
          currentLocation.startsWith('${AppRoutes.money}/');
    }
    if (d.id == 'reports') {
      return currentLocation == AppRoutes.reports ||
          currentLocation.startsWith('${AppRoutes.reports}/');
    }
    if (d.id == 'automation') {
      return currentLocation == AppRoutes.automation ||
          currentLocation.startsWith('${AppRoutes.automation}/');
    }
    if (d.id == 'inbox') {
      return currentLocation == AppRoutes.inbox ||
          currentLocation.startsWith('${AppRoutes.inbox}/');
    }
    if (d.id == 'expenses') {
      return currentLocation == AppRoutes.expenses ||
          currentLocation.startsWith('${AppRoutes.expenses}/');
    }
    return currentLocation == d.route;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.quick),
      width: expanded ? AppSizes.railExpanded : AppSizes.railCollapsed,
      clipBehavior: Clip.hardEdge,
      decoration: AppRailStyle.panel(context),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          // The width animates; labels only fit once it is (nearly) fully open, so they wait
          // for the real width instead of the target state (no overflow mid-animation).
          final bool showLabels = expanded && box.maxWidth >= AppSizes.railExpanded - 1;
          return _content(context, c, showLabels);
        },
      ),
    );
  }

  Widget _content(BuildContext context, AppColors c, bool expanded) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: AppSizes.topBarHeight,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
              child: Row(
                mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: <Widget>[
                  if (expanded)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: BrandLockup(
                          height: AppSizes.s32,
                          onDark: true,
                          semanticLabel: CommonStrings.appName.tr(),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: Tooltip(
                        message: CommonStrings.appName.tr(),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: BrandSymbol(height: AppSizes.s32, onDark: true),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s8),
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
              children: <Widget>[
                for (final RailDestination d in railDestinations(
                  tasks: showTasks,
                  expenses: showExpenses,
                  money: showMoney,
                  reports: showReports,
                  inbox: showInbox,
                  automation: showAutomation,
                ))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
                    child: _RailItem(
                      destination: d,
                      active: _isActive(d),
                      badge: badges[d.id] ?? 0,
                      expanded: expanded,
                      onTap: () => onSelect(d),
                    ),
                  ),
              ],
            ),
          ),
          if (version != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.s12,
                AppSizes.s4,
                AppSizes.s12,
                AppSizes.s4,
              ),
              child: version!(expanded),
            ),
          if (footer != null)
            Container(
              padding: const EdgeInsets.all(AppSizes.s12),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  top: BorderSide(color: c.onRailStrong.withValues(alpha: 0.10)),
                ),
              ),
              child: footer!(expanded),
            ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.active,
    required this.expanded,
    required this.onTap,
    this.badge = 0,
  });

  final RailDestination destination;
  final int badge;
  final bool active;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String label = destination.labelKey.tr();
    final Widget item = AppPressable(
      key: ValueKey<String>('rail_${destination.id}'),
      onPressed: onTap,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) {
        final Color white = c.onRailStrong;
        final Color fg = active ? white : (s.hovered ? white : c.onRail);
        return AppRailPill(
          active: active,
          hovered: s.hovered,
          height: 44,
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: expanded ? AppSizes.s12 : AppSizes.s4,
          ),
          child: Row(
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                destination.icon,
                size: 22,
                color: active ? c.accent : fg,
                shadows: AppRailStyle.iconShadows(context, active: active),
              ),
              if (badge > 0 && !expanded)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: AppSizes.s4),
                  child: _Badge(count: badge, colors: c),
                ),
              if (expanded) ...<Widget>[
                const SizedBox(width: AppSizes.s12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.label.copyWith(color: fg),
                  ),
                ),
                if (badge > 0) _Badge(count: badge, colors: c),
                if (!destination.isLive)
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSizes.s8,
                      vertical: AppSizes.s2,
                    ),
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppSizes.rSm),
                    ),
                    child: Text(
                      ShellStrings.soonTag.tr(),
                      style: context.type.caption.copyWith(color: c.onRail),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
    if (expanded) {
      return item;
    }
    return Tooltip(
      message: destination.isLive ? label : '$label · ${ShellStrings.soonTag.tr()}',
      child: item,
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.count, required this.colors});

  final int count;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('rail_desk_badge'),
      constraints: const BoxConstraints(minWidth: AppSizes.s20),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(AppSizes.rFull),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: context.type.numeric(context.type.caption).copyWith(color: colors.onPrimary),
      ),
    );
  }
}
