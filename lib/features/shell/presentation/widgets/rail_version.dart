import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/config/app_version.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_rail_style.dart';

/// The bottom of the rail: "SYNAPSE 2.3.0" (opens This PC) and, when the app gate knows a newer
/// version is released, an "Update available" mark that starts the update. The collapsed rail shows
/// the number alone, with tooltips. The version is always Western digits, left to right.
class RailVersion extends StatelessWidget {
  const RailVersion({required this.expanded, this.onOpen, this.version, super.key});

  final bool expanded;

  /// Opens the page about this PC (its version, clinic and branch).
  final VoidCallback? onOpen;

  /// This build's version: [AppVersion.current] unless a test gives one.
  final String? version;

  @override
  Widget build(BuildContext context) {
    AppGateCubit? cubit;
    try {
      cubit = context.read<AppGateCubit>();
    } on Object {
      cubit = null;
    }
    if (cubit == null) {
      return _content(context, null, null);
    }
    return BlocBuilder<AppGateCubit, GateView>(
      bloc: cubit,
      buildWhen: (GateView a, GateView b) => _latest(a) != _latest(b),
      builder: (BuildContext context, GateView v) =>
          _content(context, _latest(v), cubit!.startUpdate),
    );
  }

  /// The newer released version, or null when there is none (or the gate still decides, or locks:
  /// the lock screen offers the update itself).
  static String? _latest(GateView v) {
    if (!v.ready || !v.gate.updateAvailable || v.gate.locked) {
      return null;
    }
    return v.gate.lease?.latestVersion;
  }

  Widget _content(BuildContext context, String? latest, VoidCallback? onUpdate) {
    final String current = version ?? AppVersion.current;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (latest != null) _UpdateMark(latest: latest, expanded: expanded, onUpdate: onUpdate),
        _VersionTag(version: current, expanded: expanded, onOpen: onOpen),
      ],
    );
  }
}

class _VersionTag extends StatelessWidget {
  const _VersionTag({required this.version, required this.expanded, this.onOpen});

  final String version;
  final bool expanded;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String tip = ShellStrings.versionOpen.tr(args: <String>[version]);
    final String label = expanded ? '${CommonStrings.appName.tr()} $version' : version;
    return Tooltip(
      message: tip,
      child: AppPressable(
        key: const ValueKey<String>('rail_version'),
        onPressed: onOpen,
        semanticLabel: tip,
        builder: (BuildContext context, PressState s) => AppRailPill(
          active: false,
          hovered: s.hovered,
          height: AppSizes.rowDesktop,
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: expanded ? AppSizes.s12 : AppSizes.s4,
          ),
          child: Align(
            alignment: expanded ? AlignmentDirectional.centerStart : AlignmentDirectional.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textDirection: TextDirection.ltr,
                style: context.type
                    .numeric(context.type.caption)
                    .copyWith(color: s.hovered ? c.onRailStrong : c.onRail),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpdateMark extends StatelessWidget {
  const _UpdateMark({required this.latest, required this.expanded, this.onUpdate});

  final String latest;
  final bool expanded;
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String tip = ShellStrings.versionUpdateTooltip.tr(args: <String>[latest]);
    final Widget dot = Container(
      key: const ValueKey<String>('rail_update_dot'),
      width: AppSizes.s8,
      height: AppSizes.s8,
      decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
    );
    return Tooltip(
      message: tip,
      child: AppPressable(
        key: const ValueKey<String>('rail_update'),
        onPressed: onUpdate,
        semanticLabel: tip,
        builder: (BuildContext context, PressState s) {
          final Color fg = s.hovered ? c.onRailStrong : c.onRail;
          return AppRailPill(
            active: false,
            hovered: s.hovered,
            height: AppSizes.rowDesktop,
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: expanded ? AppSizes.s12 : AppSizes.s4,
            ),
            child: expanded
                ? Row(
                    children: <Widget>[
                      dot,
                      const SizedBox(width: AppSizes.s8),
                      Expanded(
                        child: Text(
                          ShellStrings.versionUpdateAvailable.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.caption.copyWith(color: c.onRailStrong),
                        ),
                      ),
                      Icon(AppIcons.download, size: AppSizes.s16, color: fg),
                    ],
                  )
                : Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Icon(AppIcons.download, size: AppSizes.s20, color: fg),
                        PositionedDirectional(top: -AppSizes.s2, end: -AppSizes.s4, child: dot),
                      ],
                    ),
                  ),
          );
        },
      ),
    );
  }
}
