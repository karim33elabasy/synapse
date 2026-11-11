import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/shell/presentation/widgets/app_rail.dart';
import 'package:synapse/features/shell/presentation/widgets/app_top_bar.dart';

/// The application frame: rail, top bar and the current page on the canvas.
class AppScaffoldShell extends StatelessWidget {
  const AppScaffoldShell({
    required this.location,
    required this.child,
    super.key,
  });

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= AppSizes.bpDesktopWide;
    final double gutter = width >= AppSizes.bpDesktop
        ? AppSizes.pageGutterDesktop
        : AppSizes.pageGutterTablet;
    return Material(
      color: context.colors.canvas,
      child: Row(
        children: <Widget>[
          AppRail(
            currentLocation: location,
            expanded: wide,
            onSelect: (RailDestination d) => context.go(d.route),
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                const AppTopBar(),
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      gutter,
                      gutter,
                      gutter,
                      0,
                    ),
                    child: child,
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
