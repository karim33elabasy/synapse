import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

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

List<RailDestination> railDestinations() {
  return <RailDestination>[
    const RailDestination(
      id: 'today',
      labelKey: ShellStrings.navToday,
      icon: AppIcons.today,
      route: AppRoutes.today,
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
    RailDestination(
      id: 'money',
      labelKey: ShellStrings.navMoney,
      icon: AppIcons.money,
      route: AppRoutes.soon('money'),
    ),
    RailDestination(
      id: 'reports',
      labelKey: ShellStrings.navReports,
      icon: AppIcons.reports,
      route: AppRoutes.soon('reports'),
    ),
    const RailDestination(
      id: 'settings',
      labelKey: ShellStrings.navSettings,
      icon: AppIcons.settings,
      route: AppRoutes.settings,
      isLive: true,
    ),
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
    super.key,
  });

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
    return currentLocation == d.route;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.quick),
      width: expanded ? AppSizes.railExpanded : AppSizes.railCollapsed,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(color: c.rail),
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
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c.signal,
                      borderRadius: BorderRadius.circular(AppSizes.r8),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'S',
                      style: context.type
                          .numeric(context.type.subtitle)
                          .copyWith(color: c.rail, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (expanded) ...<Widget>[
                    const SizedBox(width: AppSizes.s12),
                    Flexible(
                      child: Text(
                        CommonStrings.appName.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.subtitle.copyWith(
                          color: c.onRailStrong,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s8),
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
              children: <Widget>[
                for (final RailDestination d in railDestinations())
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
                    child: _RailItem(
                      destination: d,
                      active: _isActive(d),
                      expanded: expanded,
                      onTap: () => onSelect(d),
                    ),
                  ),
              ],
            ),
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
  });

  final RailDestination destination;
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
        final Color bg = active
            ? c.railActive
            : (s.hovered ? white.withValues(alpha: 0.08) : AppColors.transparent);
        return Container(
          height: 44,
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: expanded ? AppSizes.s12 : AppSizes.s4,
          ),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSizes.r8)),
          child: Row(
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: <Widget>[
              Icon(destination.icon, size: 22, color: fg),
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
                if (!destination.isLive)
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSizes.s8,
                      vertical: AppSizes.s2,
                    ),
                    decoration: BoxDecoration(
                      color: white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppSizes.r6),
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
